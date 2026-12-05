---
title: Phantom Dust retarget bends Juliet with body surfaces facing backward
date: 2026-10-03
category: runtime-errors
tags: [animation, iqm, retargeting, juliet]
---

## Symptom

Psycho Knife / Psycho Blade trajectories were recognizable, but the back of
Juliet's head and the backs of her knees faced the action's forward direction.
The chest and knee armor appeared to behave as the character's back.

## Cause

`Tools/phantomdust-retarget/retarget.py` built both anatomical frames using a
shoulder/up cross product. The target basis pointed toward +Y, while Juliet's
actual IQM bind faces -Y (confirmed by visor and foot-to-toe direction).
The recovered Phantom Dust bind faces -Z with Y up, confirmed by front/back
renders using its own native renderer.

The source anatomical basis has determinant -1; the correct target and runtime
bases have determinant +1. The old target basis also had determinant -1, so
the transfer produced reflected orientation matrices. Converting these to
quaternions discarded the reflection and gave an incorrect physical orientation.
The later limb aim pass could still make joints follow the intended trajectories.

Frame-to-frame rotation magnitudes and Blender/IQM agreement both passed the
initial checks because neither established the actual front of the skinned body.

## Fix

Specify verified source/target forward hints independently of shoulder and up
vectors. Retain right/up and flip only the inferred forward when necessary.
Preserve the paired handedness conversions in
`align * source_delta * inverse(restalign) * target_bind_rotation`.
Require determinant +1 before each mapped matrix becomes a quaternion.

Rebuilt from the pre-import IQM, reinstalled both clips, and refreshed the packed
editable scene at `worldsrc/assets/juliet-phantomdust/Juliet_PhantomDust.blend`.
The installer permits replacing a previous verified import from the same
baseline, checks the candidate's validation hash, and retains revision backups.

## Verification

- All 94 frames checked against the saved Blender actions.
- Absolute pelvis/chest/head forward differs from source by less than 0.03°.
- Knees remain within 2.46° and thighs within 7.83° after proportion/aim correction.
- Both clips rendered in FTE from oblique, front and side cameras; visor, chest,
  knee armor and bend direction were visually inspected.
- Original 36 animations and mesh/joint data are retained.

Rebuild/preview instructions are in `Tools/phantomdust-retarget/README.md`.
