#!/usr/bin/env python3
"""Builds Stiletto's open-top diorama Online Hub map:
  - base/maps/hub_lounge.bsp (GoldSrc BSP30, 4 Nuclide/HL hulls, RGB lighting,
    embedded Stiletto-styled miptex textures, all hub entities)
  - base/maps/hub_lounge.map (Valve 220 .map source editable in TrenchBroom)

Layout (2048 x 2048 open-top diorama, z 0..768 so angled top-down camera
never clips a ceiling):
  - Center (0, 0): Central Concourse / Arrival Pad (warp: plaza)
  - West (-720..-320): 8 Duel Cabinets (cab_01..cab_08) + Quick Play Kiosk
  - North (y +720..+912): 4 Live Nearby Server Kiosks (srv_0..srv_3) + Server Board
  - East (x +288..+928, y -320..+320): Sparring Pit (Deadlock-style FPS transition)
  - South (y -832..-768): Proximity Club Board & Private Room Gate
"""
import math
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_BSP = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "base", "maps", "hub_lounge.bsp")
OUT_MAP = os.path.splitext(OUT_BSP)[0] + ".map"

ROOMS = [((-1024, -1024, 0), (1024, 1024, 768))]

# (mins, maxs, tex_id)  tex_id: 0=wall, 1=floor, 2=cabinet_red, 3=server_cyan, 4=spar_amber, 5=club_violet, 6=sky
BLOCKS = [
    # West wing: 8 arcade duel cabinets (2 rows x 4 columns)
    ((-704, -320, 0), (-640, -256, 72), 2),
    ((-704, -128, 0), (-640, -64, 72), 2),
    ((-704, 64, 0), (-640, 128, 72), 2),
    ((-704, 256, 0), (-640, 320, 72), 2),
    ((-384, -320, 0), (-320, -256, 72), 2),
    ((-384, -128, 0), (-320, -64, 72), 2),
    ((-384, 64, 0), (-320, 128, 72), 2),
    ((-384, 256, 0), (-320, 320, 72), 2),
    # Quick Play terminal kiosk near center-west
    ((-192, 384, 0), (-128, 448, 84), 2),
    # North wing: 4 Nearby Server kiosks + central Regional Server Board
    ((-384, 736, 0), (-320, 800, 96), 3),
    ((-192, 736, 0), (-128, 800, 96), 3),
    ((128, 736, 0), (192, 800, 96), 3),
    ((320, 736, 0), (384, 800, 96), 3),
    ((-64, 864, 0), (64, 928, 112), 3),
    # East wing: Sparring Pit perimeter curbs + 2 cover pillars
    ((288, 320, 0), (960, 352, 28), 4),
    ((288, -352, 0), (960, -320, 28), 4),
    ((928, -320, 0), (960, 320, 28), 4),
    ((576, -160, 0), (640, -96, 96), 4),
    ((576, 96, 0), (640, 160, 96), 4),
    # South wing: Proximity Club Board & Private Room Gate
    ((-288, -832, 0), (-128, -768, 104), 5),
    ((128, -832, 0), (288, -768, 104), 5),
]

BIG = 4096
# 4 Half-Life / Nuclide hulls: point, standing, large, crouching
HULLS = [
    ((0, 0, 0), (0, 0, 0)),
    ((-16, -16, -36), (16, 16, 36)),
    ((-32, -32, -32), (32, 32, 32)),
    ((-16, -16, -18), (16, 16, 18)),
]


def empty(p, hull):
    mins, maxs = hull
    inroom = any(all(r0[k] - mins[k] <= p[k] <= r1[k] - maxs[k] for k in range(3)) for r0, r1 in ROOMS)
    inblock = any(all(b0[k] - maxs[k] < p[k] < b1[k] - mins[k] for k in range(3)) for b0, b1, _ in BLOCKS)
    return inroom and not inblock


def split_planes(hull):
    mins, maxs = hull
    ps = set()
    for r0, r1 in ROOMS:
        for k in range(3):
            ps.add((k, r0[k] - mins[k]))
            ps.add((k, r1[k] - maxs[k]))
    for b0, b1, _ in BLOCKS:
        for k in range(3):
            ps.add((k, b0[k] - maxs[k]))
            ps.add((k, b1[k] - mins[k]))
    return sorted(ps)


planes = []
plane_map = {}


def plane_index(axis, dist):
    key = (axis, dist)
    idx = plane_map.get(key)
    if idx is None:
        idx = len(planes)
        planes.append(key)
        plane_map[key] = idx
    return idx


nodes = []
leafs = [dict(contents=-2, mins=(-BIG,) * 3, maxs=(BIG,) * 3, faces=[])]


def build_tree(lo, hi, hull, cand, node_list, leaf_cb):
    # Pick a splitting plane near the center of the longest spanning axis for balanced trees
    best = None
    best_score = -1
    for axis, dist in cand:
        if lo[axis] < dist < hi[axis]:
            span = hi[axis] - lo[axis]
            mid = (lo[axis] + hi[axis]) * 0.5
            score = span - abs(dist - mid)
            if score > best_score:
                best_score = score
                best = (axis, dist)
    if best is not None:
        axis, dist = best
        pn = plane_index(axis, dist)
        idx = len(node_list)
        node_list.append(None)
        flo, bhi = list(lo), list(hi)
        flo[axis] = dist
        bhi[axis] = dist
        front = build_tree(tuple(flo), hi, hull, cand, node_list, leaf_cb)
        back = build_tree(lo, tuple(bhi), hull, cand, node_list, leaf_cb)
        node_list[idx] = [pn, front, back, lo, hi]
        return idx
    centre = [(lo[k] + hi[k]) / 2 for k in range(3)]
    return leaf_cb(empty(centre, hull), lo, hi)


def hull0_leaf(is_empty, lo, hi):
    if not is_empty:
        return -1
    li = len(leafs)
    leafs.append(dict(contents=-1, mins=lo, maxs=hi, faces=[]))
    return -(li + 1)


root0 = build_tree((-BIG,) * 3, (BIG,) * 3, HULLS[0], split_planes(HULLS[0]), nodes, hull0_leaf)

clipnodes = []
clip_roots = []
for hull in HULLS[1:]:
    def cl_leaf(is_empty, _lo, _hi):
        return -1 if is_empty else -2
    clip_roots.append(build_tree((-BIG,) * 3, (BIG,) * 3, hull, split_planes(hull), clipnodes, cl_leaf))


# --- faces & lighting ----------------------------------------------------------

texinfos = []
texinfo_map = {}


def texinfo_for(axis, tex):
    key = (axis, tex)
    idx = texinfo_map.get(key)
    if idx is not None:
        return idx
    a1, a2 = [k for k in range(3) if k != axis]
    s = [0.0, 0.0, 0.0, 0.0]
    t = [0.0, 0.0, 0.0, 0.0]
    s[a1] = 1.0
    t[a2] = 1.0
    idx = len(texinfos)
    texinfos.append((s, t, tex))
    texinfo_map[key] = idx
    return idx


# Zone accent lights: (x, y, z, r, g, b, radius)
LIGHTS = [
    (0, 0, 260, 230, 225, 220, 720),       # Concourse overhead neutral
    (-520, 0, 180, 255, 115, 115, 620),    # West Cabinet Row crimson glow
    (0, 760, 200, 115, 220, 255, 580),     # North Server Wing cyan glow
    (600, 0, 220, 255, 205, 120, 660),     # East Sparring Pit warm arena light
    (0, -760, 200, 210, 145, 255, 560),    # South Club/Private violet glow
]


def light_rgb(p):
    rr, gg, bb = 68.0, 68.0, 74.0
    for lx, ly, lz, lr, lg, lb, rad in LIGHTS:
        d = math.dist(p, (lx, ly, lz))
        if d < rad:
            f = (1.0 - d / rad) ** 1.4
            rr += lr * f * 0.72
            gg += lg * f * 0.72
            bb += lb * f * 0.72
    return (min(255, int(rr)), min(255, int(gg)), min(255, int(bb)))


verts = []
edges = []
surfedges = []
faces = []
lighting = bytearray()

# Collect all boundary rectangles from rooms (inward) and blocks (outward)
raw_faces = []
for r0, r1 in ROOMS:
    for axis in range(3):
        for side, dist, sign in ((0, r0[axis], 1), (1, r1[axis], -1)):
            if axis == 2 and sign > 0:
                tex = 1  # concourse floor
            elif axis == 2 and sign < 0:
                tex = 6  # open-top studio sky
            else:
                tex = 0  # perimeter wall
            raw_faces.append((axis, dist, sign, r0, r1, tex))

for b0, b1, tex in BLOCKS:
    for axis in range(3):
        for side, dist, sign in ((0, b0[axis], -1), (1, b1[axis], 1)):
            if axis == 2 and sign < 0 and dist == 0:
                continue  # underside sitting flush on floor
            raw_faces.append((axis, dist, sign, b0, b1, tex))

# Split large room faces cleanly along block footprints or 256-unit grid so lightmaps stay <= 17x17
def emit_quad(axis, dist, sign, u0, u1, v0, v1, tex):
    a1, a2 = [k for k in range(3) if k != axis]
    # Subdivide into <=256-unit tiles so Quake/GoldSrc lightmap blocks stay within 16x16 luxels
    us = []
    x = u0
    while x < u1:
        nx = min(u1, x + 256)
        us.append((x, nx))
        x = nx
    vs = []
    y = v0
    while y < v1:
        ny = min(v1, y + 256)
        vs.append((y, ny))
        y = ny
    for ua, ub in us:
        for va, vb in vs:
            lo = [dist, dist, dist]
            hi = [dist, dist, dist]
            lo[a1], hi[a1] = ua, ub
            lo[a2], hi[a2] = va, vb
            # Skip floor tiles completely covered by solid block bottoms
            mid = [(lo[k] + hi[k]) * 0.5 for k in range(3)]
            mid[axis] = dist + sign * 0.5
            if not empty(mid, HULLS[0]):
                continue
            # Highlight Sparring Pit floor with amber texture
            ftex = tex
            if axis == 2 and sign > 0 and dist == 0 and 288 <= mid[0] <= 928 and -320 <= mid[1] <= 320:
                ftex = 4
            corners = []
            for u, v in ((ua, va), (ub, va), (ub, vb), (ua, vb)):
                p = [0, 0, 0]
                p[axis], p[a1], p[a2] = dist, u, v
                corners.append(tuple(p))
            normal = [0, 0, 0]
            normal[axis] = sign
            e1 = [corners[1][k] - corners[0][k] for k in range(3)]
            e2 = [corners[2][k] - corners[0][k] for k in range(3)]
            cross = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]]
            if sum(cross[k] * normal[k] for k in range(3)) > 0:
                corners.reverse()
            pn = plane_index(axis, dist)
            side = 0 if sign > 0 else 1
            ti = texinfo_for(axis, ftex)
            first = len(surfedges)
            base = len(verts)
            verts.extend(corners)
            for i in range(4):
                edges.append((base + i, base + (i + 1) % 4))
                surfedges.append(len(edges) - 1)
            s_vec, t_vec, _ = texinfos[ti]
            ss = [sum(c[k] * s_vec[k] for k in range(3)) + s_vec[3] for c in corners]
            ts = [sum(c[k] * t_vec[k] for k in range(3)) + t_vec[3] for c in corners]
            smin, smax = math.floor(min(ss) / 16), math.ceil(max(ss) / 16)
            tmin, tmax = math.floor(min(ts) / 16), math.ceil(max(ts) / 16)
            w, h = smax - smin + 1, tmax - tmin + 1
            lightofs = len(lighting)
            for j in range(h):
                for i in range(w):
                    s, t = (smin + i) * 16, (tmin + j) * 16
                    p = [0.0, 0.0, 0.0]
                    p[axis] = dist + sign * 2.0
                    p[a1], p[a2] = s, t
                    lighting.extend(light_rgb(p))
            faces.append(dict(plane=pn, side=side, firstedge=first, numedges=4, texinfo=ti, lightofs=lightofs,
                              axis=axis, dist=dist, sign=sign, lo=tuple(lo), hi=tuple(hi)))


for axis, dist, sign, r0, r1, tex in raw_faces:
    a1, a2 = [k for k in range(3) if k != axis]
    emit_quad(axis, dist, sign, r0[a1], r1[a1], r0[a2], r1[a2], tex)


def face_node(f):
    a = f["axis"]
    c = [(f["lo"][k] + f["hi"][k]) / 2 for k in range(3)]
    c[a] = f["dist"]
    for ni, n in enumerate(nodes):
        if n[0] == f["plane"] and all(n[3][k] <= c[k] <= n[4][k] for k in range(3)):
            return ni
    return len(nodes)


for f in faces:
    f["node"] = face_node(f)
faces.sort(key=lambda f: f["node"])
node_faces = [[0, 0] for _ in nodes]
for fi, f in enumerate(faces):
    if f["node"] < len(nodes):
        nf = node_faces[f["node"]]
        if not nf[1]:
            nf[0] = fi
        nf[1] += 1

for li, lf in enumerate(leafs):
    if lf["contents"] != -1:
        continue
    for fi, f in enumerate(faces):
        a = f["axis"]
        face_side = lf["mins"][a] if f["sign"] > 0 else lf["maxs"][a]
        if face_side != f["dist"]:
            continue
        if all(lf["mins"][k] < f["hi"][k] and lf["maxs"][k] > f["lo"][k] for k in range(3) if k != a):
            lf["faces"].append(fi)

marksurfaces = []
for lf in leafs:
    lf["firstmark"] = len(marksurfaces)
    marksurfaces.extend(lf["faces"])

# Single open diorama room: every empty leaf sees every other empty leaf
nvis = len(leafs) - 1
vis = bytearray()
full_row = bytearray((nvis + 7) // 8)
for lj in range(1, len(leafs)):
    full_row[(lj - 1) >> 3] |= 1 << ((lj - 1) & 7)
for li, lf in enumerate(leafs):
    if li == 0:
        lf["visofs"] = -1
    else:
        lf["visofs"] = len(vis)
        vis.extend(full_row)


# --- embedded Stiletto miptex textures (BSP30 with per-texture RGB palette) ----

def make_miptex(name, c_bg, c_grid, c_accent):
    size = 64
    hdr = name.encode().ljust(16, b"\0") + struct.pack("<II", size, size)
    data = b""
    offs = []
    for m in range(4):
        s = size >> m
        offs.append(40 + len(data))
        buf = bytearray(s * s)
        for y in range(s):
            for x in range(s):
                gx = (x << m) & 63
                gy = (y << m) & 63
                if gx < 3 or gy < 3:
                    idx = 1
                elif gx > 58 or gy > 58:
                    idx = 2
                else:
                    idx = 0
                buf[y * s + x] = idx
        data += bytes(buf)
    pal = bytearray(256 * 3)
    pal[0:3] = bytes(c_bg)
    pal[3:6] = bytes(c_grid)
    pal[6:9] = bytes(c_accent)
    data += struct.pack("<H", 256) + bytes(pal) + b"\0\0"
    return hdr + struct.pack("<4I", *offs) + data


texs = [
    make_miptex("hub_wall",    (44, 44, 50),  (62, 62, 72),  (90, 42, 46)),
    make_miptex("hub_floor",   (56, 58, 66),  (74, 78, 88),  (44, 46, 52)),
    make_miptex("hub_cabinet", (135, 36, 44), (190, 56, 64), (48, 22, 26)),
    make_miptex("hub_server",  (32, 108, 132),(56, 165, 198),(22, 54, 68)),
    make_miptex("hub_spar",    (112, 82, 38), (176, 128, 52),(66, 48, 24)),
    make_miptex("hub_club",    (96, 54, 136), (146, 86, 196),(48, 28, 70)),
    make_miptex("hub_sky",     (22, 24, 34),  (26, 28, 40),  (20, 22, 30)),
]
texlump = struct.pack("<I", len(texs))
ofs = 4 + 4 * len(texs)
blob = b""
for t in texs:
    texlump += struct.pack("<i", ofs + len(blob))
    blob += t
texlump += blob


# --- entities ------------------------------------------------------------------

ENTITIES = [
    {"classname": "worldspawn", "message": "Stiletto Online Hub", "hub_sparring_mins": "288 -320 -16", "hub_sparring_maxs": "928 320 256"},
    # Central concourse spawns
    {"classname": "info_player_start", "origin": "0 0 40", "angle": "180"},
    {"classname": "info_player_deathmatch", "origin": "0 0 40", "angle": "180"},
    {"classname": "info_player_deathmatch", "origin": "0 -96 40", "angle": "90"},
    {"classname": "info_player_deathmatch", "origin": "0 96 40", "angle": "270"},
    # Fast-travel warp targets
    {"classname": "info_target", "hub_type": "warp", "zone": "plaza",    "origin": "0 0 40",      "angle": "180"},
    {"classname": "info_target", "hub_type": "warp", "zone": "cabinets", "origin": "-512 0 40",   "angle": "180"},
    {"classname": "info_target", "hub_type": "warp", "zone": "servers",  "origin": "0 620 40",    "angle": "90"},
    {"classname": "info_target", "hub_type": "warp", "zone": "sparring", "origin": "440 0 40",    "angle": "0"},
    {"classname": "info_target", "hub_type": "warp", "zone": "clubs",    "origin": "-208 -680 40","angle": "270"},
    {"classname": "info_target", "hub_type": "warp", "zone": "private",  "origin": "208 -680 40", "angle": "270"},
    # 8 Duel Cabinets (cab_01..cab_08)
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_01", "origin": "-672 -288 40", "angle": "0",   "label": "Duel Cabinet #1"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_02", "origin": "-672 -96 40",  "angle": "0",   "label": "Duel Cabinet #2"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_03", "origin": "-672 96 40",   "angle": "0",   "label": "Duel Cabinet #3"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_04", "origin": "-672 288 40",  "angle": "0",   "label": "Duel Cabinet #4"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_05", "origin": "-352 -288 40", "angle": "180", "label": "Duel Cabinet #5"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_06", "origin": "-352 -96 40",  "angle": "180", "label": "Duel Cabinet #6"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_07", "origin": "-352 96 40",   "angle": "180", "label": "Duel Cabinet #7"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "cabinet", "station_id": "cab_08", "origin": "-352 288 40",  "angle": "180", "label": "Duel Cabinet #8"},
    # Quick Play Terminal
    {"classname": "info_target", "hub_type": "station", "station_kind": "quickplay", "station_id": "qp_01", "origin": "-160 416 40", "angle": "270", "label": "Quick Play Terminal"},
    # 4 Live Nearby Server Kiosks + Regional Server Board
    {"classname": "info_target", "hub_type": "station", "station_kind": "server_kiosk", "station_id": "srv_0", "origin": "-352 768 40", "angle": "270", "label": "Nearby Server #1"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "server_kiosk", "station_id": "srv_1", "origin": "-160 768 40", "angle": "270", "label": "Nearby Server #2"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "server_kiosk", "station_id": "srv_2", "origin": "160 768 40",  "angle": "270", "label": "Nearby Server #3"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "server_kiosk", "station_id": "srv_3", "origin": "352 768 40",  "angle": "270", "label": "Nearby Server #4"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "servers",      "station_id": "srv_board", "origin": "0 896 40", "angle": "270", "label": "Regional Server Board"},
    # Proximity Club Board & Private Room Gate
    {"classname": "info_target", "hub_type": "station", "station_kind": "clubs",   "station_id": "club_board",   "origin": "-208 -800 40", "angle": "90", "label": "Proximity Clubs Board"},
    {"classname": "info_target", "hub_type": "station", "station_kind": "private", "station_id": "private_gate", "origin": "208 -800 40",  "angle": "90", "label": "Private Room Gate"},
]

ent_text = ""
for e in ENTITIES:
    ent_text += "{\n"
    for k, v in e.items():
        ent_text += f'"{k}" "{v}"\n'
    ent_text += "}\n"
entities_bytes = ent_text.encode("ascii") + b"\0"


def pack_planes():
    b = b""
    for axis, dist in planes:
        n = [0.0, 0.0, 0.0]
        n[axis] = 1.0
        b += struct.pack("<4fi", *n, dist, axis)
    return b


def bbox_short(lo, hi):
    return [max(-32768, min(32767, int(v))) for v in list(lo) + list(hi)]


lumps = [None] * 15
lumps[0] = entities_bytes
lumps[1] = pack_planes()
lumps[2] = texlump
lumps[3] = b"".join(struct.pack("<3f", *v) for v in verts)
lumps[4] = bytes(vis)
lumps[5] = b"".join(struct.pack("<i2h6h2H", n[0], n[1], n[2], *bbox_short(n[3], n[4]), *node_faces[i])
                    for i, n in enumerate(nodes))
lumps[6] = b"".join(struct.pack("<8f2i", *s, *t, tex, 0) for s, t, tex in texinfos)
lumps[7] = b"".join(struct.pack("<hhihh4Bi", f["plane"], f["side"], f["firstedge"], f["numedges"], f["texinfo"],
                                0, 255, 255, 255, f["lightofs"]) for f in faces)
lumps[8] = bytes(lighting)
lumps[9] = b"".join(struct.pack("<i2h", n[0], n[1], n[2]) for n in clipnodes)
lumps[10] = b"".join(struct.pack("<ii6h2H4B", lf["contents"], lf["visofs"], *bbox_short(lf["mins"], lf["maxs"]),
                                 lf["firstmark"], len(lf["faces"]), 0, 0, 0, 0) for lf in leafs)
lumps[11] = b"".join(struct.pack("<H", m) for m in marksurfaces)
lumps[12] = b"".join(struct.pack("<2H", *e) for e in edges)
lumps[13] = b"".join(struct.pack("<i", e) for e in surfedges)
wmin = [min(r[0][k] for r in ROOMS) for k in range(3)]
wmax = [max(r[1][k] for r in ROOMS) for k in range(3)]
lumps[14] = struct.pack("<9f4i3i", *wmin, *wmax, 0, 0, 0, root0, clip_roots[0], clip_roots[1], clip_roots[2],
                        len(leafs) - 1, 0, len(faces))

data = bytearray(struct.pack("<i", 30) + b"\0" * (15 * 8))
for i, l in enumerate(lumps):
    while len(data) % 4:
        data.append(0)
    struct.pack_into("<ii", data, 4 + i * 8, len(data), len(l))
    data += l

os.makedirs(os.path.dirname(OUT_BSP), exist_ok=True)
with open(OUT_BSP, "wb") as f:
    f.write(data)

# Also write Valve 220 .map source for TrenchBroom editing
TEX_NAMES = ["hub_wall", "hub_floor", "hub_cabinet", "hub_server", "hub_spar", "hub_club", "hub_sky"]


def brush_box(b0, b1, texname):
    x0, y0, z0 = b0
    x1, y1, z1 = b1
    return (
        "{\n"
        f"( {x0} {y1} {z1} ) ( {x1} {y1} {z1} ) ( {x1} {y0} {z1} ) {texname} [ 1 0 0 0 ] [ 0 -1 0 0 ] 0 1 1\n"
        f"( {x0} {y0} {z0} ) ( {x1} {y0} {z0} ) ( {x1} {y1} {z0} ) {texname} [ 1 0 0 0 ] [ 0 -1 0 0 ] 0 1 1\n"
        f"( {x0} {y1} {z1} ) ( {x0} {y0} {z1} ) ( {x0} {y0} {z0} ) {texname} [ 0 1 0 0 ] [ 0 0 -1 0 ] 0 1 1\n"
        f"( {x1} {y1} {z0} ) ( {x1} {y0} {z0} ) ( {x1} {y0} {z1} ) {texname} [ 0 1 0 0 ] [ 0 0 -1 0 ] 0 1 1\n"
        f"( {x1} {y1} {z1} ) ( {x0} {y1} {z1} ) ( {x0} {y1} {z0} ) {texname} [ 1 0 0 0 ] [ 0 0 -1 0 ] 0 1 1\n"
        f"( {x1} {y0} {z0} ) ( {x0} {y0} {z0} ) ( {x0} {y0} {z1} ) {texname} [ 1 0 0 0 ] [ 0 0 -1 0 ] 0 1 1\n"
        "}\n"
    )


with open(OUT_MAP, "w") as mf:
    mf.write('// Game: Stiletto Proto (Bulwark/Nuclide)\n// Format: Valve\n{\n')
    for k, v in ENTITIES[0].items():
        mf.write(f'"{k}" "{v}"\n')
    # Floor, ceiling, and outer perimeter walls
    mf.write(brush_box((-1056, -1056, -32), (1056, 1056, 0), "hub_floor"))
    mf.write(brush_box((-1056, -1056, 768), (1056, 1056, 800), "hub_sky"))
    mf.write(brush_box((-1056, -1056, 0), (-1024, 1056, 768), "hub_wall"))
    mf.write(brush_box((1024, -1056, 0), (1056, 1056, 768), "hub_wall"))
    mf.write(brush_box((-1024, -1056, 0), (1024, -1024, 768), "hub_wall"))
    mf.write(brush_box((-1024, 1024, 0), (1024, 1056, 768), "hub_wall"))
    for b0, b1, tid in BLOCKS:
        mf.write(brush_box(b0, b1, TEX_NAMES[tid]))
    mf.write("}\n")
    for e in ENTITIES[1:]:
        mf.write("{\n")
        for k, v in e.items():
            mf.write(f'"{k}" "{v}"\n')
        mf.write("}\n")

print(f"Built {OUT_BSP}: {len(nodes)} nodes, {len(leafs)} leafs, {len(clipnodes)} clipnodes, {len(faces)} faces, {len(data)} bytes")
print(f"Built {OUT_MAP}")
