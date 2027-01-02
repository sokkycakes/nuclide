#!/usr/bin/env python3
"""Author ArchStiletto's air stall twirl clips on mhp3_hunter.iqm.

sokky 2026-12-30: his air stall is a spin in the air, like a twirl, not the
Clazy TurnAir clip. Each clip holds one airborne pose (a frame of a clip
already in the IQM, normally the retargeted Clazy jump) and turns the whole
body one full revolution about the vertical axis through COG. Arms and the
Switch Axe come with the pose, so both hands stay on the axe.

  Arch_Twirl_L  counter-clockwise from above (turning left)
  Arch_Twirl_R  clockwise (turning right)

The turn eases out (fast start, settles facing forward again) and the body
banks into the spin, peaking mid-turn. Usage:

  make_arch_twirl.py --iqm in.iqm --out out.iqm [--pose Jump_Up_A_Loop:6]
"""
import argparse
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from retarget_iqm import (IQMFile, qmul, qconj, qnorm, qhemi,
                          write_iqm_with_appended_anims)

FPS = 60.0


def axis_quat(axis, deg):
    h = math.radians(deg) / 2.0
    s = math.sin(h)
    return (axis[0] * s, axis[1] * s, axis[2] * s, math.cos(h))


def frame_bounds(model, trs):
    wp, _, _ = model.fk(trs)
    # The axe swings well past the body; pad like retarget_iqm does.
    minx = min(p[0] for p in wp) - 14.0
    miny = min(p[1] for p in wp) - 14.0
    minz = min(p[2] for p in wp) - 6.0
    maxx = max(p[0] for p in wp) + 14.0
    maxy = max(p[1] for p in wp) + 14.0
    maxz = max(p[2] for p in wp) + 14.0
    xy = max(math.hypot(minx, miny), math.hypot(maxx, maxy),
             math.hypot(minx, maxy), math.hypot(maxx, miny))
    rad = max(math.hypot(xy, minz), math.hypot(xy, maxz))
    return (minx, miny, minz, maxx, maxy, maxz, xy, rad)


def twirl_frames(model, pose, direction, seconds, bank):
    cog = model.jmap['COG']
    parent = model.joints[cog]['parent']
    _, base_wq, _ = model.fk(pose)
    pw = base_wq[parent]
    pw_inv = qconj(pw)
    t_cog, q_cog, s_cog = pose[cog]
    count = int(round(seconds * FPS)) + 1
    frames = []
    for i in range(count):
        t = i / (count - 1)
        # Ease out: most of the revolution early, settling forward at the end.
        turn = 1.0 - (1.0 - t) ** 2.4
        yaw = direction * 360.0 * turn
        lean = bank * math.sin(math.pi * t) * direction
        # World-space yaw, then a bank about the body's own forward axis.
        w = qmul(axis_quat((0.0, 0.0, 1.0), yaw), axis_quat((1.0, 0.0, 0.0), -lean))
        q = qnorm(qmul(pw_inv, qmul(w, qmul(pw, q_cog))))
        q = qhemi(q, q_cog)
        f = list(pose)
        f[cog] = (t_cog, q, s_cog)
        frames.append(f)
    return frames


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--iqm', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--pose', default='Jump_Up_A_Loop:6',
                    help='clip:frame holding the airborne pose')
    ap.add_argument('--seconds', type=float, default=0.5)
    ap.add_argument('--bank', type=float, default=14.0, help='peak bank, degrees')
    args = ap.parse_args()

    model = IQMFile(args.iqm)
    clip, _, frame = args.pose.partition(':')
    a = model.amap[clip]
    pose = model.decode_frame(a['first_frame'] + int(frame or 0))

    frames = [model.decode_frame(i) for i in range(model.num_frames)]
    anims = list(model.anims)
    bounds = list(model.bounds) if model.bounds else [frame_bounds(model, f) for f in frames]
    names = {x['name'] for x in anims}
    for name, direction in (('Arch_Twirl_L', 1.0), ('Arch_Twirl_R', -1.0)):
        if name in names:
            print(f'  [skip] {name} already exists')
            continue
        out = twirl_frames(model, pose, direction, args.seconds, args.bank)
        anims.append({'name': name, 'name_ofs': None, 'first_frame': len(frames),
                      'num_frames': len(out), 'framerate': FPS, 'flags': 0})
        frames.extend(out)
        bounds.extend(frame_bounds(model, f) for f in out)
        print(f'  {name}: {len(out)} frames from {args.pose}')
    write_iqm_with_appended_anims(model, frames, anims, bounds, args.out)
    print(f'Wrote {args.out}')


if __name__ == '__main__':
    main()
