#!/usr/bin/env python3
"""
Convert a GoldSrc studio model (MDL v10, plus CSO .seq sequence banks) to IQM v2.

Written for Collier (models/player/jennifer2/jennifer2.mdl) so the Clazy base
clips can be appended with Tools/retarget_iqm.py, like joker.iqm and damus.iqm.

What is kept:
  * the bones, with their names and parents (so "Bip01 Spine" etc. still work);
  * one submodel per body part (--body picks the bodygroup value, default 0);
  * the chosen sequences, one blend each (aim sequences take the middle blend,
    which is pitch 0 on CS-style 9-blend player sequences), at their own fps
    and loop flag, with STUDIO_X/Y/Z motion zeroed as the GoldSrc renderer does.

What is not kept: hitboxes, attachments, events, controllers and the other
blends. Every vertex follows exactly one bone, as in GoldSrc.

The root bone's bind position is lowered by --bind-drop so that the bind pose
stands on the same floor as the sequences (GoldSrc player sequences put the
origin at the hull centre, 36 units above the feet, while the reference pose
puts it on the floor).

Usage:
  mdl_to_iqm.py --mdl jennifer2.mdl --seq jennifer21.seq ... --out collier.iqm \
      --material 0=models/player/hero_colors/collier --sequences idle1 walk ...
"""

import argparse
import math
import os
import struct
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retarget_iqm import (IQMFile, mat3_to_quat, pad4, qnorm, qrot, vadd,  # noqa: E402
                          write_iqm_with_appended_anims)

STUDIO_LOOPING = 1
STUDIO_X, STUDIO_Y, STUDIO_Z = 1, 2, 4
IQM_LOOP = 1


def cstr(b):
    return b.split(b'\0')[0].decode('latin1')


def euler_quat(ax, ay, az):
    """GoldSrc studio bone angles (radians, x roll, y pitch, z yaw) -> xyzw."""
    sr, cr = math.sin(ax), math.cos(ax)
    sp, cp = math.sin(ay), math.cos(ay)
    sy, cy = math.sin(az), math.cos(az)
    # R = Rz * Ry * Rx (AngleMatrix)
    m = [
        [cy * cp, cy * sp * sr - sy * cr, cy * sp * cr + sy * sr],
        [sy * cp, sy * sp * sr + cy * cr, sy * sp * cr - cy * sr],
        [-sp, cp * sr, cp * cr],
    ]
    return mat3_to_quat(m)


class Seq:
    pass


def read_seqdescs(d, base_off, count):
    out = []
    for i in range(count):
        o = base_off + i * 176
        s = Seq()
        s.label = cstr(d[o:o + 32])
        (s.fps, s.flags, s.activity, s.actweight, s.numevents, s.eventindex,
         s.numframes, s.numpivots, s.pivotindex, s.motiontype,
         s.motionbone) = struct.unpack_from('<fiiiiiiiiii', d, o + 32)
        s.numblends, s.animindex = struct.unpack_from('<ii', d, o + 120)
        s.seqgroup = struct.unpack_from('<i', d, o + 156)[0]
        s.data = d
        out.append(s)
    return out


class StudioModel:
    def __init__(self, path):
        d = self.d = open(path, 'rb').read()
        if d[:4] != b'IDST' or struct.unpack_from('<i', d, 4)[0] != 10:
            raise ValueError(f'{path}: not a GoldSrc MDL v10')
        nb, bi = struct.unpack_from('<ii', d, 140)
        self.bones = []
        for i in range(nb):
            o = bi + i * 112
            self.bones.append({
                'name': cstr(d[o:o + 32]),
                'parent': struct.unpack_from('<i', d, o + 32)[0],
                'value': struct.unpack_from('<6f', d, o + 64),
                'scale': struct.unpack_from('<6f', d, o + 88),
            })
        ns, si = struct.unpack_from('<ii', d, 164)
        self.seqs = [s for s in read_seqdescs(d, si, ns) if s.seqgroup == 0]
        self.numtex, self.texidx = struct.unpack_from('<ii', d, 180)
        self.textures = []
        for t in range(self.numtex):
            o = self.texidx + t * 80
            flags, w, h, _ = struct.unpack_from('<iiii', d, o + 64)
            self.textures.append((cstr(d[o:o + 64]), flags, w, h))
        nref, _, sidx = struct.unpack_from('<iii', d, 192)
        self.skins = list(struct.unpack_from(f'<{nref}h', d, sidx)) if nref else []
        self.numbp, self.bpidx = struct.unpack_from('<ii', d, 204)

    def add_seq_bank(self, path):
        """CSO .seq: i32 count, i32 descriptor offset; animation offsets are in
        the original compiled model's address space and the data starts right
        after the 8-byte header at the lowest referenced offset."""
        d = open(path, 'rb').read()
        n, idx = struct.unpack_from('<II', d, 0)
        ss = read_seqdescs(d, idx, n)
        base = min(min(s.eventindex, s.animindex) for s in ss) - 8
        for s in ss:
            s.animindex -= base
        self.seqs += ss

    def find(self, label):
        for s in self.seqs:
            if s.label == label:
                return s
        raise KeyError(label)

    def frame_local(self, seq, frame, blend):
        """Decode one frame of one blend into per-bone (t, q, s)."""
        d = seq.data
        nb = len(self.bones)
        base = seq.animindex + blend * nb * 12
        out = []
        for b, bone in enumerate(self.bones):
            ao = base + b * 12
            offs = struct.unpack_from('<6H', d, ao)
            ch = []
            for j in range(6):
                v = bone['value'][j]
                if offs[j]:
                    p = ao + offs[j]
                    k = frame
                    while True:
                        valid, total = d[p], d[p + 1]
                        if total == 0 or total > k:
                            break
                        k -= total
                        p += (valid + 1) * 2
                    if valid > k:
                        raw = struct.unpack_from('<h', d, p + (k + 1) * 2)[0]
                    else:
                        raw = struct.unpack_from('<h', d, p + valid * 2)[0]
                    v += raw * bone['scale'][j]
                ch.append(v)
            x, y, z = ch[:3]
            if b == seq.motionbone:
                if seq.motiontype & STUDIO_X:
                    x = 0.0
                if seq.motiontype & STUDIO_Y:
                    y = 0.0
                if seq.motiontype & STUDIO_Z:
                    z = 0.0
            out.append(((x, y, z), euler_quat(*ch[3:]), (1.0, 1.0, 1.0)))
        return out

    def submodels(self, body):
        d = self.d
        for bp in range(self.numbp):
            o = self.bpidx + bp * 76
            nm, base, mi = struct.unpack_from('<iii', d, o + 64)
            sel = (body // base) % nm if base else 0
            yield mi + sel * 112

    def geometry(self, body):
        """Yield (texture index, [(bone, pos, norm, s, t) x3]) per triangle, in bone space."""
        d = self.d
        for mo in self.submodels(body):
            nmesh, meshidx, nverts, vinfo, vidx, nnorms, ninfo, nidx = \
                struct.unpack_from('<iiiiiiii', d, mo + 72)
            if not nverts:
                continue
            vbone = d[vinfo:vinfo + nverts]
            nbone = d[ninfo:ninfo + nnorms]
            for me in range(nmesh):
                numtris, triidx, skinref = struct.unpack_from('<iii', d, meshidx + me * 20)
                tex = self.skins[skinref] if skinref < len(self.skins) else skinref
                p = triidx
                while True:
                    cnt = struct.unpack_from('<h', d, p)[0]
                    p += 2
                    if cnt == 0:
                        break
                    fan = cnt < 0
                    cnt = abs(cnt)
                    vs = []
                    for _ in range(cnt):
                        vi, ni, s, t = struct.unpack_from('<4h', d, p)
                        p += 8
                        vs.append((vbone[vi],
                                   struct.unpack_from('<3f', d, vidx + vi * 12),
                                   nbone[ni],
                                   struct.unpack_from('<3f', d, nidx + ni * 12),
                                   s, t))
                    for i in range(2, cnt):
                        if fan:
                            tri = (vs[0], vs[i - 1], vs[i])
                        elif i % 2 == 0:
                            tri = (vs[i - 2], vs[i - 1], vs[i])
                        else:
                            tri = (vs[i - 1], vs[i - 2], vs[i])
                        yield tex, tri


STUDIO_NF_MASKED = 0x40


def write_texture_png(mdl, index, path):
    from PIL import Image  # only needed for --texture-png
    d = mdl.d
    o = mdl.texidx + index * 80
    flags, w, h, ofs = struct.unpack_from('<iiii', d, o + 64)
    pix = d[ofs:ofs + w * h]
    pal = d[ofs + w * h:ofs + w * h + 768]
    img = Image.frombytes('P', (w, h), pix)
    img.putpalette(pal)
    img = img.convert('RGBA')
    if flags & STUDIO_NF_MASKED:
        alpha = Image.frombytes('L', (w, h), bytes(0 if p == 255 else 255 for p in pix))
        img.putalpha(alpha)
    img.save(path)
    print(f'Wrote {path} ({w}x{h}{", masked" if flags & STUDIO_NF_MASKED else ""})')


def fk(joints, local):
    wp, wq = [], []
    for i, j in enumerate(joints):
        t, q, _ = local[i]
        p = j['parent']
        if p < 0:
            wp.append(t)
            wq.append(q)
        else:
            wp.append(vadd(wp[p], qrot(wq[p], t)))
            wq.append(qnorm(qmul_(wq[p], q)))
    return wp, wq


def qmul_(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by,
            aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw,
            aw * bw - ax * bx - ay * by - az * bz)


def frame_bounds(joints, local):
    wp, _ = fk(joints, local)
    minx = min(p[0] for p in wp) - 14.0
    miny = min(p[1] for p in wp) - 14.0
    minz = min(p[2] for p in wp) - 6.0
    maxx = max(p[0] for p in wp) + 14.0
    maxy = max(p[1] for p in wp) + 14.0
    maxz = max(p[2] for p in wp) + 14.0
    xyrad = max(math.hypot(minx, miny), math.hypot(maxx, maxy),
                math.hypot(minx, maxy), math.hypot(maxx, miny))
    rad = max(math.hypot(xyrad, minz), math.hypot(xyrad, maxz))
    return (minx, miny, minz, maxx, maxy, maxz, xyrad, rad)


def write_geometry_iqm(path, joints, meshes, verts, tris):
    """IQM v2 with meshes and joints only; anims are added by the shared writer."""
    text = bytearray(b'\0')

    def s(name):
        ofs = len(text)
        text.extend(name.encode('utf-8') + b'\0')
        return ofs

    mesh_recs = [(s(m['name']), s(m['material']), m['first_vertex'], m['num_vertexes'],
                  m['first_triangle'], m['num_triangles']) for m in meshes]
    joint_recs = [(s(j['name']), j['parent'], *j['t'], *j['q'], 1.0, 1.0, 1.0) for j in joints]
    pad4(text)

    nv = len(verts)
    out = bytearray(124)
    ofs_text = len(out)
    out.extend(text)
    ofs_meshes = len(out)
    for r in mesh_recs:
        out.extend(struct.pack('<6I', *r))
    arrays = [
        (0, 7, 3, b''.join(struct.pack('<3f', *v['pos']) for v in verts)),       # position
        (1, 7, 2, b''.join(struct.pack('<2f', *v['uv']) for v in verts)),        # texcoord
        (2, 7, 3, b''.join(struct.pack('<3f', *v['norm']) for v in verts)),      # normal
        (4, 1, 4, b''.join(struct.pack('<4B', v['bone'], 0, 0, 0) for v in verts)),   # blendindexes
        (5, 1, 4, b''.join(struct.pack('<4B', 255, 0, 0, 0) for _ in verts)),          # blendweights
    ]
    ofs_va = len(out)
    out.extend(b'\0' * (20 * len(arrays)))
    for i, (kind, fmt, size, blob) in enumerate(arrays):
        pad4(out)
        struct.pack_into('<5I', out, ofs_va + 20 * i, kind, 0, fmt, size, len(out))
        out.extend(blob)
    pad4(out)
    ofs_tri = len(out)
    for t in tris:
        out.extend(struct.pack('<3I', *t))
    ofs_joints = len(out)
    for r in joint_recs:
        out.extend(struct.pack('<Ii10f', *r))
    hdr = struct.pack('<16s27I', b'INTERQUAKEMODEL\0', 2, len(out), 0,
                      len(text), ofs_text, len(meshes), ofs_meshes,
                      len(arrays), nv, ofs_va, len(tris), ofs_tri, 0,
                      len(joints), ofs_joints, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    out[:124] = hdr
    with open(path, 'wb') as f:
        f.write(out)


def main():
    ap = argparse.ArgumentParser(description='GoldSrc MDL v10 (+ CSO .seq banks) to IQM v2')
    ap.add_argument('--mdl', required=True)
    ap.add_argument('--seq', nargs='*', default=[], help='CSO .seq banks, in order')
    ap.add_argument('--out', required=True)
    ap.add_argument('--body', type=int, default=0, help='bodygroup value (default 0)')
    ap.add_argument('--material', action='append', default=[],
                    help='TEXINDEX=material name (default: the texture file name)')
    ap.add_argument('--texture-png', action='append', default=[],
                    help='TEXINDEX=path.png: also write that embedded 8-bit texture as '
                         'a PNG (masked textures get palette index 255 transparent)')
    ap.add_argument('--bind-drop', type=float, default=36.0,
                    help='lower the root bind position by this much (default 36)')
    ap.add_argument('--lower', action='append', default=[],
                    help='PREFIX=DZ: lower the root of sequences whose label starts with '
                         'PREFIX by DZ units (e.g. crouch=18 puts CS crouch feet, which '
                         'stand on the crouch hull, at standing mins like the rest)')
    ap.add_argument('--sequences', nargs='+', required=True,
                    help='sequence labels to keep; LABEL@BLEND picks a blend '
                         '(default: middle blend)')
    args = ap.parse_args()

    mdl = StudioModel(args.mdl)
    for bank in args.seq:
        mdl.add_seq_bank(bank)

    for spec in args.texture_png:
        idx, path = spec.split('=', 1)
        write_texture_png(mdl, int(idx), path)

    materials = {}
    for spec in args.material:
        idx, name = spec.split('=', 1)
        materials[int(idx)] = name

    # Joints: the reference pose (bone values), root dropped onto the floor.
    joints = []
    for b in mdl.bones:
        t = tuple(b['value'][:3])
        if b['parent'] < 0:
            t = (t[0], t[1], t[2] - args.bind_drop)
        joints.append({'name': b['name'], 'parent': b['parent'],
                       't': t, 'q': euler_quat(*b['value'][3:])})
    bind_local = [(j['t'], j['q'], (1.0, 1.0, 1.0)) for j in joints]
    bwp, bwq = fk(joints, bind_local)

    # Geometry, grouped by texture, with vertices welded on (vert, norm, s, t).
    by_tex = {}
    for tex, tri in mdl.geometry(args.body):
        by_tex.setdefault(tex, []).append(tri)
    verts, tris, meshes = [], [], []
    for tex in sorted(by_tex):
        name, _, w, h = mdl.textures[tex]
        weld = {}
        first_v, first_t = len(verts), len(tris)
        for tri in by_tex[tex]:
            ids = []
            for bone, pos, nbone, norm, s, t in tri:
                key = (bone, pos, nbone, norm, s, t)
                if key not in weld:
                    weld[key] = len(verts)
                    verts.append({
                        'pos': vadd(bwp[bone], qrot(bwq[bone], pos)),
                        'norm': qrot(bwq[nbone], norm),
                        'uv': (s / w, t / h),
                        'bone': bone,
                    })
                ids.append(weld[key])
            tris.append(tuple(ids))
        stem = os.path.splitext(name)[0]
        meshes.append({'name': stem, 'material': materials.get(tex, stem),
                       'first_vertex': first_v, 'num_vertexes': len(verts) - first_v,
                       'first_triangle': first_t, 'num_triangles': len(tris) - first_t})

    with tempfile.TemporaryDirectory() as tmp:
        geo = os.path.join(tmp, 'geometry.iqm')
        write_geometry_iqm(geo, joints, meshes, verts, tris)
        iqm = IQMFile(geo)

        lower = [(pfx, float(dz)) for pfx, dz in (spec.split('=', 1) for spec in args.lower)]
        frames, anims, bounds = [], [], []
        for spec in args.sequences:
            label, _, blend = spec.partition('@')
            seq = mdl.find(label)
            b = int(blend) if blend else seq.numblends // 2
            dz = sum(d for pfx, d in lower if label.startswith(pfx))
            first = len(frames)
            for f in range(seq.numframes):
                local = mdl.frame_local(seq, f, b)
                if dz:
                    for j, joint in enumerate(joints):
                        if joint['parent'] < 0:
                            t, q, sc = local[j]
                            local[j] = ((t[0], t[1], t[2] - dz), q, sc)
                frames.append(local)
                bounds.append(frame_bounds(joints, local))
            anims.append({'name': label, 'name_ofs': None, 'first_frame': first,
                          'num_frames': seq.numframes, 'framerate': seq.fps,
                          'flags': IQM_LOOP if seq.flags & STUDIO_LOOPING else 0})
            print(f'  {label:28s} blend {b}/{seq.numblends} frames {seq.numframes:3d} '
                  f'fps {seq.fps:g}{" loop" if seq.flags & STUDIO_LOOPING else ""}'
                  f'{f" lowered {dz:g}" if dz else ""}')
        size, fc = write_iqm_with_appended_anims(iqm, frames, anims, bounds, args.out)
    print(f'Wrote {args.out}: {len(joints)} joints, {len(meshes)} meshes, {len(verts)} verts, '
          f'{len(tris)} tris, {len(anims)} anims, {len(frames)} frames, {size:,} bytes')


if __name__ == '__main__':
    main()
