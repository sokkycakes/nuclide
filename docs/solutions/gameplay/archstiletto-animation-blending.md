---
title: Archstiletto eased idle/run and attack transitions
date: 2026-09-17
category: gameplay
tags: [animation, player, iqm, archstiletto]
---

Archstiletto's full-body IQM previously replaced the entire skeleton when moving
between idle/run or entering/leaving a gesture. The clips animated internally,
but their boundaries snapped.

## Peace Walker reference

Inspected the local PC runtime decompilation at
`C:/Users/sokky/Documents/code/ghidra projects/mgs/exports/runtime-full/decompiled/`.
These remain raw Ghidra address names; the descriptions below are analysis,
not recovered original symbol names.

- `140421d50.c`: character/model update calls `14041df40` before pose processing
  in `14041e130`.
- `14041df40.c`: transition countdown at `+0x1c`, duration at `+0x24`, weight at
  `+0x20`, and a bone mask at `+0x38`. It clamps the weight, blends arrays of
  four-component rotations through `140601250`, interpolates position data,
  advances the weight/countdown, then normalizes the rotations via `140601180`.
- `140601250.c`: quaternion spherical interpolation pattern: dot product,
  negative-dot sign correction for the shorter arc, trigonometric weights, and
  a linear fallback for nearly equal orientations.
- `140601180.c`: four-component normalization.
- `14040ce10.c`: camera position smoothing computes
  `target - (target - current) * decay`; the decay comes from `1409552b0`
  with a stored base of 0.75 and a timing parameter (see the decomp workspace's
  `docs/camera-code-map.md`). This retains a fraction of the remaining error:
  a fast initial approach followed by progressively slower settling.

This establishes timed character-pose interpolation in Peace Walker. It does
not establish which exact blend duration/curve its idle/run actions select.
Nuclide's durations and exponential curve below are our tuning, not a claim to
reproduce Peace Walker exactly. The implementation uses ordinary quaternion
interpolation math rather than copying the decompiled functions.

## Implementation

`hero_archstiletto.def` opts into the client render pass:

| Key | Seconds | Applies to |
| --- | ---: | --- |
| `anim_blend_locomotion` | 0.26 | Idle/run in either direction |
| `anim_blend_attack` | 0.14 | Entry into primary/ALT and new attack gestures |
| `anim_blend_recovery` | 0.24 | Attack exit to idle/run |

`ncPlayer::RenderPoseBlend` runs in `predraw`, after simulation/prediction and
before attachments, onion ghosts and entity drawing. It snapshots the last
displayed skeleton on a clip/gesture change, then blends toward the current
destination clip using `(1 - 2^(-6*t)) / (1 - 2^-6)`, clamped to exact endpoints.
This replaces the original symmetric smoothstep at the user's request: start
quickly, end slowly. The blend covers about 66% of the change in the first
quarter and 89% by halfway, with six half-lives normalized to the configured
duration. The user requested a more pronounced, longer ease: durations increased
from 160/80/140ms to 260/140/240ms for locomotion/attack entry/recovery, and the
curve increased from five to six half-lives for a stronger settling tail.
Interrupting a transition starts from the
already blended visible pose. Attack-time rewinds over 50ms detect same-clip
restarts without confusing ordinary gait loops with transitions.

`PlayerPoseBlend.qc` interpolates bone rotations with shortest-arc quaternion
SLERP and translation/scale separately. FTE's matrix-element retain blend can
shrink the weapon during large rotations; the quaternion path avoids that.

The two pose caches are client-only and outside network/prediction rollback.
Duplicate draws and replayed inputs cannot accumulate blend progress. Late
attack snapshots use their existing gesture time to finish entry before the
damage window. Neither gesture clocks nor movement/hit logic is delayed.
Death, entity removal, model updates and long visibility gaps discard history;
Freeze Tag holds the displayed pose. Heroes without the keys retain their
existing behavior. This changes the third-person player rig; the first-person
viewmodel keeps its existing synchronized motion.

## Validation and local deployment

- `python Tools/test_mhp3_attacks.py --pose-preview`: 75 native client checks,
  including real IQM poses, interruption continuity, both attacks, restarts,
  prediction rebuilds, late snapshots, frozen/dead states and cleanup.
  Curve checks require a fast start, decreasing increments, and exact endpoints.
  Timing checks read the hero definition and require entry to finish before both
  weapon definitions' actual damage windows.
- Identical intermediate poses at 30/60/120 FPS; exact target at completion.
- Synthetic 180-degree rotation produces a rigid 90-degree midpoint with
  independently interpolated position.
- `python Tools/test_mhp3_attacks.py`: 24 native server checks for socket sweeps,
  contact windows, damage, recovery and cancellation.
- Inspected `base/mhp3_pose_blend_preview.png`: idle/run, reverse, slash/run and
  jab/idle transition sheets. Attack rows deliberately interrupt at 0.7s to
  exercise larger rotational differences than ordinary completed recovery.
- Rebuilt through `Tools/stiletto/build_gamecode.ps1`; local normal, FTEW and
  Parallel Play gamecode aliases are synchronized. No remote release published.

Restart the game to load the changed entityDef and client program. Timing keys
can subsequently be tuned without changing the math. Interactive multiplayer
feel has not been evaluated by the user; validation used isolated native tests.
