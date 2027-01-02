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
  wind-up   the axe comes up in front of him and over his left shoulder
  swing     the head comes back down the same side, across the front at
            knee to waist height while he squats and twists right, and
            finishes low in front of his right hip
  recovery  he stands back up into the native idle grip
The axe swings to and fro in front of him and never circles his body; a full
circle wound both wrists a whole turn per swing (sokky 2026-12-31: arms
twisting and clipping through the body).

The axe stays rigid in the left hand (AL-03 carries it) and the right hand
slides up the handle for the swing. Each hand closes round the handle with
its roll following its forearm, each elbow swings round its shoulder-hand line
a few degrees a frame to where the forearm needs least twist while keeping out
of his chest and below his shoulder, and half the leftover wrist twist goes
into the forearm. Hips drop with the legs solved by IK so the feet stay
planted. Hit sockets (axe_head_*) ride along.

  make_wild_swing.py --iqm in.iqm --out out.iqm

Rerunning replaces existing clips of the same names.
"""
import argparse
import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from retarget_iqm import (IQMFile, qmul, qconj, qnorm, qhemi, qrot, vadd, vsub,
                          vscale, vdot, vcross, vlen, vnorm, mat3_to_quat,
                          write_iqm_with_appended_anims)
from make_claw_clips import (axis_quat, slerp, smooth, hermite,
                             set_world_rot, frame_bounds)

CLIP = 'Arch_WildSwing'
CHAIN_R = 'Arch_WildSwing_Chain_R'
CHAIN_L = 'Arch_WildSwing_Chain_L'
FPS = 60.0
BASE = ('weapon_02_001', 0)
SECONDS = 88 / FPS   # 1.467 s: shorter wind-up, longer end lag (see RETIME)

# Model frame: x forward, y left, z up (units). Columns:
# time s, hand midpoint relative to COG, shaft direction (grip -> head),
# chest yaw deg (+ left), forward lean deg, hip drop units.
# Time 0 is replaced by the idle pose; the hands blend in over the first keys.
KEYS = [
    (0.00, (8.9, -2.0, -0.3), (-0.32, -0.90, -0.30), 0, 0, 0),
    # Wind-up comes up in front and over the left shoulder, and the strike
    # comes back down the same side it went up: the axe swings to and fro
    # in front of him and never circles his body (a full circle twisted
    # both wrists a whole turn per swing: sokky 2026-12-31).
    (0.14, (13.0, 0.0, 6.0), (0.55, -0.20, 0.35), 20, -2, 1),
    (0.30, (12.0, 6.0, 12.0), (-0.15, 0.35, 0.92), 32, -4, 2),
    (0.37, (14.0, 5.0, 12.0), (-0.05, 0.45, 0.89), 30, 0, 4),
    (0.40, (17.0, 2.0, 9.0), (0.10, 0.60, 0.79), 24, 6, 6),
    (0.435, (22.0, -3.0, 4.0), (0.25, 0.70, 0.67), 12, 12, 8),
    (0.47, (26.0, -7.0, 0.0), (0.55, 0.65, 0.52), -4, 18, 9),
    (0.50, (26.0, -10.0, -3.0), (0.78, 0.52, 0.35), -18, 22, 10),
    (0.535, (25.0, -11.0, -5.0), (0.92, 0.33, 0.10), -32, 25, 10),
    (0.567, (23.0, -12.0, -6.0), (0.98, -0.04, -0.14), -40, 25, 10),
    # Follow-through in front of the right hip, the head level with his
    # knees (pointed down, it went through the floor). The hands stay well
    # out in front: the left hand holds the pommel end, 19 units behind the
    # middle of the grip, and closer in it went into his hips; the old keys
    # also took the axe round behind him at chest height, which folded the
    # left arm through his chest (sokky 2026-12-31).
    (0.60, (21.0, -13.0, -7.0), (0.72, -0.66, -0.20), -44, 23, 9),
    (0.633, (16.0, -14.0, -8.0), (0.30, -0.92, -0.25), -46, 20, 8),
    (0.667, (15.0, -14.0, -8.0), (0.02, -0.97, -0.22), -44, 16, 7),
    (0.70, (14.0, -13.0, -7.0), (-0.14, -0.96, -0.22), -40, 12, 6),
    (0.85, (12.0, -10.0, -4.0), (-0.25, -0.93, -0.25), -26, 6, 3),
    (1.05, (9.0, -5.0, -2.0), (-0.30, -0.91, -0.28), -8, 2, 1),
    (1.283, (8.9, -2.0, -0.3), (-0.32, -0.90, -0.30), 0, 0, 0),
]
CONTACT = 0.567   # axe pointing straight ahead
CHAIN = 0.85      # follow-through: the next swing may start from here (fireRate)

# The key times above are the original 1.30 s timing. sokky 2026-12-31: "not
# have a big wind up and swing sooner with a longer end lag instead". RETIME
# maps them piecewise: the wind-up to the ready pose takes 0.18 s instead of
# 0.30, the strike keeps its speed (contact 0.567 -> 0.447 s), and the
# follow-through and the return to idle are stretched (chain from 0.95 s,
# idle at 1.45 s). Hit window in the weapon def: 0.363 .. 0.547 s.
RETIME = ((0.0, 0.0), (0.30, 0.18), (0.70, 0.58), (0.85, 0.95), (1.283, 1.45))


def retime(t):
    for (a0, b0), (a1, b1) in zip(RETIME, RETIME[1:]):
        if t <= a1:
            return b0 + (t - a0) * (b1 - b0) / (a1 - a0)
    a0, b0 = RETIME[-1]
    return b0 + (t - a0)


def retime_keys(keys):
    return [(retime(k[0]),) + tuple(k[1:]) for k in keys]


IDLE_KEY = KEYS[0][1:]


def mirror(k):
    t, mid, shaft, yaw, lean, drop = k
    return (t, (mid[0], -mid[1], mid[2]), (shaft[0], -shaft[1], shaft[2]), -yaw, lean, drop)


def chain_keys(start, swing):
    """A chained swing starts from the follow-through pose `start`, reaches
    the ready pose by 0.30 s (before RETIME) and then runs the swing keys on the same clock
    as the opening swing, so all three clips share one hit window."""
    return [(0.0,) + start[1:]] + swing


_K = next(k for k in KEYS if k[0] == CHAIN)
_SWING = [k for k in KEYS if 0.30 <= k[0] <= CHAIN]
# Mashing alternates: opening swing over the left (KEYS), then the mirror
# over the right, then over the left again from the right's follow-through.
KEYS_CHAIN_R = chain_keys(_K, [mirror(k) for k in _SWING] + [
    # Back to idle with the head trailing low behind him, hands at his
    # belly (across the front put a hand behind him or at his shoulder).
    (1.00, (14.0, 4.0, -4.0), (-0.88, 0.42, -0.20), 6, 4, 2),
    (1.12, (12.0, 0.0, -3.0), (-0.78, -0.58, -0.24), 2, 2, 1),
    (1.283,) + IDLE_KEY,
])
KEYS_CHAIN_L = chain_keys(mirror(_K), [k for k in KEYS if k[0] >= 0.30])
KEYS, KEYS_CHAIN_R, KEYS_CHAIN_L = (retime_keys(k) for k in (KEYS, KEYS_CHAIN_R, KEYS_CHAIN_L))
CONTACT, CHAIN = retime(CONTACT), retime(CHAIN)
CLIPS = ((CLIP, KEYS, True), (CHAIN_R, KEYS_CHAIN_R, False), (CHAIN_L, KEYS_CHAIN_L, False))
UP = (0.0, 0.0, 1.0)

SPINE = ['BD-00', 'BD-01']
NECK = 'NK-00'
COG = 'COG'
ARMS = (('AL-01', 'AL-02', 'AL-03', (0.2, 1.0, -0.6)),
        ('AR-01', 'AR-02', 'AR-03', (0.2, -1.0, -0.6)))
LEGS = (('LL-00', 'LL-01', 'LL-02'), ('LR-00', 'LR-01', 'LR-02'))
KNEE_POLE = (1.0, 0.0, 0.0)
GRIP_SWING = 0.32  # grip width during the swing, fraction of the idle grip
SWIVEL_STEP = 18.0  # deg per frame an elbow may swing round its arm line
ELBOW_CLEAR = 9.0  # units an elbow keeps from the spine line
GRIP_STEP = 24.0  # deg per frame a grip may roll round the handle
ELBOW_STEP = 6.0  # deg per frame the elbow plane may turn toward its pole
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


def frame_from(a_loc, h_loc, a_w, h_w):
    """Rotation taking local axis a_loc to a_w and local h_loc to h_w."""
    def basis(a, h):
        a = vnorm(a)
        h = vnorm(vsub(h, vscale(a, vdot(h, a))))
        return a, h, vcross(a, h)
    la, lh, lc = basis(a_loc, h_loc)
    wa, wh, wc = basis(a_w, h_w)
    W = [[wa[i], wh[i], wc[i]] for i in range(3)]
    L = [[la[i], lh[i], lc[i]] for i in range(3)]
    M = [[sum(W[r][k] * L[c][k] for k in range(3)) for c in range(3)] for r in range(3)]
    return qnorm(mat3_to_quat(M))


def twist_about(q, axis):
    """Signed twist (rad) of local rotation q about unit axis."""
    p = vdot((q[0], q[1], q[2]), axis)
    return 2.0 * math.atan2(p, q[3])


class Arm:
    """Two-bone arm with the rig's own elbow hinge, read from the idle pose.

    The old solver turned each bone by the shortest arc, which kept whatever
    roll the idle pose had; once the hands crossed the body that roll spun
    the forearm and wrist up to 180 degrees (sokky 2026-12-31: arms twisting
    and clipping). Here each bone is placed from its direction and the elbow
    plane, so its roll always follows the bend, and the wrist's leftover roll
    is split with the forearm."""

    def __init__(self, m, base, names, pole):
        self.j = [m.jmap[n] for n in names]
        self.pole = pole
        wp, wq, _ = m.fk(base)
        up, fo, ha = self.j
        n0 = vnorm(vcross(vsub(wp[fo], wp[up]), vsub(wp[ha], wp[fo])))
        self.a_up = qrot(qconj(wq[up]), vnorm(vsub(wp[fo], wp[up])))
        self.h_up = qrot(qconj(wq[up]), n0)
        self.a_fo = qrot(qconj(wq[fo]), vnorm(vsub(wp[ha], wp[fo])))
        self.h_fo = qrot(qconj(wq[fo]), n0)
        self.len = (vlen(vsub(wp[fo], wp[up])), vlen(vsub(wp[ha], wp[fo])))
        # Rest pole: where the idle elbow points off the shoulder-hand line.
        d0 = vnorm(vsub(wp[ha], wp[up]))
        e0 = vsub(wp[fo], wp[up])
        self.pole0 = vnorm(vsub(e0, vscale(d0, vdot(e0, d0))))
        # Idle wrist roll relative to the forearm: the fit keeps near it.
        self.rest_q = base[ha][1]

    def solve(self, m, pose, target, pole, prev_side, hand_q, prev_roll=0.0, force_side=None):
        self.prev_roll = prev_roll
        up, fo, ha = self.j
        wp, _, _ = m.fk(pose)
        root = wp[up]
        a, b = self.len
        d = vsub(target, root)
        dist = min(max(vlen(d), abs(a - b) + 0.5), (a + b) * 0.995)
        d = vnorm(d)
        # Bend plane: toward the pole, but held to last frame's plane where
        # the pole is nearly along the arm (there it says nothing and the
        # elbow would flip).
        pole = vnorm(pole)
        k = abs(vdot(pole, d))
        want = vsub(pole, vscale(d, vdot(pole, d)))
        side = vnorm(want) if vlen(want) > 1e-6 else None
        if prev_side is not None:
            # Last frame's plane, carried onto this arm direction.
            prev = vsub(prev_side, vscale(d, vdot(prev_side, d)))
            prev = vnorm(prev) if vlen(prev) > 1e-6 else side
            if side is None:
                side = prev
            else:
                # Turn toward the pole at most STEP per frame, and not at
                # all where the pole lies along the arm.
                ang = math.atan2(vdot(vcross(prev, side), d), vdot(prev, side))
                step = math.radians(ELBOW_STEP) * (1.0 - smooth((k - 0.6) / 0.3))
                ang = max(-step, min(step, ang))
                side = vnorm(vadd(vscale(prev, math.cos(ang)), vscale(vcross(d, prev), math.sin(ang))))
        if force_side is not None:
            fs = vsub(force_side, vscale(d, vdot(force_side, d)))
            if vlen(fs) > 1e-6:
                side = vnorm(fs)
        self.side = side
        ca = (a * a + dist * dist - b * b) / (2 * a * dist)
        elbow = vadd(root, vadd(vscale(d, a * ca), vscale(side, a * math.sqrt(max(0.0, 1 - ca * ca)))))
        tip = vadd(root, vscale(d, dist))
        normal = vnorm(vcross(side, d))
        for j, al, hl, goal_a in ((up, self.a_up, self.h_up, vsub(elbow, root)),
                                   (fo, self.a_fo, self.h_fo, vsub(tip, elbow))):
            _, wq, _ = m.fk(pose)
            set_world_rot(m, pose, wq, j, frame_from(al, hl, goal_a, normal))
        # Hand: wanted world rotation; move half its roll into the forearm.
        _, wq, _ = m.fk(pose)
        local = qmul(qconj(wq[fo]), hand_q)
        axis = self.a_fo
        roll = twist_about(qmul(local, qconj(self.rest_q)), axis)
        roll = (roll + math.pi) % (2 * math.pi) - math.pi
        # Unwrap against last frame: the twist may pass half a turn for a
        # moment, but it must not jump there.
        roll += 2 * math.pi * round((self.prev_roll - roll) / (2 * math.pi))
        self.roll = roll
        t, q, s = pose[fo]
        pose[fo] = (t, qnorm(qmul(q, axis_quat(axis, math.degrees(roll * 0.5)))), s)
        _, wq, _ = m.fk(pose)
        set_world_rot(m, pose, wq, ha, hand_q)
        return vlen(vsub(tip, target)), elbow


def seg_dist(p, a, b):
    ab = vsub(b, a)
    t = max(0.0, min(1.0, vdot(vsub(p, a), ab) / max(vdot(ab, ab), 1e-9)))
    return vlen(vsub(p, vadd(a, vscale(ab, t))))


def set_world_pos(m, pose, j, pos):
    wp, wq, _ = m.fk(pose)
    p = m.joints[j]['parent']
    t, q, s = pose[j]
    pose[j] = (qrot(qconj(wq[p]), vsub(pos, wp[p])), q, s)


def swing_frames(m, keys, settle_in, state=None, opt=None):
    """state = (elbow sides, wrist rolls) carried in from the clip this one chains
    from, so its first frame repeats that clip's chain frame exactly.
    opt lets make_charge_moves.py pose other axe moves with the same solver:
    seconds, settle(t) and home(t) weights, spread(t) of the grip."""
    opt = opt or {}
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

    arms = [Arm(m, base, arm[:3], arm[3]) for arm in ARMS]
    frames, worst = [], 0.0
    sides, rolls, grip_ref = state if state else ([None, None], [0.0, 0.0], [None, None])
    # Each hand's handle axis and forearm axis, in the hand's own frame.
    g_loc = [qrot(qconj(q), shaft0) for q in hand_q0]
    f_loc = [qrot(qconj(q), vnorm(vsub(wp[a.j[2]], wp[a.j[1]]))) for q, a in zip(hand_q0, arms)]
    chain_at = int(round(CHAIN * FPS))
    out_state = None
    # Frame count = SECONDS * FPS so the engine's clip length is SECONDS.
    count = int(round(opt.get('seconds', SECONDS) * FPS))
    for i in range(count):
        t = i / FPS
        mid, shaft, yaw, lean, drop = sample(keys, t)
        # Only for placing the grips; the axe's roll about its shaft is set
        # by the left hand below.
        axe_dir = qnorm(min_rot(shaft0, shaft))
        # Opening swing blends in from idle; every clip settles back to idle.
        settle = (smooth(t / 0.10) if settle_in else 1.0) * (1.0 - smooth((t - retime(1.083)) / 0.23))
        if 'settle' in opt:
            settle = opt['settle'](t)
        axe_use = slerp((0.0, 0.0, 0.0, 1.0), axe_dir, settle)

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

        # The right hand slides up the handle toward the left for the swing
        # (the idle grip is 38 units wide, and with the axe pointing ahead
        # that put the pommel hand behind his hips) and back out after.
        if t < retime(0.95):
            spread = 1.0 - (1.0 - GRIP_SWING) * smooth(t / retime(0.30)) if settle_in else GRIP_SWING
        else:
            spread = GRIP_SWING + (1.0 - GRIP_SWING) * smooth((t - retime(0.95)) / 0.35)
        if 'spread' in opt:
            spread = opt['spread'](t)
        gr = [vscale(g, spread) for g in grips]
        centre = vadd(cog, mid)
        centre = vadd(vscale(mid0, 1.0 - settle), vscale(centre, settle))
        # Keep both grips in reach: slide the axe toward a shoulder that
        # can't get there (the key table is in body proportions, not exact).
        wp2, _, _ = m.fk(pose)
        for _ in range(6):
            moved = False
            for arm, off in zip(ARMS, gr):
                sh = wp2[J[arm[0]]]
                reach = 0.97 * (vlen(vsub(wp2[J[arm[1]]], sh)) + vlen(vsub(wp2[J[arm[2]]], wp2[J[arm[1]]])))
                tgt = vadd(centre, qrot(axe_use, off))
                over = vlen(vsub(tgt, sh)) - reach
                if over > 0.01:
                    centre = vadd(centre, vscale(vnorm(vsub(sh, tgt)), over))
                    moved = True
            if not moved:
                break
        # Elbows keep the rig's rest bend direction, turned with the chest.
        poles = [qrot(axis_quat((0, 0, 1), yaw), a.pole0) for a in arms]
        # Each hand closes round the handle, and its roll about the handle
        # follows its forearm, as a real grip does; the axe hangs off the
        # left hand, so the left forearm sets the axe's roll. Each elbow
        # then swings round its shoulder-hand line (a few degrees a frame)
        # to where the forearm needs the least twist, kept out of the chest.
        # (Before, the axe's roll came from its direction alone and the
        # elbows from fixed poles, and the wrists had to make up the rest:
        # up to a full turn per swing, sokky 2026-12-31, arms twisting.)
        wp2, _, _ = m.fk(pose)
        # Spine line, carried on up through his head.
        spine = (wp2[J['BD-00']], vadd(wp2[J[NECK]], vscale(vnorm(vsub(wp2[J[NECK]], wp2[J['BD-00']])), 10.0)))
        hands = [None, None]
        new_sides = [None, None]
        new_refs = [None, None]
        for n in (0, 1):
            arm = arms[n]
            rq = axe_use
            target = vadd(centre, qrot(rq, gr[n]))
            d = vnorm(vsub(target, wp2[arm.j[0]]))
            pole_s = vsub(poles[n], vscale(d, vdot(poles[n], d)))
            pole_s = vnorm(pole_s) if vlen(pole_s) > 1e-6 else None
            ref = sides[n] if sides[n] is not None else pole_s
            ref = vnorm(vsub(ref, vscale(d, vdot(ref, d))))
            best = None
            for step in range(-4, 5):
                ang = math.radians(SWIVEL_STEP * step / 4.0)
                cand = vnorm(vadd(vscale(ref, math.cos(ang)), vscale(vcross(d, ref), math.sin(ang))))
                trial = list(pose)
                arm.solve(m, trial, target, poles[n], sides[n], qmul(rq, hand_q0[n]), rolls[n], cand)
                wpt, _, _ = m.fk(trial)
                fdir = vnorm(vsub(wpt[arm.j[2]], wpt[arm.j[1]]))
                shaft_n = shaft if n == 0 else qrot(axe_use, shaft0)
                # Roll of the grip round the handle: from the forearm, but held
                # to last frame's where the forearm lies along the handle
                # (the pommel arm at full stretch) and says nothing.
                fp = vsub(fdir, vscale(shaft_n, vdot(fdir, shaft_n)))
                if grip_ref[n] is not None:
                    gp = vsub(grip_ref[n], vscale(shaft_n, vdot(grip_ref[n], shaft_n)))
                    if vlen(gp) > 1e-6:
                        gp = vnorm(gp)
                        if vlen(fp) < 1e-6:
                            fp = gp
                        else:
                            # Turn at most GRIP_STEP a frame, and less the
                            # more the forearm lies along the handle.
                            fpn = vnorm(fp)
                            ang = math.atan2(vdot(vcross(gp, fpn), shaft_n), vdot(gp, fpn))
                            lim = math.radians(GRIP_STEP) * smooth((vlen(fp) - 0.15) / 0.45)
                            ang = max(-lim, min(lim, ang))
                            fp = vadd(vscale(gp, math.cos(ang)), vscale(vcross(shaft_n, gp), math.sin(ang)))
                hq = frame_from(g_loc[n], f_loc[n], shaft_n, vadd(vscale(shaft_n, vdot(fdir, shaft_n)), fp))
                if n == 0:
                    rq_c = slerp((0.0, 0.0, 0.0, 1.0), qhemi(qmul(hq, qconj(hand_q0[0])), (0.0, 0.0, 0.0, 1.0)), settle)
                    hq_use = qmul(rq_c, hand_q0[0])
                else:
                    held = qmul(axe_use, hand_q0[1])
                    hq_use = slerp(held, qhemi(hq, held), settle)
                trial = list(pose)
                arm.solve(m, trial, target, poles[n], sides[n], hq_use, rolls[n], cand)
                wpt, _, _ = m.fk(trial)
                gap = seg_dist(wpt[arm.j[1]], spine[0], spine[1])
                cost = math.degrees(arm.roll) ** 2 + 400.0 * max(0.0, ELBOW_CLEAR - gap) ** 2
                cost += 0.3 * (SWIVEL_STEP * step / 4.0) ** 2
                # No chicken wings: elbow kept below the shoulder.
                cost += 40.0 * max(0.0, wpt[arm.j[1]][2] - wpt[arm.j[0]][2] + 2.0) ** 2
                if pole_s is not None:
                    cost += 1500.0 * (1.0 - vdot(cand, pole_s))
                if best is None or cost < best[0]:
                    best = (cost, cand, hq_use, rq_c if n == 0 else None, fp)
            _, new_sides[n], hands[n], rq_c, ref_out = best
            new_refs[n] = vnorm(ref_out)
            if n == 0:
                axe_use = rq_c
        for n, (arm, pole) in enumerate(zip(arms, poles)):
            target = vadd(centre, qrot(axe_use, gr[n]))
            miss, _ = arm.solve(m, pose, target, pole, sides[n], hands[n], rolls[n], new_sides[n])
            worst = max(worst, miss)
        sides = [a.side for a in arms]
        grip_ref = new_refs
        rolls = [a.roll for a in arms]
        if i == chain_at - 1:
            out_state = (list(sides), list(rolls), list(grip_ref))
        # IK leaves small twists the idle pose doesn't have: fade them out
        # so the last frame is exactly the idle the graph returns to.
        home = smooth((t - retime(1.10)) / 0.20)
        if 'home' in opt:
            home = opt['home'](t)
        if home > 0:
            pose = [(vadd(vscale(p[0], 1 - home), vscale(b[0], home)), slerp(p[1], b[1], home), p[2])
                    for p, b in zip(pose, base)]
        if frames:
            pose = [(p[0], qhemi(p[1], q[1]), p[2]) for p, q in zip(pose, frames[-1])]
        frames.append(pose)
    return frames, worst, out_state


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
    # Each chained clip starts from the state of the clip it follows:
    # opening -> R -> L -> R ... Settle L's chain state into R's start.
    built = {}
    state = None
    for name, keys, settle_in in CLIPS:
        built[name] = swing_frames(m, keys, settle_in, state)
        state = built[name][2]
    for _ in range(4):
        built[CHAIN_R] = swing_frames(m, KEYS_CHAIN_R, False, built[CHAIN_L][2])
        built[CHAIN_L] = swing_frames(m, KEYS_CHAIN_L, False, built[CHAIN_R][2])
    for name, keys, settle_in in CLIPS:
        out, worst, _ = built[name]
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
