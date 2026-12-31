#!/usr/bin/env python3
"""Give ArchStiletto's Switch Axe its own bone.

The axe meshes are skinned rigidly to the left hand (AL-03), so the left hand
can't leave the axe. This appends a joint `axe` (child of AL-03, identity in
the bind and in every existing clip, so those look exactly the same) and
skins the axe to it. A clip that frees the left hand then moves `axe` so it
stays in the right hand (make_claw_clips.py).

  add_axe_bone.py --iqm in.iqm --out out.iqm
"""
import argparse
import os
import struct
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from retarget_iqm import IQMFile, write_iqm_with_appended_anims

HAND = 'AL-03'
AXE = 'axe'
AXE_MESH = 'Switch Axe weapon'
IQM_BLENDINDEXES = 4
IDENTITY = ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0, 1.0), (1.0, 1.0, 1.0))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--iqm', required=True)
    ap.add_argument('--out', required=True)
    args = ap.parse_args()

    m = IQMFile(args.iqm)
    if AXE in m.jmap:
        sys.exit(f'{args.iqm} already has a joint named {AXE}')
    frames = [m.decode_frame(i) + [IDENTITY] for i in range(m.num_frames)]
    hand, axe = m.jmap[HAND], m.num_joints

    data = bytearray(m.data)
    blend = next(v for v in (struct.unpack_from('<5I', data, m.ofs_va + i * 20)
                             for i in range(m.num_va)) if v[0] == IQM_BLENDINDEXES)
    if blend[2] != 1 or blend[3] != 4:
        sys.exit('expected ubyte4 blend indexes')
    moved = 0
    for i in range(m.num_meshes):
        name, _, first, count = struct.unpack_from('<4I', data, m.ofs_meshes + i * 24)
        if m.get_str(name) != AXE_MESH:
            continue
        for ofs in range(blend[4] + first * 4, blend[4] + (first + count) * 4):
            if data[ofs] == hand:
                data[ofs] = axe
        moved += count
    if not moved:
        sys.exit(f'no mesh named {AXE_MESH}')

    m.text = bytes(m.text.rstrip(b'\0')) + b'\0'
    name_ofs = len(m.text)
    m.text += AXE.encode() + b'\0'
    joints = data[m.ofs_joints:m.ofs_joints + m.num_joints * 48]
    joints += struct.pack('<Ii10f', name_ofs, hand, *IDENTITY[0], *IDENTITY[1], *IDENTITY[2])
    m.ofs_joints = len(data)
    data += joints
    m.data = bytes(data)
    m.joints.append({'index': axe, 'name': AXE, 'name_ofs': name_ofs, 'parent': hand,
                     't': IDENTITY[0], 'q': IDENTITY[1], 's': IDENTITY[2]})
    m.num_joints += 1
    write_iqm_with_appended_anims(m, frames, m.anims, m.bounds, args.out)
    print(f'Wrote {args.out}: {moved} axe vertices moved to joint {axe} ({AXE})')


if __name__ == '__main__':
    main()
