#!/usr/bin/env python3
"""
Move a clip's root joint up or down inside an IQM, frame by frame.

Retargeted air clips can sit well above the hull (Clazy's air roll keeps the
ball at standing-pelvis height, roughly a body height over Vagrant's origin).
This lowers or raises the root of one clip, easing the offset in over the
first frames so a clip that starts from a standing pose can still start
where the previous one left off.

  shift_iqm_clip_root.py --src in.iqm --out out.iqm \
      --clip Jmp_FrontAir_Roll_Loop --dz -50
  shift_iqm_clip_root.py ... --clip Jmp_FrontAir_Roll_Start --dz-from 0 --dz -50
  shift_iqm_clip_root.py ... --clip Jmp_FrontAir_Roll_End --dz-from -50 --dz 0 --ramp 10

Each --clip takes the --dz/--dz-from/--ramp that follow it; several clips can
be given in one run. The offset goes linearly from dz-from (default: dz) at
frame 0 to dz at frame `ramp` (default: the last frame) and stays at dz after.
Bounds move with the root. Other clips, the mesh and the joints are kept
(re-encoded through retarget_iqm.write_iqm_with_appended_anims).
"""

import argparse
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from retarget_iqm import IQMFile, write_iqm_with_appended_anims  # noqa: E402


def parse_jobs(argv):
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--src', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--clip', action='append', required=True)
    ap.add_argument('--dz', action='append', type=float, required=True)
    ap.add_argument('--dz-from', action='append', default=None)
    ap.add_argument('--ramp', action='append', default=None)
    args = ap.parse_args(argv)
    if len(args.dz) != len(args.clip):
        ap.error('give one --dz per --clip')

    # --dz-from / --ramp are optional per clip: pair them up by position in argv
    jobs = []
    cur = None
    for i, a in enumerate(argv):
        if a == '--clip':
            cur = {'clip': argv[i + 1], 'dz': None, 'dz_from': None, 'ramp': None}
            jobs.append(cur)
        elif cur is not None and a == '--dz':
            cur['dz'] = float(argv[i + 1])
        elif cur is not None and a == '--dz-from':
            cur['dz_from'] = float(argv[i + 1])
        elif cur is not None and a == '--ramp':
            cur['ramp'] = int(argv[i + 1])
    for j in jobs:
        if j['dz'] is None:
            ap.error(f"--clip {j['clip']} has no --dz after it")
        if j['dz_from'] is None:
            j['dz_from'] = j['dz']
    return args, jobs


def main():
    args, jobs = parse_jobs(sys.argv[1:])
    iqm = IQMFile(args.src)
    roots = [j['index'] for j in iqm.joints if j['parent'] < 0]
    frames = [iqm.decode_frame(i) for i in range(iqm.num_frames)]
    bounds = list(iqm.bounds)

    for job in jobs:
        anim = iqm.amap.get(job['clip'])
        if anim is None:
            sys.exit(f"{args.src}: no clip {job['clip']}")
        nf = anim['num_frames']
        ramp = job['ramp'] if job['ramp'] is not None else max(1, nf - 1)
        for f in range(nf):
            t = min(1.0, f / ramp) if ramp > 0 else 1.0
            dz = job['dz_from'] + (job['dz'] - job['dz_from']) * t
            fi = anim['first_frame'] + f
            frame = list(frames[fi])
            for r in roots:
                (tx, ty, tz), q, s = frame[r]
                frame[r] = ((tx, ty, tz + dz), q, s)
            frames[fi] = frame
            if fi < len(bounds):
                b = list(bounds[fi])
                b[2] += dz
                b[5] += dz
                bounds[fi] = tuple(b)
        print(f"  {job['clip']}: dz {job['dz_from']:+.1f} -> {job['dz']:+.1f} over {ramp} frames ({nf} frames)")

    size, fc = write_iqm_with_appended_anims(iqm, frames, list(iqm.anims), bounds, args.out)
    print(f"Wrote {args.out} ({size:,} bytes, {fc} channels)")


if __name__ == '__main__':
    main()
