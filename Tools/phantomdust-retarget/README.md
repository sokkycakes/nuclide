# Phantom Dust animations on Juliet

The original **Psycho Knife** and **Psycho Blade** protagonist animations are
retargeted onto Juliet's existing Dark Samus skeleton and installed in
`base/models/player/damus.iqm`.

| Clip | IQM sequence | Source skill / motion | Frames | Rate |
| --- | --- | --- | --- | --- |
| `pd_psycho_knife` | 36 | 3 / 64 | 40 | 60 fps |
| `pd_psycho_blade` | 37 | 5 / 71 | 54 | 60 fps |

Both clips are non-looping. The source decoder comes from the recovered viewer
at `C:/Users/sokky/Documents/code/ghidra projects/phantomdust/native` (work
associated with the MGS project). The user confirmed that “Psycho Slash” meant
Psycho Blade. The recovered database has no skill named Psycho Slash.

## Use

- Run **Preview Juliet.cmd** here to watch both clips. Set `pd_preview_speed`
  in the console to change speed (1 is original, 0.5 is half speed).
- Open `worldsrc/assets/juliet-phantomdust/Juliet_PhantomDust.blend` for the
  textured, editable Juliet rig. Its two actions have the clip names above;
  use frames 1–40 for Knife and 1–54 for Blade. Textures are packed.
- FTE's model viewer can also open `models/player/damus.iqm`; use PgUp/PgDn
  to reach sequences 36 and 37.

Juliet's melee input now spends her offloaded charge: Stage 2 (55–<85%) uses
Psycho Knife, Stage 3 (85%+) uses Psycho Blade. The tool input still banks charge
or quick reloads it. Empty/Stage 1 banks do not swing or spend charge. Both use
full-body gestures; the gun is hidden during recovery. See
`docs/solutions/gameplay/juliet-banked-melee.md` for timing and validation.
Restart the game/server after installing the model, entityDefs and rebuilt
server/client gamecode together.

## Transfer

`export_motion.cpp` links the existing x86 `pd_recovered` decoder and samples
`Player/pc00a/pc00a.alr` using its skill database references. It reads the source
project without modifying it. `source.json` preserves all original world-space
bone matrices, parents, skill numbers, release/recovery values and scene travel.
Matrices are column-major; the source is Y-up. The viewer advances at 60 Hz.

`retarget.py` reads the actual shipped IQM joints, not a potentially different
Blender source rig. It compensates bind orientation, maps torso/neck/head and
limb chains, and matches limb directions while retaining Juliet's bone lengths.
The unmapped shoulder armor, fingers and cannon helpers inherit Juliet's own
hierarchy. The body faces FTE +X. Source scene travel is removed each frame;
pelvis height/stance offsets and the original rotations remain. The raw source
export retains travel if a future gameplay implementation needs it.

Geometry, materials, vertex weights, skeleton and the original 36 clip indices
are preserved. The IQM animation channels are requantized to accommodate the
new poses; the measured maximum old-channel difference is about 0.0000153
(translation difference below 0.000004 units). Existing frame bounds remain,
and new bounds are computed from the fully skinned mesh.

## Rebuild and validate

Run `Build.ps1` with the existing local Phantom Dust build and Blender 5.1.
After installation, specify the original model explicitly to avoid appending
duplicate clips:

```powershell
Tools/phantomdust-retarget/Build.ps1 -SourceIqm worldsrc/build/phantomdust-juliet/damus-before-phantomdust.iqm
python Tools/phantomdust-retarget/install.py
python Tools/phantomdust-retarget/preview.py
```

The builder writes a candidate model and editable scene under
`worldsrc/build/phantomdust-juliet/`. Installation verifies the model hashes,
preserves the pre-import backup, replaces the live model, and copies the scene,
source poses and reports into `worldsrc/assets/juliet-phantomdust/`.

Validation performed:

- Both names resolve to sequences 36/37 in the installed FTE model.
- All 94 saved Blender frames reproduce the candidate IQM bone transforms
  within 0.0018 units/component.
- Per-frame world rotation changes on mapped bones match the source within
  0.04 degrees. Blade's fast shoulder turn at frames 31–32 exists in the
  recovered source; it is not smoothed away.
- Absolute head, chest and pelvis facing matches the recovered source within
  0.03 degrees. Knee surface-facing error is below 2.46 degrees after limb aim
  correction; thigh error is below 7.83 degrees from differing rest proportions.
- Mapped rotation matrices must have determinant +1 before quaternion encoding.
- The existing mesh/joint payload is preserved; animation channels stay finite
  and quantization error is bounded.
- Native FTE rendering passes, with the pose sheet saved as
  `base/juliet_phantomdust_preview.png`, plus `_front.png` and `_side.png` views.

The separate preview client module lives at
`base/maps/juliet_phantomdust_preview.dat`; it does not replace normal CSQC.

## Front/back correction

The initial bake inferred forward from a shoulder/up cross product. This
pointed toward Juliet's back (+Y) although her visor and toes face -Y in the
IQM bind. The source's rendered bind faces -Z with Y up. The two anatomical
bases have different handedness; the old transfer therefore produced reflected
bone matrices (determinant -1), then incorrectly extracted quaternions from them.
Limb aiming still followed the trajectory while the skinned surfaces faced back.

Forward is now explicitly verified for each rig. The source-to-target handedness
conversion appears on both sides of the orientation transfer, yielding proper
rotations. The root helpers and existing animations are retained. Tests compare
absolute body-surface directions as well as frame-to-frame motion; turn
magnitudes alone cannot detect the original error. See
`docs/solutions/runtime-errors/phantomdust-juliet-reflected-retarget.md`.
