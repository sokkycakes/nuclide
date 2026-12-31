# Third-person camera

`thirdperson` (`pm_thirdPerson`) uses an over-the-shoulder camera with the same
rig and numbers as Deadlock's. Code: `ncPlayer::ThirdPersonCameraOrigin` and
`ncPlayer::UpdateAliveCam` in `src/shared/game/Player.qc`. First person is still
the default. No Valve file is in this repo.

## Numbers read from Deadlock

Read from an installed copy, December 2026 build. Each hero model has camera
attachments relative to the feet: a standing and a crouching pivot, and `far`,
`near` and `gunaim` poses for level, straight-down and straight-up pitch.
Deadlock tunes them per hero; ours are the medians of seven heroes (Haze,
Chrono, Hornet, Dynamo, McGinnis, Nurse, Priest).

| cvar | value | range over the seven |
|---|---|---|
| `pm_thirdPersonPivot` | 90 | 86-98 |
| `pm_thirdPersonPivotCrouch` | 65 | 57-81 |
| `pm_thirdPersonDist` (level) | 108 | 92-119 |
| `pm_thirdPersonDistDown` | 92 | 66-128 |
| `pm_thirdPersonDistUp` | 75 | 67-87 |
| `pm_thirdPersonSide` | 38 | 33-42 |
| `pm_thirdPersonUp` | 0 | zeroed by the game |
| `pm_thirdPersonNearBack` / `NearSide` | 16 / 19 | 14-19 / 16-25 |

From the code in `client.dll`:

* The side offset is averaged over a pose set and the vertical offset is zeroed
  (`citadel_camera_use_vmdl_flatten_*`, both on by default).
* Poses blend over pitch with `0.5 * (1 - cos(pi * t))`.
* The crouch fraction settles with deceleration 80
  (`citadel_camera_height_approach_speed`), about 0.11 s for the full change:
  `pm_thirdPersonCrouchAccel`.
* Pitch is limited to +-89 and hero FOV defaults to 90.

## Units and field of view

Distances are used 1:1. The median height of the heroes' `aim` attachment is
63.9 above the feet; our eye is 64.

Bulwark's `fov` is the horizontal angle on a 4:3 screen, widened for wider
screens, so `fov 90` is about 106 degrees across at 16:9. We assume Deadlock's
90 follows the same Source convention; that was not confirmed in its code. Our
default is already 90, so it is unchanged.

## Our own choices

* `pm_thirdPersonRadius` 8. Deadlock's sweep to the near point uses 8.25; the
  size of its later sweep was not established.
* `pm_thirdPersonReturnSpeed` 300, an estimate. Deadlock softens walls with a
  cone of 128 traces, which is not ported.
* The near pose uses its level-pitch distance at every pitch.
* `pm_thirdPersonAimConverge`. Our shots follow the eye ray, and the HUD
  crosshair is the screen centre, so the camera turns to look at what the eye
  ray hits. The view therefore shifts slightly when the target distance jumps.
  Set it to 0 to keep the camera parallel to the aim; shots then land off the
  crosshair at close range.

Not ported: the zoomed (`gunaim`) pose, camera wobble, and per-hero values.
