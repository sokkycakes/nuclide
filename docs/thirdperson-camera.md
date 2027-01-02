# Third-person camera

`thirdperson` (`pm_thirdPerson`) uses an over-the-shoulder camera with the same
rig as Deadlock's, sized to our heroes. Code: `ncPlayer::ThirdPersonCameraOrigin` and
`ncPlayer::UpdateAliveCam` in `src/shared/game/Player.qc`. First person is still
the default. No Valve file is in this repo.

## Numbers read from Deadlock

Read from an installed copy, December 2026 build. Each hero model has camera
attachments relative to the feet: a standing and a crouching pivot, and `far`,
`near` and `gunaim` poses for level, straight-down and straight-up pitch.
Deadlock tunes them per hero; ours are the medians of 22 heroes, rounded.

| cvar | value | range over the 22 |
|---|---|---|
| `pm_thirdPersonPivot` | 94 | 71-104 |
| `pm_thirdPersonPivotCrouch` | 63 | 52-81 |
| `pm_thirdPersonDist` (level) | 107 | 92-125 |
| `pm_thirdPersonDistDown` | 83 | 56-128 |
| `pm_thirdPersonDistUp` | 77 | 62-89 |
| `pm_thirdPersonSide` | 38.5 | 32-52 |
| `pm_thirdPersonUp` | 0 | zeroed by the game |
| `pm_thirdPersonNearBack` / `NearSide` | 15 / 19 | |

From the code in `client.dll`:

* The side offset is averaged over a pose set and the vertical offset is zeroed
  (`citadel_camera_use_vmdl_flatten_*`, both on by default).
* Poses blend over pitch with `0.5 * (1 - cos(pi * t))`.
* The crouch fraction settles with deceleration 80
  (`citadel_camera_height_approach_speed`), about 0.11 s for the full change:
  `pm_thirdPersonCrouchAccel`.
* Pitch is limited to +-89 and hero FOV defaults to 90.

## Units and field of view

Deadlock's heroes are bigger than ours: the median head bone is 88 units above
the feet (bind pose), Collier's is 61. Used 1:1, the distances make our heroes
look small. So the whole rig (pivot, distances, side offset, near pose) is
multiplied by our hero's head height / `pm_thirdPersonHeadHeight` (88), and each
hero fills about as much of the screen as an average Deadlock hero.

The head height is `camera_head_height` in the hero's entityDef, measured from
the feet to the head bone in the bind pose and before `modelscale`, which is
applied on top. Set it for every hero with a new model.

| hero | head height | scale | distance (level) |
|---|---|---|---|
| Collier and the stock CS models | 61 | 0.69 | 74 |
| Clazy | 64 | 0.73 | 78 |
| Vagrant | 69 | 0.78 | 84 |
| ArchStiletto | 76 | 0.86 | 92 |
| Juliet | 77 | 0.88 | 94 |
| ArchStiletto boss (`modelscale` 1.2) | 91 | 1.04 | 111 |

Deadlock itself only follows hero size in part. Over the 22 heroes the pivot
height rises with head height (correlation 0.86), but the distance does not
(-0.10). Scaling the distance per hero is our choice.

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
* `pm_thirdPersonAimConverge`. The camera always looks exactly where the mouse
  points. Shots leave from the eye, off to the side, so the client sends aim
  angles turned toward what the screen centre shows
  (`ncPlayer::ThirdPersonAimInput`), and turns the move input back by the same
  amount so walking stays relative to the camera. Set it to 0 to aim parallel to
  the camera; shots then land off the crosshair at close range. Before this the
  camera itself turned, up to 40 degrees, whenever the target distance jumped.
* For a projectile that arcs, a second, half-transparent crosshair marks its
  landing point, in third person only; the normal crosshair stays in the
  centre. The landing marker is full size within `cl_crossLandNear` (256)
  units of the throw and shrinks with distance beyond that, down to
  `cl_crossLandMinScale` (0.5). `cl_crossLandAlpha` (0.5) sets its
  transparency. It is hidden when the landing point is behind the camera. A
  weapon opts in with `crosshair_projectile` and `crosshair_gravity` in its
  entityDef; Vagrant's knife does. Code: `Cross_DrawArc` in
  `src/client/crosshair.qc`.

Not ported: the zoomed (`gunaim`) pose, camera wobble, and each hero's own
hand-tuned distances.
