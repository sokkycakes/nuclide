#!/usr/bin/env python3
"""
Author the Guard Break stun clips on the common Clazy rig (clazy_runner.iqm).

Structure follows how TF2 plays a control stun (tf_playeranimstate.cpp
CheckStunAnimation): a one-shot BEGIN, a MIDDLE that loops for as long as the
stun lasts, and a one-shot END that plays while the player is still locked.
That makes one set of clips work for any stun length (3, 5 or 8 s).

  Stun_Begin  0.80 s  guard blown open: torso and head snap back, arms fly
                      out, knees buckle, then sag into the dazed slump
  Stun_Loop   2.00 s  dazed slump: head hanging, arms limp, torso and head
                      tracing a slow "dizzy" circle; seamless loop
  Stun_End    1.00 s  head shake, straighten up, back to the idle stance

The motion is authored procedurally as model-space rotations layered on the
rig's idle pose (Idle_Wait_A frame 0), with two-bone leg IK keeping both feet
planted. No third-party animation data is used.

  python3 Tools/make_stun_clips.py --src base/models/player/clazy_runner.iqm \
      --out base/models/player/clazy_runner.iqm

Then retarget onto the heroes with Tools/retarget_iqm.py --clips Stun_Begin
Stun_Loop Stun_End (see Tools/build_stun_clips.sh).
"""

import argparse
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from retarget_iqm import (IQMFile, qmul, qconj, qnorm, qrot, vadd, vsub,  # noqa: E402
                          vscale, vlen, vnorm, vcross, vdot, qhemi,
                          write_iqm_with_appended_anims)

FPS = 30.0
BASE_CLIP = 'Idle_Wait_A'
CLIPS = ('Stun_Begin', 'Stun_Loop', 'Stun_End')
BEGIN_LEN = 0.80
LOOP_LEN = 2.00
END_LEN = 1.00

# Model space is +X forward, +Y left, +Z up; Rig() re-aims FWD/LEFT at the
# idle's chest facing.
AX_FWD = (1.0, 0.0, 0.0)
AX_LEFT = (0.0, 1.0, 0.0)
AX_UP = (0.0, 0.0, 1.0)


def qaxis(axis, deg):
    h = math.radians(deg) * 0.5
    s = math.sin(h)
    a = vnorm(axis)
    return (a[0] * s, a[1] * s, a[2] * s, math.cos(h))


def qeuler(pitch=0.0, roll=0.0, yaw=0.0):
    """World delta: pitch>0 bends forward (about +Y), roll>0 leans to the
    character's left (about -X), yaw>0 turns left (about +Z)."""
    return qnorm(qmul(qaxis(AX_UP, yaw), qmul(qaxis(AX_LEFT, pitch), qaxis(AX_FWD, -roll))))


def qbetween(a, b):
    a, b = vnorm(a), vnorm(b)
    c = vcross(a, b)
    d = vdot(a, b)
    if d < -0.999999:
        return qaxis((0, 0, 1), 180.0)
    q = (c[0], c[1], c[2], 1.0 + d)
    return qnorm(q)


def smooth(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3.0 - 2.0 * x)


def lerp(a, b, t):
    return a + (b - a) * t


# ---------------------------------------------------------------------------
# Pose parameters
# ---------------------------------------------------------------------------

KEYS = ('pel_x', 'pel_y', 'pel_z', 'sp_pitch', 'sp_roll', 'sp_yaw',
        'head_pitch', 'head_roll', 'head_yaw', 'arm_l_swing', 'arm_r_swing',
        'arm_l_out', 'arm_r_out', 'arm_hang', 'elbow', 'clav_fwd', 'knee_out')


def zero():
    return {k: 0.0 for k in KEYS}


def loop_params(t):
    """Dazed slump. Every term is periodic in LOOP_LEN, so frame N == frame 0."""
    w = 2.0 * math.pi / LOOP_LEN
    ph = w * t
    p = zero()
    # Torso traces a slow circle (forward/side), the classic dizzy orbit.
    p['sp_pitch'] = 21.0 + 5.0 * math.cos(ph)
    p['sp_roll'] = 7.0 * math.sin(ph)
    p['sp_yaw'] = 4.0 * math.sin(ph + 0.8)
    # Hips follow the orbit a little and bob twice per cycle (knees giving).
    p['pel_x'] = -1.0 + 0.9 * math.cos(ph)
    p['pel_y'] = 1.4 * math.sin(ph)
    p['pel_z'] = -3.4 + 0.5 * math.sin(2.0 * ph)
    # Head hangs and lags behind the torso.
    lag = 0.7
    p['head_pitch'] = 26.0 + 9.0 * math.cos(ph - lag)
    p['head_roll'] = 13.0 * math.sin(ph - lag)
    p['head_yaw'] = 7.0 * math.sin(ph - lag - 0.6)
    # Limp arms: hang straight down (cancel the torso bend), pendulum lag.
    p['arm_hang'] = 0.9
    p['arm_l_swing'] = 6.0 * math.sin(ph - 1.3)
    p['arm_r_swing'] = 6.0 * math.sin(ph - 1.3 + 0.5)
    p['arm_l_out'] = 3.0 - 4.0 * math.sin(ph - 1.1)
    p['arm_r_out'] = 3.0 + 4.0 * math.sin(ph - 1.1)
    p['elbow'] = 14.0
    p['clav_fwd'] = 9.0
    p['knee_out'] = 4.0
    return p


def jolt_params(t):
    """Impact at the guard: snaps back, arms fly open (0 .. 0.25 s)."""
    p = zero()
    a = smooth(t / 0.10) * (1.0 - smooth((t - 0.16) / 0.34))
    p['sp_pitch'] = -24.0 * a
    p['sp_roll'] = -6.0 * a
    p['sp_yaw'] = 10.0 * a
    p['head_pitch'] = -38.0 * a
    p['head_yaw'] = 10.0 * a
    p['pel_x'] = -3.5 * smooth(t / 0.15)
    p['pel_z'] = -2.0 * a
    p['arm_l_swing'] = -40.0 * a
    p['arm_r_swing'] = -34.0 * a
    p['arm_l_out'] = 62.0 * a
    p['arm_r_out'] = 56.0 * a
    p['elbow'] = 30.0 * a
    return p


def begin_params(t):
    j = jolt_params(t)
    l = loop_params(0.0)
    k = smooth((t - 0.10) / (BEGIN_LEN - 0.10))
    # Knees buckle a touch past the slump height, then settle.
    out = {key: lerp(j[key], l[key], k) for key in KEYS}
    out['pel_z'] += -1.2 * math.sin(math.pi * smooth((t - 0.15) / (BEGIN_LEN - 0.15)))
    return out


def end_params(t):
    l = loop_params(0.0)
    k = smooth((t - 0.15) / 0.65)
    out = {key: lerp(l[key], 0.0, k) for key in KEYS}
    # Head shake (3 swings, decaying) while coming up.
    shake = math.sin(2.0 * math.pi * 3.2 * t) * (1.0 - smooth(t / 0.65))
    out['head_yaw'] += 20.0 * shake
    out['sp_yaw'] += 4.0 * shake
    # Small overshoot: chest up and shoulders back before settling.
    over = math.sin(math.pi * smooth((t - 0.45) / 0.55))
    out['sp_pitch'] += -5.0 * over
    out['head_pitch'] += -4.0 * over
    return out


# ---------------------------------------------------------------------------
# Pose solver
# ---------------------------------------------------------------------------

class Rig:
    def __init__(self, iqm, base_local):
        self.iqm = iqm
        self.j = iqm.jmap
        self.base = base_local
        self.bwp, self.bwq, _ = iqm.fk(base_local)
        self.parents = [jt['parent'] for jt in iqm.joints]
        # The idle stands turned off +X; author relative to the chest's facing.
        global AX_FWD, AX_LEFT
        l = vsub(self.bwp[self.j['upperarm_l']], self.bwp[self.j['upperarm_r']])
        AX_LEFT = vnorm((l[0], l[1], 0.0))
        AX_FWD = vcross(AX_LEFT, AX_UP)
        self.facing = math.degrees(math.atan2(AX_FWD[1], AX_FWD[0]))

    def name(self, i):
        return self.iqm.joints[i]['name']

    def solve(self, p):
        J = self.j
        n = len(self.base)
        deltas = [None] * n

        def add(bone, q):
            i = J[bone]
            deltas[i] = q if deltas[i] is None else qnorm(qmul(q, deltas[i]))

        sp = (('spine_01', 0.30), ('spine_02', 0.35), ('spine_03', 0.35))
        for b, f in sp:
            add(b, qeuler(p['sp_pitch'] * f, p['sp_roll'] * f, p['sp_yaw'] * f))
        add('neck_01', qeuler(p['head_pitch'] * 0.45, p['head_roll'] * 0.4, p['head_yaw'] * 0.4))
        add('head', qeuler(p['head_pitch'] * 0.55, p['head_roll'] * 0.6, p['head_yaw'] * 0.6))

        # Shoulders roll forward; arms cancel the torso bend so they hang.
        hang_pitch = -(p['sp_pitch']) * p['arm_hang']
        hang_roll = -(p['sp_roll']) * p['arm_hang']
        add('clavicle_l', qeuler(yaw=-p['clav_fwd']))
        add('clavicle_r', qeuler(yaw=p['clav_fwd']))
        add('upperarm_l', qeuler(pitch=hang_pitch - p['arm_l_swing'], roll=hang_roll - p['arm_l_out']))
        add('upperarm_r', qeuler(pitch=hang_pitch - p['arm_r_swing'], roll=hang_roll + p['arm_r_out']))

        # FK with world deltas.
        wp = [None] * n
        wq = [None] * n
        for i in range(n):
            t, q, _s = self.base[i]
            par = self.parents[i]
            if par < 0:
                pos = vadd(t, (p['pel_x'], p['pel_y'], p['pel_z']))
                rot = q
            else:
                pos = vadd(wp[par], qrot(wq[par], t))
                rot = qnorm(qmul(wq[par], q))
            if deltas[i] is not None:
                rot = qnorm(qmul(deltas[i], rot))
            wp[i] = pos
            wq[i] = rot

        # Elbows: swing each forearm forward, toward the body's front.
        for side in ('l', 'r'):
            ua, la, hd = J['upperarm_' + side], J['lowerarm_' + side], J['hand_' + side]
            upper = vnorm(vsub(wp[la], wp[ua]))
            axis = vcross(upper, AX_FWD)
            if vlen(axis) > 1e-3 and p['elbow']:
                self._rotate_subtree(wp, wq, la, wp[la], qaxis(axis, p['elbow']))

        # Leg IK: keep the feet where the base pose plants them.
        for side, kneeout in (('l', p['knee_out']), ('r', -p['knee_out'])):
            self._leg_ik(wp, wq, side, kneeout)

        # Back to local space.
        out = []
        for i in range(n):
            par = self.parents[i]
            if par < 0:
                out.append((wp[i], wq[i], (1.0, 1.0, 1.0)))
            else:
                lq = qnorm(qmul(qconj(wq[par]), wq[i]))
                lq = qhemi(lq, self.base[i][1])
                out.append((self.base[i][0], lq, (1.0, 1.0, 1.0)))
        return out

    def _rotate_subtree(self, wp, wq, root, pivot, q):
        """Rotate bone `root` and all its descendants about `pivot` by q."""
        stack = [root]
        idx = set()
        while stack:
            b = stack.pop()
            idx.add(b)
            stack.extend(c for c, par in enumerate(self.parents) if par == b)
        for b in idx:
            wp[b] = vadd(pivot, qrot(q, vsub(wp[b], pivot)))
            wq[b] = qnorm(qmul(q, wq[b]))

    def _leg_ik(self, wp, wq, side, kneeout):
        J = self.j
        th, ca, ft = J['thigh_' + side], J['calf_' + side], J['foot_' + side]
        hip = wp[th]
        target = self.bwp[ft]
        l1 = vlen(vsub(self.bwp[ca], self.bwp[th]))
        l2 = vlen(vsub(self.bwp[ft], self.bwp[ca]))
        d = vsub(target, hip)
        dist = min(vlen(d), (l1 + l2) * 0.9999)
        dn = vnorm(d)
        # Knee pole: base knee bend direction, nudged outward.
        base_knee = vsub(self.bwp[ca], self.bwp[th])
        pole = vsub(base_knee, vscale(vnorm(vsub(self.bwp[ft], self.bwp[th])),
                                      vdot(base_knee, vnorm(vsub(self.bwp[ft], self.bwp[th])))))
        pole = vadd(vnorm(pole) if vlen(pole) > 1e-4 else AX_FWD, (0, 0.15 * (1 if kneeout > 0 else -1), 0))
        pole = vnorm(vsub(pole, vscale(dn, vdot(pole, dn))))
        cos_a = (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)
        cos_a = max(-1.0, min(1.0, cos_a))
        a = math.acos(cos_a)
        knee = vadd(hip, vadd(vscale(dn, l1 * math.cos(a)), vscale(pole, l1 * math.sin(a))))
        # Thigh: rotate subtree so the knee goes where we want.
        cur = vsub(wp[ca], hip)
        self._rotate_subtree(wp, wq, th, hip, qbetween(cur, vsub(knee, hip)))
        # Calf: rotate so the ankle hits the target.
        cur = vsub(wp[ft], wp[ca])
        self._rotate_subtree(wp, wq, ca, wp[ca], qbetween(cur, vsub(target, wp[ca])))
        # Foot: keep the planted orientation from the base pose.
        fix = qnorm(qmul(self.bwq[ft], qconj(wq[ft])))
        self._rotate_subtree(wp, wq, ft, wp[ft], fix)


def bounds_of(iqm, frame):
    wp, _, _ = iqm.fk(frame)
    xs = [p[0] for p in wp]; ys = [p[1] for p in wp]; zs = [p[2] for p in wp]
    mn = (min(xs) - 8, min(ys) - 8, min(min(zs), 0.0))
    mx = (max(xs) + 8, max(ys) + 8, max(zs) + 8)
    xy = max(abs(v) for v in mn[:2] + mx[:2])
    r = max(vlen(mn), vlen(mx))
    return (*mn, *mx, xy, r)


def build_frames(iqm):
    base_clip = iqm.amap[BASE_CLIP]
    base = iqm.decode_frame(base_clip['first_frame'])
    rig = Rig(iqm, base)
    clips = {}
    spec = (('Stun_Begin', BEGIN_LEN, begin_params, False, True),
            ('Stun_Loop', LOOP_LEN, loop_params, True, False),
            ('Stun_End', END_LEN, end_params, False, True))
    for name, length, fn, loop, inclusive in spec:
        n = int(round(length * FPS))
        count = n + 1 if inclusive else n
        clips[name] = ([rig.solve(fn(i / FPS)) for i in range(count)], loop)
    return clips


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[1])
    ap.add_argument('--src', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--force', action='store_true',
                    help='re-author the clips even if the IQM already has them')
    args = ap.parse_args()
    iqm = IQMFile(args.src)
    if not args.force and all(c in iqm.amap for c in CLIPS):
        print(f'{args.src} already has {", ".join(CLIPS)} (use --force to re-author)')
        return
    clips = build_frames(iqm)
    all_frames = [iqm.decode_frame(i) for i in range(iqm.num_frames)]
    all_bounds = list(iqm.bounds)
    all_anims = [a for a in iqm.anims if a['name'] not in CLIPS]
    if len(all_anims) != len(iqm.anims):
        print('replacing existing stun clips (their old frames stay unused)')
    for name in CLIPS:
        frames, loop = clips[name]
        all_anims.append({'name': name, 'name_ofs': None, 'first_frame': len(all_frames),
                          'num_frames': len(frames), 'framerate': FPS,
                          'flags': 1 if loop else 0})
        all_frames.extend(frames)
        if all_bounds:  # clazy_runner.iqm carries no per-frame bounds
            all_bounds.extend(bounds_of(iqm, f) for f in frames)
        print(f'  {name:12s} {len(frames):3d} frames {"loop" if loop else "oneshot"}')
    size, fc = write_iqm_with_appended_anims(iqm, all_frames, all_anims, all_bounds, args.out)
    print(f'Wrote {args.out}: {len(all_anims)} anims, {len(all_frames)} frames, {size:,} bytes')


if __name__ == '__main__':
    main()
