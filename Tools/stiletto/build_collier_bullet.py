"""Bake the authored Godot bullet visual; keep gameplay collision unchanged by default."""
from pathlib import Path
import argparse
import json
import re
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'Tools/mhp3-blender'))
from inspect_iqm import read_iqm


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True, help='Godot console executable')
    parser.add_argument('--sync-collision', action='store_true', help='Explicitly replace gameplay bounds with exported visual body bounds')
    args = parser.parse_args()
    build = ROOT/'worldsrc/build/collier_bullet'
    build.mkdir(parents=True, exist_ok=True)
    subprocess.run([args.godot, '--headless', '--path', str(ROOT/'worldsrc'),
        '--script', 'res://tools/export_collier_bullet.gd', '--log-file', str(build/'godot-export.log')], check=True, timeout=40)
    model = ROOT/'base/models/projectiles/collier_bullet.iqm'
    subprocess.run([str(ROOT/'Tools/iqmtool64.exe'), str(model), str(build/'bullet.iqe')], check=True)
    report = json.loads((build/'manifest.json').read_text())
    info = read_iqm(model)
    assert len(info['meshes']) == 2
    body = next(mesh for mesh in info['meshes'] if mesh['name'] == 'body')
    data = model.read_bytes()
    offset = info['vertex_arrays'][0]['offset'] + body['first_vertex']*12
    vertices = list(struct.iter_unpack('<3f', data[offset:offset+body['vertices']*12]))
    bounds = [[func(v[axis] for v in vertices) for axis in range(3)] for func in (min,max)]
    for actual, expected in zip(bounds, [report['mins'],report['maxs']]):
        assert max(abs(a-b) for a,b in zip(actual,expected)) < 0.0001
    if not args.sync_collision:
        print('Verified visual capsule bounds; gameplay collision preserved:', bounds)
        return
    path = ROOT/'base/decls/def/weapons/collier_sidearm.def'
    text = path.read_text()
    start = text.index('entityDef projectile_collier\n')
    block = text[start:]
    for key in ('mins','maxs'):
        value = ' '.join(f'{v:.6f}' for v in report[key])
        block, count = re.subn(r'("'+key+r'"\s+")[^"]*(")', lambda m:m[1]+value+m[2], block)
        assert count == 1
    path.write_text(text[:start]+block)
    print('Verified exported capsule geometry and synced collision bounds:', bounds)


if __name__ == '__main__':
    main()
