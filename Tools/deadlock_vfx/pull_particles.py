#!/usr/bin/env python3
"""Recursively decompile Deadlock particle systems plus their materials/textures.

usage: pull_particles.py OUTDIR root.vpcf [root2.vpcf ...]
Writes decompiled .vpcf/.vmat and .png textures under OUTDIR, preserving VPK paths,
and OUTDIR/deps.json mapping each resource to the resources it references.
"""
import json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
VRF = os.environ.get('VRF_CLI', 'Source2Viewer-CLI')  # ValveResourceFormat CLI
VPK = os.environ.get('DEADLOCK_VPK', os.path.expanduser('~/.local/share/Steam/steamapps/common/Deadlock/game/citadel/pak01_dir.vpk'))
REF = re.compile(r'(?:resource_name|resource):"([^"]+\.(?:vpcf|vmat|vtex|vmdl|vsnap))"|"([a-z0-9_/\-]+\.(?:vpcf|vmat|vtex|vmdl|png|tga))"')


def extract(path, out):
    """Decompile one VPK path (without _c) into out; return local file path or None."""
    r = subprocess.run([VRF, '-i', VPK, '-f', path + '_c', '-d', '-o', out, '-q'],
                       capture_output=True, text=True)
    for cand in (os.path.join(out, path), os.path.join(out, path + '_c')):
        if os.path.exists(cand):
            return cand
    # textures decompile to png next to the path
    base = os.path.join(out, os.path.splitext(path)[0])
    for ext in ('.png', '.exr', '.tga'):
        if os.path.exists(base + ext):
            return base + ext
    sys.stderr.write(f'MISS {path}: {r.stdout.strip()[-200:]} {r.stderr.strip()[-200:]}\n')
    return None


def main():
    out = sys.argv[1]
    todo = list(sys.argv[2:])
    deps, seen = {}, set()
    while todo:
        p = todo.pop()
        if p in seen:
            continue
        seen.add(p)
        local = extract(p, out)
        if not local or not local.endswith(('.vpcf', '.vmat')):
            deps[p] = []
            continue
        txt = open(local, encoding='utf-8', errors='replace').read()
        refs = sorted({a or b for a, b in REF.findall(txt)} - {p})
        deps[p] = refs
        for ref in refs:
            if ref.endswith(('.vpcf', '.vmat', '.vtex')):
                todo.append(ref)
    json.dump(deps, open(os.path.join(out, 'deps.json'), 'w'), indent=1, sort_keys=True)
    print(f'{len(seen)} resources')


if __name__ == '__main__':
    main()
