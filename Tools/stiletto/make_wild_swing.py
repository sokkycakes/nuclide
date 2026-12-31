#!/usr/bin/env python3
"""Author ArchStiletto's primary attack, a Wild Swing style axe sweep.

sokky 2026-12-31: replace the main swing (weapon_11_015) with an attack based
on the Switch Axe's Wild Swing in Monster Hunter Rise, made the way the claw
was: the original was studied for its path and timing only, and this clip is
posed here from our own key table on ArchStiletto's skeleton. No Capcom
animation data is read or stored.

Three clips make the alternating figure-eight. A click plays Arch_WildSwing
(over his left); clicking again while it recovers chains Arch_WildSwing_Chain_R
(the mirror, over his right), then Arch_WildSwing_Chain_L, and so on. Chained
clips start from the previous clip's follow-through pose at CHAIN (= fireRate)
and share its hit window. What the opening key table describes:
  wind-up   both hands rise to the left shoulder, the axe falls back behind him
  swing     the head comes up over his left side, drops across the front at
            knee to waist height while he squats and twists right, then carries
            on round to his right and behind him
  recovery  he stands back up into the native idle grip

The axe stays rigid in the left hand (AL-03 carries it), and the right hand is
held on the shaft at its native grip by two-bone IK. Hips drop with the legs
solved by IK so the feet stay planted. Hit sockets (axe_head_*) ride along.

  make_wild_swing.py --iqm in.iqm --out out.iqm

Rerunning replaces existing clips of the same names.
"""
import argparse
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from retarget_iqm import (IQMFile, qmul, qconj, qnorm, qhemi, qrot, vadd, vsub,
                          vscale, vdot, vcross, vlen, vnorm, write_iqm_with_appended_anims)
from make_claw_clips import (axis_quat, slerp, smooth, hermite,
                             set_world_rot, frame_bounds)

CLIP = 'Arch_WildSwing'
CHAIN_R = 'Arch_WildSwing_Chain_R'
CHAIN_L = 'Arch_WildSwing_Chain_L'
FPS = 60.0
BASE = ('weapon_02_001', 0)
SECONDS = 1.30

# Model frame: x forward, y left, z up (units). Columns:
# time s, hand midpoint relative to COG, shaft direction (grip -> head),
# chest yaw deg (+ left), forward lean deg, hip drop units.
# Time 0 is replaced by the idle pose; the hands blend in over the first keys.
KEYS = [
    (0.00, (8.9, -2.0, -0.3), (-0.32, -0.90, -0.30), 0, 0, 0),
    (0.14, (4.0, 6.0, 9.0), (-0.70, -0.55, -0.45), 20, -2, 1),
    (0.30, (-2.0, 6.0, 14.0), (-0.85, -0.27, -0.46), 32, -4, 2),
    (0.37, (6.0, 4.0, 12.0), (-0.90, -0.22, -0.38), 30, 0, 4),
    (0.40, (14.0, 1.0, 7.0), (-0.98, -0.04, -0.15), 24, 6, 6),
    (0.435, (15.0, -6.0, 0.0), (-0.92, 0.30, 0.25), 12, 12, 8),
    (0.47, (12.0, -12.0, -4.0), (-0.40, 0.75, 0.53), -4, 18, 9),
    (0.50, (6.0, -14.0, -6.0), (0.32, 0.77, 0.55), -18, 22, 10),
    (0.535, (0.0, -14.0, -6.0), (0.88, 0.42, 0.12), -32, 25, 10),
    (0.567, (-3.0, -14.0, -5.0), (0.97, -0.04, -0.22), -42, 25, 10),
    (0.60, (-5.0, -14.0, -4.0), (0.76, -0.60, -0.20), -50, 23, 9),
    (0.633, (-8.0, -13.0, -2.0), (0.34, -0.93, -0.12), -56, 20, 8),
    (0.667, (-11.0, -12.0, 1.0), (-0.48, -0.87, -0.06), -58, 16, 7),
    (0.70, (-12.0, -11.0, 4.0), (-0.78, -0.60, -0.20), -56, 12, 6),
    (0.85, (-6.0, -8.0, 6.0), (-0.70, -0.70, -0.25), -34, 6, 3),
    (1.05, (4.0, -4.0, 2.0), (-0.45, -0.85, -0.28), -10, 2, 1),
    (1.283, (8.9, -2.0, -0.3), (-0.32, -0.90, -0.30), 0, 0, 0),
]
CONTACT = 0.567   # axe pointing straight ahead
CHAIN = 0.85      # follow-through: the next swing may start from here (fireRate)
IDLE_KEY = KEYS[0][1:]


def mirror(k):
    t, mid, shaft, yaw, lean, drop = k
    return (t, (mid[0], -mid[1], mid[2]), (shaft[0], -shaft[1], shaft[2]), -yaw, lean, drop)


def chain_keys(start, swing):
    """A chained swing starts from the follow-through pose `start`, reaches
    the ready pose by 0.30 s and then runs the swing keys on the same clock
    as the opening swing, so all three clips share one hit window."""
    return [(0.0,) + start[1:]] + swing


_K = next(k for k in KEYS if k[0] == CHAIN)
_SWING = [k for k in KEYS if 0.30 <= k[0] <= CHAIN]
# Mashing alternates: opening swing over the left (KEYS), then the mirror
# over the right, then over the left again from the right's follow-through.
KEYS_CHAIN_R = chain_keys(_K, [mirror(k) for k in _SWING] + [
    (1.05, (2.0, 0.0, 4.0), (-0.85, -0.10, -0.35), 10, 2, 1),
    (1.283,) + IDLE_KEY,
])
KEYS_CHAIN_L = chain_keys(mirror(_K), [k for k in KEYS if k[0] >= 0.30])
CLIPS = ((CLIP, KEYS, True), (CHAIN_R, KEYS_CHAIN_R, False), (CHAIN_L, KEYS_CHAIN_L, False))
UP = (0.0, 0.0, 1.0)

SPINE = ['BD-00', 'BD-01']
NECK = 'NK-00'
COG = 'COG'
ARMS = (('AL-01', 'AL-02', 'AL-03', (0.2, 1.0, -0.6)),
        ('AR-01', 'AR-02', 'AR-03', (0.2, -1.0, -0.6)))
LEGS = (('LL-00', 'LL-01', 'LL-02'), ('LR-00', 'LR-01', 'LR-02'))
KNEE_POLE = (1.0, 0.0, 0.0)
LEG_SPREAD = 3.0   # feet step a little wider as he squats


def sample(keys, t):
    ts = [k[0] for k in keys]
    vec = lambda c: tuple(hermite(ts, [k[c][a] for k in keys], t) for a in range(3))
    num = lambda c: hermite(ts, [float(k[c]) for k in keys], t)
    return vec(1), vnorm(vec(2)), num(3), num(4), num(5)


def min_rot(a, b):
    """Shortest rotation taking unit vector a to unit vector b."""
    c = vcross(a, b)
    d = vdot(a, b)
    if d < -0.9999:
        return (0.0, 0.0, 1.0, 0.0)
    return qnorm((c[0], c[1], c[2], 1.0 + d))


def two_bone(m, pose, chain, target, pole):
    """Bend a two-bone chain so its end reaches target, the middle joint
    toward pole. Each bone turns by the smallest rotation that points it at
    its new child position, so the rig's own bone axes and twist are kept."""
    up, mid, end = (m.jmap[b] for b in chain)
    wp, _, _ = m.fk(pose)
    root = wp[up]
    a, b = vlen(vsub(wp[mid], wp[up])), vlen(vsub(wp[end], wp[mid]))
    d = vsub(target, root)
    dist = min(max(vlen(d), abs(a - b) + 0.5), (a + b) * 0.995)
    d = vnorm(d)
    side = vnorm(vsub(pole, vscale(d, vdot(pole, d))))
    ca = (a * a + dist * dist - b * b) / (2 * a * dist)
    knee = vadd(root, vadd(vscale(d, a * ca), vscale(side, a * math.sqrt(max(0.0, 1 - ca * ca)))))
    tip = vadd(root, vscale(d, dist))
    for j, child, goal in ((up, mid, knee), (mid, end, tip)):
        wp, wq, _ = m.fk(pose)
        cur = vnorm(vsub(wp[child], wp[j]))
        want = vnorm(vsub(goal, wp[j]))
        set_world_rot(m, pose, wq, j, qnorm(qmul(min_rot(cur, want), wq[j])))
    return vlen(vsub(tip, target))


def set_world_pos(m, pose, j, pos):
    wp, wq, _ = m.fk(pose)
    p = m.joints[j]['parent']
    t, q, s = pose[j]
    pose[j] = (qrot(qconj(wq[p]), vsub(pos, wp[p])), q, s)


def swing_frames(m, keys, settle_in):
    J = m.jmap
    clip, f0 = BASE
    base = m.decode_frame(m.amap[clip]['first_frame'] + f0)
    wp, wq, _ = m.fk(base)
    cog0 = wp[J[COG]]
    hands0 = [wp[J[arm[2]]] for arm in ARMS]
    hand_q0 = [wq[J[arm[2]]] for arm in ARMS]
    feet0 = [wp[J[leg[2]]] for leg in LEGS]
    feet_q0 = [wq[J[leg[2]]] for leg in LEGS]
    mid0 = vscale(vadd(hands0[0], hands0[1]), 0.5)
    shaft0 = vnorm(vsub(wp[J['axe_head_b']], wp[J['axe_pommel_b']]))
    # Grips in the axe's frame: rigid offsets from the hand midpoint.
    grips = [vsub(h, mid0) for h in hands0]

    frames, worst = [], 0.0
    to_up = min_rot(shaft0, UP)
    # Frame count = SECONDS * FPS so the engine's clip length is SECONDS.
    count = int(round(SECONDS * FPS))
    for i in range(count):
        t = i / FPS
        mid, shaft, yaw, lean, drop = sample(keys, t)
        # The axe's turn is a function of where it points (via straight up;
        # the shaft never points straight down), so a chained clip starting
        # from the same key is the same pose and there is no pop.
        axe_q = qnorm(qmul(min_rot(UP, shaft), to_up))
        # Opening swing blends in from idle; every clip settles back to idle.
        settle = (smooth(t / 0.10) if settle_in else 1.0) * (1.0 - smooth((t - 1.083) / 0.20))
        axe_use = slerp((0.0, 0.0, 0.0, 1.0), axe_q, settle)

        pose = list(base)
        # Hips down, feet planted.
        cog = (cog0[0], cog0[1], cog0[2] - drop)
        set_world_pos(m, pose, J[COG], cog)
        for side, (leg, foot, fq) in enumerate(zip(LEGS, feet0, feet_q0)):
            spread = LEG_SPREAD * (drop / 10.0) * (1 if side == 0 else -1)
            target = (foot[0], foot[1] + spread, foot[2])
            two_bone(m, pose, leg, target, KNEE_POLE)
            _, wq2, _ = m.fk(pose)
            set_world_rot(m, pose, wq2, J[leg[2]], fq)

        n = len(SPINE)
        for b in SPINE:
            _, wq2, _ = m.fk(pose)
            j = J[b]
            turn = qmul(axis_quat((0, 0, 1), yaw / n), axis_quat((0, 1, 0), lean / n))
            set_world_rot(m, pose, wq2, j, qmul(turn, wq2[j]))
        _, wq2, _ = m.fk(pose)
        j = J[NECK]
        back = qmul(axis_quat((0, 1, 0), -lean * 0.6), axis_quat((0, 0, 1), -yaw * 0.6))
        set_world_rot(m, pose, wq2, j, qmul(back, wq2[j]))

        centre = vadd(cog, mid)
        centre = vadd(vscale(mid0, 1.0 - settle), vscale(centre, settle))
        # Keep both grips in reach: slide the axe toward a shoulder that
        # can't get there (the key table is in body proportions, not exact).
        wp2, _, _ = m.fk(pose)
        for _ in range(6):
            moved = False
            for arm, off in zip(ARMS, grips):
                sh = wp2[J[arm[0]]]
                reach = 0.97 * (vlen(vsub(wp2[J[arm[1]]], sh)) + vlen(vsub(wp2[J[arm[2]]], wp2[J[arm[1]]])))
                tgt = vadd(centre, qrot(axe_use, off))
                over = vlen(vsub(tgt, sh)) - reach
                if over > 0.01:
                    centre = vadd(centre, vscale(vnorm(vsub(sh, tgt)), over))
                    moved = True
            if not moved:
                break
        for arm, off, hq in zip(ARMS, grips, hand_q0):
            target = vadd(centre, qrot(axe_use, off))
            worst = max(worst, two_bone(m, pose, arm[:3], target, arm[3]))
            _, wq2, _ = m.fk(pose)
            set_world_rot(m, pose, wq2, J[arm[2]], qmul(axe_use, hq))
        # IK leaves small twists the idle pose doesn't have: fade them out
        # so the last frame is exactly the idle the graph returns to.
        home = smooth((t - 1.10) / 0.17)
        if home > 0:
            pose = [(vadd(vscale(p[0], 1 - home), vscale(b[0], home)), slerp(p[1], b[1], home), p[2])
                    for p, b in zip(pose, base)]
        if frames:
            pose = [(p[0], qhemi(p[1], q[1]), p[2]) for p, q in zip(pose, frames[-1])]
        frames.append(pose)
    return frames, worst


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--iqm', required=True)
    ap.add_argument('--out', required=True)
    args = ap.parse_args()
    m = IQMFile(args.iqm)

    frames, anims, bounds = [], [], []
    names = [c[0] for c in CLIPS]
    for a in m.anims:
        if a['name'] in names:
            continue
        src = range(a['first_frame'], a['first_frame'] + a['num_frames'])
        anims.append(dict(a, first_frame=len(frames)))
        frames.extend(m.decode_frame(i) for i in src)
        if m.bounds:
            bounds.extend(m.bounds[i] for i in src)
    for name, keys, settle_in in CLIPS:
        out, worst = swing_frames(m, keys, settle_in)
        anims.append({'name': name, 'name_ofs': None, 'first_frame': len(frames),
                      'num_frames': len(out), 'framerate': FPS, 'flags': 0})
        frames.extend(out)
        if m.bounds:
            bounds.extend(frame_bounds(m, f) for f in out)
        print(f'{name}: {len(out)} frames, contact {CONTACT} s, chain {CHAIN} s, '
              f'worst hand miss {worst:.1f} units')
    write_iqm_with_appended_anims(m, frames, anims, bounds, args.out)
    print(f'Wrote {args.out}')


if __name__ == '__main__':
    main()
