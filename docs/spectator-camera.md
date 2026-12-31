# Spectator camera

Spectators get Deadlock's observer camera, sized to our heroes like the
[third-person camera](thirdperson-camera.md). Code: `Spectator_*Cam*` and
`Spectator_Zoom` in `src/client/View.qc`, `Spectator_FreeMove` and
`ncSpectator::ProcessInput` in `src/shared/game/Spectator.qc`, constants in
`Spectator.h`. No Valve file is in this repo.

## Controls

| | keyboard and mouse | controller |
|---|---|---|
| next / previous player | attack / hero tool (Mouse 1 / Mouse 2) | the same binds (RT / LT) |
| zoom in / out | wheel up / down | RB / LB |
| free camera on / off | C | X |
| free camera up / down | jump / crouch (Space / Ctrl) | the same binds |

Mouse 1, Mouse 2, the wheel, C and Ctrl are Deadlock's defaults. Deadlock flies
up with Shift and uses Space to swap teams; we keep Space for up. The wheel, C
and the controller zoom and free camera buttons are fixed while spectating.

## Read from Deadlock (`client.dll` and its key list, December 2026 build)

* Zoom has 5 steps. One step in from the closest is the player's own view.
* Chase camera: centred behind the player, orbiting with the spectator's mouse.
  80 units back at step 1 to 330 at step 5; the pivot goes from 0.75 to all of
  the hero's pivot height. The wall trace starts 10 behind the pivot.
* Zoom and the change to and from the player's view decelerate into place at
  20, about 0.22 s for the full range.
* Free camera: 600 units/s, acceleration 5, friction 4. The move keys fly level
  whatever the pitch, and up and down are separate keys.

The chase distances and pivot are multiplied by
`ncPlayer::ThirdPersonCameraScale`, so they fit heroes smaller than Deadlock's.
Speeds are not scaled. Friction is applied every input frame, so the measured
top speed is about 530-570.

## Our own choices

* "Player view" is the player's first-person view. In Deadlock it is their
  third-person view, because that is how Deadlock is played.
* Following starts at zoom step 1, and keeps the last step after that.
* The free camera starts where the chase camera was, and C goes back to the
  last player followed.
* Leaving the player view keeps looking the way they looked.
* If the followed player dies, the camera goes free where they were, as before.
* Wall sweep size and ease-out come from the third-person camera.

Not ported: Deadlock's directed (automatic) camera, team vision toggles, and
the free camera colliding with some geometry. Whether Deadlock glides or cuts
between players was not established; ours cuts.
