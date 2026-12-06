"""Compare the Godot scene's staged export against the original FTEW data."""
from pathlib import Path
import json
import math
import re
import struct

ROOT = Path(__file__).resolve().parents[2]


def read_world(path):
    data = path.read_bytes()
    magic, version, size, models = struct.unpack_from('<4s3I', data)
    assert (magic, version, size) == (b'FTEW', 1, len(data))
    sections = {}
    for i in range(5):
        tag, offset, length, count = struct.unpack_from('<4s3I', data, 16+i*16)
        sections[tag.decode()] = (offset, length, count)
    def records(tag):
        offset, length, count = sections[tag]
        return offset, count
    materials, meshes, instances, colliders = [], [], [], []
    offset, count = records('MATL')
    for _ in range(count):
        n, = struct.unpack_from('<I', data, offset); offset += 4
        materials.append(data[offset:offset+n].decode()); offset += n
    offset, count = records('MESH')
    for _ in range(count):
        mat, nv, ni = struct.unpack_from('<3I', data, offset); offset += 12
        vertices = [struct.unpack_from('<9f', data, offset+i*36) for i in range(nv)]
        offset += nv*36
        indices = struct.unpack_from('<%dI' % ni, data, offset); offset += ni*4
        meshes.append((materials[mat], vertices, indices))
    offset, count = records('INST')
    for _ in range(count):
        instances.append(struct.unpack_from('<3I12f', data, offset)); offset += 60
    offset, count = records('COLL')
    for _ in range(count):
        model, contents, *bounds, np = struct.unpack_from('<2I6fI', data, offset); offset += 36
        planes = [struct.unpack_from('<4f', data, offset+i*16) for i in range(np)]
        offset += np*16
        colliders.append((model, contents, bounds, planes))
    offset, length, _ = sections['ENTS']
    entities = [dict(re.findall(r'"([^"\n]+)"\s+"([^"\n]*)"', block))
                for block in re.findall(r'\{([^{}]*)\}', data[offset:offset+length-1].decode())]
    return dict(models=models, meshes=meshes, instances=instances, colliders=colliders, entities=entities)


def near(a, b, eps=0.002):
    return len(a) == len(b) and all(abs(x-y) <= eps for x,y in zip(a,b))


def main():
    source = read_world(ROOT/'base/maps/duel_alley.ftew')
    exported = read_world(ROOT/'worldsrc/build/duel_alley_godot/maps/duel_alley.ftew')
    # OverviewCamera adds a native waiting view; the imported geometry and
    # gameplay entities must still match. Camera pose is tested in Godot.
    for world in (source, exported):
        world['entities'] = [e for e in world['entities'] if e['classname'] != 'info_intermission']
    for key in ('models',): assert source[key] == exported[key], key
    for key in ('meshes','instances','colliders','entities'):
        assert len(source[key]) == len(exported[key]), key
    mesh_errors = [0.0]*9
    for a,b in zip(source['meshes'],exported['meshes']):
        assert a[0] == b[0] and a[2] == b[2] and len(a[1]) == len(b[1]), 'Material/topology changed'
        for va,vb in zip(a[1],b[1]):
            for i in range(9): mesh_errors[i] = max(mesh_errors[i],abs(va[i]-vb[i]))
            assert near(va[:3],vb[:3]), ('Position changed', va, vb)
            assert near(va[3:5],vb[3:5],0.002), ('UV changed',va,vb)
            assert near(va[5:],vb[5:],1/255+1e-6), 'Vertex colors changed'
    for a,b in zip(source['instances'],exported['instances']):
        assert a[:3] == b[:3] and near(a[3:],b[3:]), 'Instance transform/flags changed'
    remaining = exported['colliders'][:]
    for a in source['colliders']:
        match = next((b for b in remaining if a[:2] == b[:2] and near(a[2],b[2])), None)
        assert match is not None, ('Missing collider',a[:3])
        remaining.remove(match)
        assert all(any(near(p,q) for q in match[3]) for p in a[3]), ('Collision plane lost',a,match)
        assert all(any(near(q,p) for p in a[3]) for q in match[3]), 'Unexpected collision plane'
    for a,b in zip(source['entities'],exported['entities']):
        assert a['classname'] == b['classname']
        for key,value in a.items():
            if key == 'origin': assert near(list(map(float,value.split())),list(map(float,b[key].split())))
            elif key == 'angle':
                yaw = float(b['angles'].split()[1])
                assert math.isclose((float(value)-yaw+180)%360-180,0,abs_tol=1e-4)
            else: assert value == b[key], (key,value,b)
    report = {'ok':True,'triangles':sum(len(m[2])//3 for m in source['meshes']),
              'colliders':len(source['colliders']),'models':source['models'],
              'entities':len(source['entities']),'max_vertex_attribute_error':mesh_errors}
    (ROOT/'worldsrc/build/duel_alley_godot/roundtrip.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report,indent=2))


if __name__ == '__main__': main()
