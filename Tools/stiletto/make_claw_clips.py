#!/usr/bin/env python3
"""Author the left-hand backhand claw melee for ArchStiletto and Collier.

sokky 2026-12-30: "He sort of claws in a backhanded way with his left hand",
naming Drifter's melee in Deadlock as the reference; it replaces Arch's pommel
strike and Collier's normal melee. These clips are posed here from the key
table below on each hero's own skeleton. No Valve animation data is used.

The hand coils across the body to the opposite shoulder, whips straight out in
front with the back of the hand leading, rakes out to the left and hooks down,
then returns to the base pose. The arm is placed with two-bone IK in the aim
frame; the chest winds up and unwinds under it.

  make_claw_clips.py --hero arch|collier --iqm in.iqm --out out.iqm

Arch's Switch Axe stays in his right hand (needs the `axe` joint from
add_axe_bone.py). Rerunning replaces an existing claw clip of the same name.
"""
import argparse
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from retarget_iqm import (IQMFile, qmul, qconj, qnorm, qhemi, qrot, vadd, vsub,
                          vscale, vdot, vcross, vlen, vnorm, mat3_to_quat,
                          write_iqm_with_appended_anims)

FPS = 60.0

# Time (s, contact at 0.165), then in the aim frame (x forward, y left, z up):
# wrist from the left shoulder in arm lengths, elbow pole, finger direction,
# thumb direction; chest yaw (+ left) and forward lean in degrees.
KEYS = [
    (0.000, (0.30, -0.45, -0.30), (0.3, 0.6, -0.8), (0.6, -0.8, 0.1), (0.1, 0.2, 1.0), 0, 0),
    (0.080, (0.16, -0.66, -0.06), (0.7, 0.3, -0.7), (-0.3, -0.9, 0.2), (0.3, 0.1, 1.0), -30, 4),
    (0.115, (0.34, -0.60, 0.04), (0.8, 0.3, -0.5), (-0.1, -1.0, 0.1), (0.3, 0.0, 1.0), -26, 8),
    (0.165, (0.96, -0.06, 0.08), (0.5, 0.6, -0.6), (0.75, -0.65, 0.0), (0.2, 0.2, 1.0), 2, 12),
    (0.200, (0.70, 0.66, 0.04), (0.2, 0.7, -0.7), (0.95, 0.3, 0.0), (0.0, -0.1, 1.0), 20, 9),
    (0.245, (0.18, 0.93, -0.12), (-0.5, 0.6, -0.6), (0.55, 0.8, -0.3), (0.3, 0.1, 1.0), 30, 5),
    (0.310, (-0.04, 0.78, -0.46), (-0.8, 0.5, -0.3), (0.5, 0.45, -0.75), (0.7, 0.1, 0.7), 30, 3),
    (0.420, (0.16, 0.46, -0.66), (-0.8, 0.6, -0.2), (0.8, 0.1, -0.6), (0.5, 0.1, 0.8), 16, 1),
    (0.600, (0.45, 0.10, -0.55), (-0.3, 0.8, -0.6), (0.9, -0.3, -0.2), (0.2, 0.1, 1.0), 0, 0),
]
KEY_CONTACT = 0.165

HEROES = {
    'arch': {
        'clip': 'Arch_Claw', 'base': ('weapon_02_001', 0), 'contact': 0.195, 'seconds': 0.70,
        'spine': ['BD-00', 'BD-01'], 'neck': 'NK-00',
        'arm': ['AL-01', 'AL-02', 'AL-03'], 'hinge': 'y', 'thumb': 'z-',
        # Rake down through chest height: the server sweeps along the arm, and
        # a level swing would pass over a crouching target.
        'drop': 0.30,
        'axe': ('AR-03', 'AL-03', ['axe', 'axe_head_a', 'axe_head_b', 'axe_pommel_a', 'axe_pommel_b']),
    },
    'collier': {
        'clip': 'Collier_Claw', 'base': ('ref_aim_onehanded', 0), 'contact': 0.165, 'seconds': 0.60,
        'spine': ['Bip01 Spine1', 'Bip01 Spine2', 'Bip01 Spine3'], 'neck': 'Bip01 Neck',
        'arm': ['Bip01 L UpperArm', 'Bip01 L Forearm', 'Bip01 L Hand'], 'hinge': 'z', 'thumb': 'y+',
        # The gun is hidden during ALT melee, so the aiming arm drops back.
        'off_arm': ['Bip01 R UpperArm', 'Bip01 R Forearm', 'Bip01 R Hand'],
    },
}


def axis_quat(axis, deg):
    h = math.radians(deg) / 2.0
    s = math.sin(h)
    return (axis[0] * s, axis[1] * s, axis[2] * s, math.cos(h))


def slerp(a, b, t):
    b = qhemi(b, a)
    d = max(-1.0, min(1.0, sum(x * y for x, y in zip(a, b))))
    if d > 0.9995:
        return qnorm(tuple(x + (y - x) * t for x, y in zip(a, b)))
    th = math.acos(d)
    sa, sb = math.sin((1 - t) * th) / math.sin(th), math.sin(t * th) / math.sin(th)
    return qnorm(tuple(sa * x + sb * y for x, y in zip(a, b)))


def smooth(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def hermite(ts, vs, t):
    """Monotone cubic through (ts, vs): no overshoot between keys."""
    if t <= ts[0]:
        return vs[0]
    if t >= ts[-1]:
        return vs[-1]
    n = len(ts)
    d = [(vs[i + 1] - vs[i]) / (ts[i + 1] - ts[i]) for i in range(n - 1)]
    m = [0.0] * n
    for i in range(1, n - 1):
        if d[i - 1] * d[i] > 0:
            m[i] = 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
    k = next(i for i in range(n - 1) if t <= ts[i + 1])
    h = ts[k + 1] - ts[k]
    u = (t - ts[k]) / h
    return ((2 * u**3 - 3 * u**2 + 1) * vs[k] + (u**3 - 2 * u**2 + u) * h * m[k]
            + (-2 * u**3 + 3 * u**2) * vs[k + 1] + (u**3 - u**2) * h * m[k + 1])


def sample(t):
    ts = [k[0] for k in KEYS]
    vec = lambda c: tuple(hermite(ts, [k[c][a] for k in KEYS], t) for a in range(3))
    num = lambda c: hermite(ts, [float(k[c]) for k in KEYS], t)
    return vec(1), vec(2), vec(3), vec(4), num(5), num(6)


def frame_quat(x, ref, which):
    """World rotation with local X along x and local axis `which` near ref."""
    x = vnorm(x)
    r = vnorm(vsub(ref, vscale(x, vdot(ref, x))))
    if which.endswith('-'):
        r = vscale(r, -1.0)
    if which[0] == 'y':
        y, z = r, vcross(x, r)
    else:
        z, y = r, vcross(r, x)
    return qnorm(mat3_to_quat([[x[i], y[i], z[i]] for i in range(3)]))


def set_world_rot(m, pose, wq, j, q):
    p = m.joints[j]['parent']
    t, old, s = pose[j]
    pose[j] = (t, qhemi(qnorm(qmul(qconj(wq[p]), q)), old), s)


def place_arm(m, pose, arm, hinge, target, pole, fingers, thumb, thumb_axis, weight):
    """Two-bone IK (bones run along local +X), blended from the pose by weight."""
    up, fore, hand = (m.jmap[b] for b in arm)
    wp, wq, _ = m.fk(pose)
    shoulder = wp[up]
    a, b = vlen(vsub(wp[fore], wp[up])), vlen(vsub(wp[hand], wp[fore]))
    d = vscale(target, a + b)
    dist = min(max(vlen(d), abs(a - b) + 0.5), (a + b) * 0.985)
    d = vnorm(d)
    side = vnorm(vsub(pole, vscale(d, vdot(pole, d))))
    ca = (a * a + dist * dist - b * b) / (2 * a * dist)
    elbow = vadd(vscale(d, a * ca), vscale(side, a * math.sqrt(max(0.0, 1 - ca * ca))))
    wrist = vscale(d, dist)
    # Both rigs keep the elbow hinge at -(upper x fore).
    normal = vcross(side, d)
    normal = vscale(normal, -1.0 if vdot(normal, vcross(elbow, vsub(wrist, elbow))) > 0 else 1.0)
    q_up = frame_quat(elbow, normal, hinge)
    q_fore = frame_quat(vsub(wrist, elbow), normal, hinge)
    q_hand = frame_quat(fingers, thumb, thumb_axis) if fingers else None
    if q_hand:
        # Carry half of the hand's roll in the forearm.
        rolled = frame_quat(vsub(wrist, elbow), thumb, thumb_axis)
        q_fore = slerp(q_fore, rolled, 0.5)
    for j, q in ((up, q_up), (fore, q_fore), (hand, q_hand)):
        if q is None:
            continue
        _, wq, _ = m.fk(pose)
        old = pose[j]
        set_world_rot(m, pose, wq, j, q)
        pose[j] = (old[0], slerp(old[1], pose[j][1], weight), old[2])
    return shoulder


def claw_frames(m, hero):
    clip, f0 = hero['base']
    base = m.decode_frame(m.amap[clip]['first_frame'] + f0)
    scale = hero['contact'] / KEY_CONTACT
    grip = None
    if 'axe' in hero:
        right, left, sockets = hero['axe']
        r, l = m.jmap[right], m.jmap[left]
        wp, wq, _ = m.fk(base)
        inv = qconj(wq[r])
        grip = [(m.jmap[s], qrot(inv, vsub(wp[m.jmap[s]], wp[r])), qmul(inv, wq[m.jmap[s]]))
                for s in sockets]
    frames = []
    count = int(round(hero['seconds'] * FPS)) + 1
    for i in range(count):
        t = i / FPS
        # Wind-up and strike scale with the contact time; recovery fills the rest.
        if t <= hero['contact']:
            k = t / scale
        else:
            k = KEY_CONTACT + (t - hero['contact']) * (KEYS[-1][0] - KEY_CONTACT) \
                / (hero['seconds'] - hero['contact'])
        wrist, pole, fingers, thumb, yaw, lean = sample(k)
        drop = hero.get('drop', 0.0) * smooth((k - 0.08) / 0.06) * (1.0 - smooth((k - 0.22) / 0.12))
        wrist = (wrist[0], wrist[1], wrist[2] - drop)
        weight = smooth(k / 0.05) * (1.0 - smooth((k - 0.36) / (KEYS[-1][0] - 0.36)))
        pose = list(base)
        n = len(hero['spine'])
        for b in hero['spine']:
            _, wq, _ = m.fk(pose)
            j = m.jmap[b]
            turn = qmul(axis_quat((0, 0, 1), yaw / n), axis_quat((0, 1, 0), lean / n))
            set_world_rot(m, pose, wq, j, qmul(turn, wq[j]))
        _, wq, _ = m.fk(pose)
        j = m.jmap[hero['neck']]
        back = qmul(axis_quat((0, 1, 0), -lean * 0.7), axis_quat((0, 0, 1), -yaw * 0.85))
        head = qmul(back, wq[j])
        set_world_rot(m, pose, wq, j, head)
        place_arm(m, pose, hero['arm'], hero['hinge'], wrist, pole, fingers, thumb,
                  hero['thumb'], weight)
        if 'off_arm' in hero:
            place_arm(m, pose, hero['off_arm'], hero['hinge'], (0.25, -0.30, -0.62),
                      (-0.7, -0.5, -0.3), None, None, None, weight)
        if grip:
            wp, wq, _ = m.fk(pose)
            inv = qconj(wq[l])
            for s, off, rot in grip:
                pos = vadd(wp[r], qrot(wq[r], off))
                pose[s] = (qrot(inv, vsub(pos, wp[l])),
                           qhemi(qnorm(qmul(inv, qmul(wq[r], rot))), pose[s][1]), pose[s][2])
        if frames:
            pose = [(p[0], qhemi(p[1], q[1]), p[2]) for p, q in zip(pose, frames[-1])]
        frames.append(pose)
    return frames


def frame_bounds(m, trs):
    wp, _, _ = m.fk(trs)
    lo = [min(p[a] for p in wp) - 14.0 for a in range(3)]
    hi = [max(p[a] for p in wp) + 14.0 for a in range(3)]
    xy = max(math.hypot(x, y) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]))
    return (*lo, *hi, xy, max(math.hypot(xy, lo[2]), math.hypot(xy, hi[2])))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--hero', required=True, choices=sorted(HEROES))
    ap.add_argument('--iqm', required=True)
    ap.add_argument('--out', required=True)
    args = ap.parse_args()
    hero = HEROES[args.hero]
    m = IQMFile(args.iqm)

    frames, anims, bounds = [], [], []
    for a in m.anims:
        if a['name'] == hero['clip']:
            continue
        src = range(a['first_frame'], a['first_frame'] + a['num_frames'])
        anims.append(dict(a, first_frame=len(frames)))
        frames.extend(m.decode_frame(i) for i in src)
        if m.bounds:
            bounds.extend(m.bounds[i] for i in src)
    out = claw_frames(m, hero)
    anims.append({'name': hero['clip'], 'name_ofs': None, 'first_frame': len(frames),
                  'num_frames': len(out), 'framerate': FPS, 'flags': 0})
    frames.extend(out)
    if m.bounds:
        bounds.extend(frame_bounds(m, f) for f in out)
    write_iqm_with_appended_anims(m, frames, anims, bounds, args.out)
    print(f"Wrote {args.out}: {hero['clip']}, {len(out)} frames, contact {hero['contact']} s")


if __name__ == '__main__':
    main()
