#!/usr/bin/env python3
"""Author ArchStiletto's charge stance moves (src/shared/physics/arch_charge.qc).

sokky 2026-12-31: a charge stance on primary, a long thrust, a circular
swing, a shoulder charge, a flurry, a stumble when his armor breaks and a one
handed command grab. All of it is posed here from our own key tables on his
skeleton with the Wild Swing's axe solver and the claw's arm solver. No
Capcom, Valve or Nintendo animation data is read or stored.

  make_charge_moves.py --iqm in.iqm --out out.iqm

Hit windows in base/decls/def/weapons/archstiletto.def follow these clips.
Rerunning replaces existing clips of the same names.
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_wild_swing import (BASE, FPS, SPINE, NECK, IDLE_KEY, IQMFile, axis_quat, slerp, smooth,
                             hermite, set_world_rot, frame_bounds, swing_frames, qmul, qconj,
                             qnorm, qhemi, qrot, vadd, vsub, vscale, write_iqm_with_appended_anims)
from make_claw_clips import place_arm, HEROES

IDLE = IDLE_KEY
# Same columns as make_wild_swing.KEYS: time, hand midpoint from the COG,
# shaft direction grip -> head, chest yaw (+ left), forward lean, hip drop.
# Wound up: axe drawn back low on his right, left shoulder leading. Held high
# over the shoulder it filled the third-person view and hid the crosshair.
LIFT = ((8.0, -7.0, 0.0), (-0.55, -0.81, -0.12), -28, 8, 4)
WOUND = ((5.0, -11.0, 1.0), (-0.86, -0.50, -0.02), -50, 14, 8)


def breathe(k, amount):
    mid, shaft, yaw, lean, drop = k
    return ((mid[0], mid[1], mid[2] + amount), shaft, yaw - amount * 2, lean + amount, drop + amount)


def fade(t0, t1):
    return lambda t: smooth((t - t0) / (t1 - t0))


SWINGS = {
    # Held primary: gather, then hold. The first 0.15 s is still a tap.
    'Arch_ChargeWind': dict(seconds=0.90, home=lambda t: 0.0, settle=lambda t: smooth(t / 0.12), keys=[
        (0.00,) + IDLE, (0.28,) + LIFT, (0.62,) + WOUND, (0.90,) + WOUND]),
    'Arch_ChargeHold': dict(seconds=2.00, home=lambda t: 0.0, settle=lambda t: 1.0, keys=[
        (0.0,) + WOUND, (0.5,) + breathe(WOUND, 0.8), (1.0,) + WOUND,
        (1.5,) + breathe(WOUND, -0.6), (2.0,) + WOUND]),
    # Guard or Jump lets the charge go: a slow, heavy lowering of the axe,
    # or a quick drop to idle if he was hit a moment ago.
    'Arch_ChargeCancel': dict(seconds=1.05, home=fade(0.82, 1.02), settle=lambda t: 1 - fade(0.76, 1.00)(t), keys=[
        (0.00,) + WOUND,
        (0.16, (7.0, -11.0, 2.0), (-0.72, -0.68, 0.10), -42, 8, 7),
        (0.36, (12.0, -9.0, -3.0), (-0.10, -0.97, -0.10), -18, 24, 9),
        (0.52, (13.0, -8.0, -5.0), (0.10, -0.97, -0.22), -12, 28, 10),
        (0.72, (11.0, -5.0, -3.0), (-0.15, -0.95, -0.27), -6, 15, 6),
        (1.00,) + IDLE]),
    'Arch_ChargeCancelQuick': dict(seconds=0.30, home=fade(0.12, 0.27), settle=lambda t: 1 - fade(0.08, 0.26)(t), keys=[
        (0.00,) + WOUND, (0.10, (8.0, -7.0, 0.0), (-0.60, -0.78, -0.15), -22, 6, 4), (0.26,) + IDLE]),
    # Long linear thrust: head round to the front at the hip, then straight out.
    'Arch_Thrust': dict(seconds=0.95, home=fade(0.72, 0.93), settle=lambda t: 1 - fade(0.68, 0.90)(t), keys=[
        (0.00,) + LIFT,
        (0.07, (7.0, -11.0, 1.0), (0.35, -0.92, 0.15), -34, 10, 6),
        (0.13, (7.0, -11.0, 0.0), (0.93, -0.32, 0.12), -36, 12, 8),
        (0.18, (12.0, -9.0, 1.0), (0.995, -0.05, 0.06), -26, 17, 9),
        (0.25, (27.0, -4.0, 4.0), (0.998, 0.02, 0.05), 12, 26, 10),
        (0.36, (28.0, -3.5, 4.0), (0.998, 0.03, 0.04), 16, 27, 10),
        (0.50, (20.0, -5.0, 2.0), (0.90, -0.35, -0.05), 4, 16, 7),
        (0.68, (12.0, -4.0, 0.0), (0.30, -0.90, -0.20), 0, 6, 3),
        (0.90,) + IDLE]),
    # Seismic Vault cleave (sokky 2027-01-01): out of the air ball the axe
    # comes over his head and down in front, head pointing forward and down,
    # and stays there for the rest of the drop (the graph holds the end).
    'Arch_CleaveDrop': dict(seconds=0.55, home=lambda t: 0.0, settle=lambda t: 1.0, keys=[
        (0.00, (6.0, -1.0, 18.0), (0.25, 0.0, 0.97), 0, -6, 0),
        (0.08, (18.0, -1.0, 10.0), (0.95, 0.0, 0.30), 0, 14, 4),
        (0.14, (20.0, -1.0, 0.0), (0.60, 0.0, -0.80), 0, 26, 8),
        (0.55, (20.0, -1.0, -1.0), (0.58, 0.0, -0.81), 0, 27, 8)]),
    # One full turn on the spot with the head at full reach. spin: body yaw.
    'Arch_Spin': dict(seconds=1.10, home=fade(0.88, 1.08), settle=lambda t: 1 - fade(0.82, 1.05)(t),
        spin=[(0.0, 0), (0.10, -14), (0.16, 4), (0.50, 330), (0.62, 358), (0.70, 360)], keys=[
        (0.00,) + WOUND,
        (0.10, (10.0, -11.0, 1.0), (-0.30, -0.95, 0.05), -46, 14, 9),
        (0.17, (17.0, -10.0, 0.0), (0.35, -0.93, 0.05), -36, 16, 10),
        (0.27, (21.0, -6.0, 0.0), (0.75, -0.66, 0.00), -18, 18, 10),
        (0.48, (21.0, -4.0, 0.0), (0.84, -0.54, 0.00), -4, 18, 10),
        (0.60, (19.0, -3.0, -2.0), (0.80, -0.58, -0.12), 10, 16, 9),
        (0.80, (12.0, -3.0, -2.0), (0.25, -0.93, -0.25), 6, 7, 4),
        (1.05,) + IDLE]),
    # Four alternating slashes, high to low, out of the charge.
    'Arch_Flurry': dict(seconds=1.25, home=fade(1.05, 1.23), settle=lambda t: 1 - fade(1.00, 1.20)(t), keys=[
        (0.00,) + LIFT,
        (0.08, (14.0, -10.0, 6.0), (0.25, -0.80, 0.55), -34, 12, 5),
        (0.17, (23.0, -4.0, 1.0), (0.97, 0.05, 0.10), 0, 20, 7),
        (0.25, (18.0, 7.0, 0.0), (0.35, 0.92, -0.10), 34, 18, 7),
        (0.31, (17.0, 7.0, 4.0), (0.30, 0.85, 0.43), 34, 14, 6),
        (0.39, (23.0, -4.0, 1.0), (0.97, 0.05, 0.10), 0, 20, 7),
        (0.47, (17.0, -11.0, 0.0), (0.35, -0.92, -0.10), -34, 18, 7),
        (0.53, (16.0, -11.0, 5.0), (0.30, -0.85, 0.43), -34, 14, 6),
        (0.61, (23.0, -4.0, 1.0), (0.97, 0.05, 0.05), 0, 21, 7),
        (0.69, (18.0, 7.0, 0.0), (0.35, 0.92, -0.10), 34, 18, 7),
        (0.76, (16.0, 5.0, 10.0), (0.20, 0.60, 0.77), 26, 8, 6),
        (0.85, (24.0, -5.0, 3.0), (0.90, 0.10, 0.42), 0, 22, 9),
        (0.93, (22.0, -10.0, -5.0), (0.72, -0.66, -0.15), -26, 25, 10),
        (1.02, (15.0, -9.0, -5.0), (0.10, -0.97, -0.20), -20, 14, 6),
        (1.20,) + IDLE]),
    # Left shoulder first, axe trailing low on the right.
    'Arch_ShoulderCharge': dict(seconds=0.62, home=fade(0.42, 0.60), settle=lambda t: smooth(t / 0.06) * (1 - fade(0.40, 0.58)(t)), keys=[
        (0.00,) + IDLE,
        (0.08, (8.0, -9.0, 0.0), (-0.55, -0.80, -0.20), -44, 24, 5),
        (0.14, (8.0, -9.0, 0.0), (-0.70, -0.66, -0.20), -52, 32, 6),
        (0.38, (8.0, -9.0, 0.0), (-0.70, -0.66, -0.20), -50, 30, 6),
        (0.58,) + IDLE]),
    # Knocked out of the stance, thrown forward or back.
    'Arch_StumbleFwd': dict(seconds=0.95, home=fade(0.70, 0.93), settle=lambda t: 1 - fade(0.66, 0.90)(t), keys=[
        (0.00,) + LIFT,
        (0.10, (15.0, -6.0, 2.0), (0.10, -0.95, -0.20), 14, 38, 6),
        (0.26, (17.0, -4.0, -2.0), (0.35, -0.90, -0.15), 20, 44, 9),
        (0.45, (15.0, -4.0, -2.0), (0.10, -0.95, -0.22), 8, 32, 8),
        (0.68, (11.0, -3.0, -1.0), (-0.20, -0.94, -0.28), 0, 12, 4),
        (0.90,) + IDLE]),
    'Arch_StumbleBack': dict(seconds=0.95, home=fade(0.70, 0.93), settle=lambda t: 1 - fade(0.66, 0.90)(t), keys=[
        (0.00,) + LIFT,
        (0.10, (14.0, -5.0, 5.0), (-0.10, -0.92, 0.30), -22, -22, 4),
        (0.26, (14.0, -4.0, 5.0), (0.05, -0.95, 0.20), -26, -26, 6),
        (0.45, (12.0, -4.0, 1.0), (-0.15, -0.96, -0.10), -14, -10, 7),
        (0.68, (10.0, -3.0, 0.0), (-0.28, -0.92, -0.26), -4, 4, 4),
        (0.90,) + IDLE]),
}

# One-handed: left arm in the claw's columns (wrist from the shoulder in arm
# lengths, elbow pole, fingers, thumb), chest yaw and lean, then arm weight.
REST = ((0.45, 0.10, -0.55), (-0.3, 0.8, -0.6), (0.9, -0.3, -0.2), (0.2, 0.1, 1.0), 0, 0, 0)
REACH = ((0.97, -0.08, 0.10), (0.2, 0.7, -0.7), (0.95, 0.0, 0.3), (0.1, -0.7, 0.7), -34, 22, 1)
CHOKE = ((0.84, -0.12, 0.42), (0.3, 0.7, -0.6), (0.80, -0.1, 0.55), (0.1, -0.8, 0.5), -22, 2, 1)
GRABS = {
    'Arch_GrabReach': dict(seconds=0.95, keys=[
        (0.00,) + REST,
        (0.08, (0.50, 0.25, -0.10), (-0.4, 0.8, -0.3), (0.8, 0.1, 0.5), (0.1, -0.5, 0.8), 14, 10, 1),
        (0.17,) + REACH, (0.42,) + REACH,
        (0.62, (0.70, 0.10, -0.25), (0.0, 0.8, -0.6), (0.9, 0.0, -0.1), (0.1, -0.2, 0.9), -10, 14, 0.8),
        (0.92,) + REST]),
    'Arch_GrabHold': dict(seconds=1.60, keys=[
        (0.0,) + CHOKE,
        (0.8, (0.83, -0.12, 0.45), (0.3, 0.7, -0.6), (0.80, -0.1, 0.55), (0.1, -0.8, 0.5), -24, 0, 1),
        (1.6,) + CHOKE]),
    'Arch_GrabFinish': dict(seconds=0.70, keys=[
        (0.00,) + CHOKE,
        (0.08, (0.62, -0.05, 0.62), (0.3, 0.8, -0.3), (0.6, 0.0, 0.8), (0.0, -0.8, 0.5), -6, -8, 1),
        (0.20, (0.90, 0.02, -0.38), (0.1, 0.8, -0.4), (0.8, 0.1, -0.6), (0.3, -0.5, 0.8), -30, 32, 1),
        (0.34, (0.86, 0.04, -0.42), (0.1, 0.8, -0.4), (0.8, 0.1, -0.6), (0.3, -0.5, 0.8), -26, 28, 1),
        (0.66,) + REST]),
}


def spin_pose(m, pose, deg):
    """Turn the whole body about his own vertical axis."""
    q = axis_quat((0.0, 0.0, 1.0), deg)
    j = m.jmap['COG']
    wp, wq, _ = m.fk(pose)
    p = m.joints[j]['parent']
    inv = qconj(wq[p])
    t, r, s = pose[j]
    pose[j] = (qrot(inv, vsub(qrot(q, wp[j]), wp[p])), qnorm(qmul(inv, qmul(q, wq[j]))), s)


def grab_frames(m, clip):
    hero = HEROES['arch']
    base = m.decode_frame(m.amap[BASE[0]]['first_frame'] + BASE[1])
    right, left, sockets = hero['axe']
    r, l = m.jmap[right], m.jmap[left]
    wp, wq, _ = m.fk(base)
    inv = qconj(wq[r])
    grip = [(m.jmap[s], qrot(inv, vsub(wp[m.jmap[s]], wp[r])), qmul(inv, wq[m.jmap[s]])) for s in sockets]
    keys, frames = clip['keys'], []
    ts = [k[0] for k in keys]
    for i in range(int(round(clip['seconds'] * FPS))):
        t = i / FPS
        vec = lambda c: tuple(hermite(ts, [k[c][a] for k in keys], t) for a in range(3))
        num = lambda c: hermite(ts, [float(k[c]) for k in keys], t)
        yaw, lean = num(5), num(6)
        pose = list(base)
        for b in SPINE:
            _, wq, _ = m.fk(pose)
            turn = qmul(axis_quat((0, 0, 1), yaw / len(SPINE)), axis_quat((0, 1, 0), lean / len(SPINE)))
            set_world_rot(m, pose, wq, m.jmap[b], qmul(turn, wq[m.jmap[b]]))
        _, wq, _ = m.fk(pose)
        back = qmul(axis_quat((0, 1, 0), -lean * 0.7), axis_quat((0, 0, 1), -yaw * 0.85))
        set_world_rot(m, pose, wq, m.jmap[NECK], qmul(back, wq[m.jmap[NECK]]))
        place_arm(m, pose, hero['arm'], hero['hinge'], vec(1), vec(2), vec(3), vec(4), hero['thumb'], num(7))
        # The axe stays in his right hand (its joints hang off the left).
        wp, wq, _ = m.fk(pose)
        inv = qconj(wq[l])
        for s, off, rot in grip:
            pose[s] = (qrot(inv, vsub(vadd(wp[r], qrot(wq[r], off)), wp[l])),
                       qhemi(qnorm(qmul(inv, qmul(wq[r], rot))), pose[s][1]), pose[s][2])
        if frames:
            pose = [(p[0], qhemi(p[1], q[1]), p[2]) for p, q in zip(pose, frames[-1])]
        frames.append(pose)
    return frames


def build(m):
    out = {}
    for name, clip in SWINGS.items():
        # Wide grip at idle, closer together while he works the axe; the
        # charge clips keep the working grip so releases start from it.
        settle, home = clip['settle'], clip['home']
        opt = dict(seconds=clip['seconds'], settle=settle, home=home,
                   spread=lambda t, s=settle: 1.0 - 0.5 * s(t))
        frames, worst, _ = swing_frames(m, clip['keys'], False, None, opt)
        if 'spin' in clip:
            ts = [k[0] for k in clip['spin']]
            for i, pose in enumerate(frames):
                spin_pose(m, pose, hermite(ts, [float(k[1]) for k in clip['spin']], i / FPS))
        for a, b in zip(frames, frames[1:]):
            b[:] = [(p[0], qhemi(p[1], q[1]), p[2]) for p, q in zip(b, a)]
        out[name] = frames
        print(f'{name}: {len(frames)} frames, worst hand miss {worst:.1f} units')
    # The loop must close: ease its last frames back onto the first.
    hold = out['Arch_ChargeHold']
    n = 18
    for i in range(n):
        w = smooth((i + 1) / n)
        k = len(hold) - n + i
        hold[k] = [(vadd(vscale(p[0], 1 - w), vscale(q[0], w)), slerp(p[1], q[1], w), p[2])
                   for p, q in zip(hold[k], hold[0])]
    # The wind ends exactly where the hold starts.
    wind = out['Arch_ChargeWind']
    for i, pose in enumerate(wind):
        w = smooth((i / FPS - 0.62) / 0.24)
        if w > 0:
            wind[i] = [(vadd(vscale(p[0], 1 - w), vscale(q[0], w)), slerp(p[1], q[1], w), p[2])
                       for p, q in zip(pose, hold[0])]
    for name, clip in GRABS.items():
        out[name] = grab_frames(m, clip)
        print(f'{name}: {len(out[name])} frames')
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--iqm', required=True)
    ap.add_argument('--out', required=True)
    args = ap.parse_args()
    m = IQMFile(args.iqm)
    made = build(m)

    frames, anims, bounds = [], [], []
    for a in m.anims:
        if a['name'] in made:
            continue
        src = range(a['first_frame'], a['first_frame'] + a['num_frames'])
        anims.append(dict(a, first_frame=len(frames)))
        frames.extend(m.decode_frame(i) for i in src)
        if m.bounds:
            bounds.extend(m.bounds[i] for i in src)
    for name, clip in made.items():
        anims.append({'name': name, 'name_ofs': None, 'first_frame': len(frames),
                      'num_frames': len(clip), 'framerate': FPS, 'flags': 0})
        frames.extend(clip)
        if m.bounds:
            bounds.extend(frame_bounds(m, f) for f in clip)
    write_iqm_with_appended_anims(m, frames, anims, bounds, args.out)
    print(f'Wrote {args.out}')


if __name__ == '__main__':
    main()
