"""Rebuild duel_alley.ftew from the current Valve 220 MAP (requires Pillow).

Run from any directory: python Tools/stiletto/convert_duel_alley_ftew.py
This deliberately supports this map's world/detail/ladder entity set only.
Convex volumes retain solid interiors; render meshes are not collision shells.
"""
from pathlib import Path
from itertools import combinations
from collections import OrderedDict
import hashlib
import io
import json
import math
import re
import struct
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / 'base'
SOURCE = BASE / 'maps/duel_alley.map'
DEST = BASE / 'maps/duel_alley.ftew'
EPS = 0.002


def sub(a, b):
    return tuple(x-y for x, y in zip(a, b))


def dot(a, b):
    return sum(x*y for x, y in zip(a, b))


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def unit(v):
    length = math.sqrt(dot(v, v))
    if length < 1e-10:
        raise ValueError('Degenerate brush plane')
    return tuple(x/length for x in v)


def parse_map(text):
    entities, depth = [], 0
    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.split('//', 1)[0].strip()
        if not line:
            continue
        if line == '{':
            depth += 1
            if depth == 1:
                entity = {'props': OrderedDict(), 'brushes': []}
                entities.append(entity)
            elif depth == 2:
                brush = []
                entity['brushes'].append(brush)
            else:
                raise ValueError('Unsupported nested geometry at line %d' % lineno)
        elif line == '}':
            depth -= 1
            if depth < 0:
                raise ValueError('Unbalanced MAP')
        elif depth == 1:
            match = re.fullmatch(r'"([^"\n]+)"\s+"([^"\n]*)"', line)
            if not match:
                raise ValueError('Unsupported entity data at line %d' % lineno)
            entity['props'][match[1]] = match[2]
        elif depth == 2:
            tokens = line.translate(str.maketrans('()[]', '    ')).split()
            if len(tokens) not in (21, 24):
                raise ValueError('Expected Valve 220 face at line %d' % lineno)
            points = [tuple(map(float, tokens[i:i+3])) for i in (0, 3, 6)]
            normal = unit(cross(sub(points[2], points[0]), sub(points[1], points[0])))
            brush.append({'plane': (*normal, dot(normal, points[0])), 'texture': tokens[9],
                          'u': tuple(map(float, tokens[10:14])),
                          'v': tuple(map(float, tokens[14:18])),
                          'scale': tuple(float(t) or 1 for t in tokens[19:21])})
        else:
            raise ValueError('Unexpected MAP data at line %d' % lineno)
    if depth or not entities or entities[0]['props'].get('classname') != 'worldspawn':
        raise ValueError('Incomplete MAP/worldspawn')
    return entities


def brush_geometry(faces):
    planes = [f['plane'] for f in faces]
    vertices = []
    for a, b, c in combinations(planes, 3):
        bc, ca, ab = cross(b, c), cross(c, a), cross(a, b)
        det = dot(a[:3], bc)
        if abs(det) < 1e-9:
            continue
        p = tuple((a[3]*bc[i]+b[3]*ca[i]+c[3]*ab[i])/det for i in range(3))
        if all(dot(n[:3], p) <= n[3]+EPS for n in planes):
            if not any(dot(sub(p, q), sub(p, q)) < EPS**2 for q in vertices):
                vertices.append(p)
    if len(vertices) < 4:
        raise ValueError('Empty or malformed convex brush')
    polygons = []
    for face in faces:
        n = face['plane'][:3]
        poly = [p for p in vertices if abs(dot(n, p)-face['plane'][3]) < EPS]
        if len(poly) < 3:
            raise ValueError('Redundant/empty brush face')
        center = tuple(sum(p[i] for p in poly)/len(poly) for i in range(3))
        u = unit(sub(poly[0], center))
        v = cross(n, u)
        # FTEW/Godot front faces are clockwise as seen from outside.
        poly.sort(key=lambda p: -math.atan2(dot(sub(p, center), v), dot(sub(p, center), u)))
        polygons.append((face, poly))
    mins = tuple(min(p[i] for p in vertices) for i in range(3))
    maxs = tuple(max(p[i] for p in vertices) for i in range(3))
    # Axial and edge bevels make swept player boxes match convex brush collision.
    def add_plane(n, d):
        if not any(dot(n, q[:3]) > 1-1e-7 and abs(d-q[3]) < EPS for q in planes):
            planes.append((*n, d))
    axes = [(1., 0., 0.), (0., 1., 0.), (0., 0., 1.)]
    for axis in axes:
        for sign in (-1, 1):
            n = tuple(x*sign for x in axis)
            add_plane(n, max(dot(n, p) for p in vertices))
    for _, poly in polygons:
        for p, q in zip(poly, poly[1:]+poly[:1]):
            edge = sub(q, p)
            for axis in axes:
                n = cross(edge, axis)
                if dot(n, n) < 1e-10:
                    continue
                n = unit(n)
                for sign in (-1, 1):
                    candidate = tuple(x*sign for x in n)
                    d = dot(candidate, p)
                    if all(dot(candidate, r) <= d+EPS for r in vertices):
                        add_plane(candidate, d)
    if len(planes) > 64:
        raise ValueError('FTEW collider plane budget exceeded')
    return polygons, mins, maxs, planes


def convert():
    entities = parse_map(SOURCE.read_text(encoding='utf-8-sig'))
    materials, meshes, colliders, native_entities = OrderedDict(), OrderedDict(), [], []
    resources, models, brushes = {}, 1, 0

    def material(texture):
        if texture in materials:
            return materials[texture]
        path = next((BASE / ('textures/'+texture+ext) for ext in ('.png', '.tga', '.jpg')
                     if (BASE / ('textures/'+texture+ext)).is_file()), None)
        if path is None:
            raise ValueError('Missing source texture: '+texture)
        with Image.open(path) as img:
            size = img.size
        digest = hashlib.sha256(texture.encode()).hexdigest()[:16]
        name = 'textures/fteworld/duel_alley/'+digest
        native = BASE / ('textures/'+texture+'.mat')
        shader = native.read_text() if native.exists() else ''
        mask = '#MASK=0.5#MASKLT' if 'MASK=0.5' in shader else ''
        surface = ' surfaceparm glass\n' if 'surfaceParm glass' in shader else ''
        if mask:
            surface += ' surfaceparm trans\n surfaceparm nonsolid\n'
        source_path = path.relative_to(BASE).as_posix()
        # The shipped runtime has no JPEG decoder. Keep the source untouched
        # and publish a lossless PNG beside this map's generated material.
        if path.suffix.lower() == '.jpg':
            buffer = io.BytesIO()
            with Image.open(path) as img:
                img.convert('RGB').save(buffer, format='PNG')
            source_path = name+'.png'
            resources[source_path] = buffer.getvalue()
        resources[name+'.mat'] = ('{\n'+surface+' program defaultwall#VERTEXLIT'+mask+
            '\n diffusemap '+source_path+'\n {\n  map $diffuse\n  rgbgen vertex\n'+
            ('  alphaFunc GE128\n  depthWrite\n' if mask else '')+' }\n}\n').encode()
        result = (len(materials), name, size, source_path)
        materials[texture] = result
        return result

    for entity in entities:
        props = entity['props'].copy()
        classname = props['classname']
        if classname not in ('worldspawn', 'func_detail', 'func_ladder', 'info_player_deathmatch'):
            raise ValueError('Unsupported entity: '+classname)
        model = 0
        if classname == 'func_ladder':
            model = models
            models += 1
            props['model'] = '*%d' % model
            props['origin'] = '0 0 0'
        if classname == 'worldspawn':
            props['sky'] = 'workshop'
            props['skyname'] = 'workshop'
        if classname != 'func_detail':
            native_entities.append(props)
        for brush in entity['brushes']:
            brushes += 1
            polygons, mins, maxs, planes = brush_geometry(brush)
            # The decorative ladder rungs use a nonsolid material; the separate
            # func_ladder model supplies the actual climb volume.
            if not all(f['texture'] == 'measure/ladder' for f in brush):
                colliders.append((model, mins, maxs, planes))
            for face, poly in polygons:
                if face['texture'] in ('common/caulk', 'common/climb'):
                    continue
                mat, _, size, _ = material(face['texture'])
                verts, indices = meshes.setdefault((model, mat), ([], []))
                first = len(verts)
                for p in poly:
                    uv = [(dot(face[key][:3], p)/face['scale'][i]+face[key][3])/size[i]
                          for i, key in enumerate(('u', 'v'))]
                    verts.append((*p, *uv, 1., 1., 1., 1.))
                for i in range(1, len(poly)-1):
                    indices.extend((first, first+i, first+i+1))

    mat_data = b''.join(struct.pack('<I', len(v[1]))+v[1].encode('ascii') for v in materials.values())
    mesh_data, inst_data = bytearray(), bytearray()
    triangles = 0
    for idx, ((model, mat), (verts, indices)) in enumerate(meshes.items()):
        if len(verts) > 65535:
            raise ValueError('Mesh vertex limit exceeded')
        mesh_data += struct.pack('<3I', mat, len(verts), len(indices))
        mesh_data += b''.join(struct.pack('<9f', *v) for v in verts)
        mesh_data += struct.pack('<%dI' % len(indices), *indices)
        inst_data += struct.pack('<3I12f', idx, model, 1, 1,0,0, 0,1,0, 0,0,1, 0,0,0)
        triangles += len(indices)//3
    if triangles > 50000:
        raise ValueError('FTEW triangle limit exceeded')
    coll_data = bytearray()
    for model, mins, maxs, planes in colliders:
        coll_data += struct.pack('<2I6fI', model, 1, *mins, *maxs, len(planes))
        coll_data += b''.join(struct.pack('<4f', *p) for p in planes)
    ent_data = ''.join('{\n'+''.join('"%s" "%s"\n' % pair for pair in e.items())+'}\n'
                       for e in native_entities).encode()+b'\0'
    sections = [(b'MATL', mat_data, len(materials)), (b'MESH', mesh_data, len(meshes)),
                (b'INST', inst_data, len(meshes)), (b'COLL', coll_data, len(colliders)),
                (b'ENTS', ent_data, 1)]
    header = bytearray(struct.pack('<4s3I', b'FTEW', 1, 96+sum(len(s[1]) for s in sections), models))
    offset = 96
    for tag, data, count in sections:
        header += struct.pack('<4s3I', tag, offset, len(data), count)
        offset += len(data)
    output = header+b''.join(s[1] for s in sections)
    for side in ('rt', 'lf', 'up', 'dn', 'ft', 'bk'):
        if not (BASE / ('gfx/env/workshop'+side+'.tga')).is_file():
            raise ValueError('Missing workshop sky face: '+side)
    for path, data in resources.items():
        target = BASE/path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    staging = DEST.with_suffix('.ftew.tmp')
    staging.write_bytes(output)
    staging.replace(DEST)
    way = BASE/'data/duel_alley.way'
    if way.exists():
        (BASE/'data/duel_alley.ftew.way').write_bytes(way.read_bytes())
    report = {'source': SOURCE.relative_to(ROOT).as_posix(),
              'source_sha256': hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
              'output': DEST.relative_to(ROOT).as_posix(),
              'output_sha256': hashlib.sha256(output).hexdigest(), 'bytes': len(output),
              'brushes': brushes, 'triangles': triangles, 'meshes': len(meshes),
              'colliders': len(colliders), 'models': models, 'entities': native_entities,
              'materials': {k: {'material': v[1], 'texture': v[3], 'size': v[2]} for k, v in materials.items()}}
    report_path = ROOT/'worldsrc/build/duel_alley_ftew_conversion.json'
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, indent=2)+'\n')
    print(json.dumps({k: v for k, v in report.items() if k not in ('materials', 'entities')}, indent=2))


if __name__ == '__main__':
    convert()
