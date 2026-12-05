---
title: "Chase spectators running movement prediction on the watched player"
date: 2026-09-17
type: fix
module: "CSQC spectator ownership and prediction"
problem_type: runtime_error
status: resolved
tags: [spectator, csqc, prediction, networking]
---

# Chase spectator prediction ownership

The reported symptom was a frozen watched player and apparent floating/hanging
while chasing Vagrant on `duel_alley.ftew`, clearing in free camera.

## Confirmed defect

FTE's `CSQC_ChangeLocalPlayer` in `engine/client/pr_csqc.c` sets
`player_localentnum` from the view entity or native spectator chase target.
`player_localnum` remains the actual client slot (zero-based).

Nuclide used the former for both the seat's input owner and local prediction
checks. A real spectator could therefore run `ncPlayer::PreFrame` and
`Predict_EntityUpdate` on somebody else's network entity, replaying the
spectator's input and treating the remote player as locally simulated.
Rendering also stopped treating that entity as a remote player.

A test-only wrapper around the actual `ncPlayer::Physics_Run` reproduced:

```text
MOTION_REMOTE_PREDICTION local=3 entity=1 viewed=1
```

This proves erroneous prediction on the observer client. The isolated tests
did not demonstrate the spectator modifying the watched player's server-side
physics, or reproduce every visual detail of the original report.

## Fix

- `src/client/entry.qc`: select the active seat first, then bind its player to
  `player_localnum + 1`.
- `src/client/predict.qc`: use that stable slot for local/remote prediction.
- `src/shared/game/Player.qc`: use that slot for local animation, body and
  attachment handling. First-person body hiding still recognizes the selected
  spectator target independently.
- `src/shared/game/Spectator.qc`: use that slot when replaying the observer's
  own acknowledged input.

The camera's view entity is not proof of input ownership. Keep view-only uses
of `player_localentnum` separate from simulation ownership.

## Verification

Run `python Tools/stiletto/test_spectator_motion.py --listen` from the Nuclide
root. This builds isolated instrumented gamecode and starts a local host plus
temporary and engine spectators. Vagrant moves and jumps on `duel_alley.ftew`
through free, chase, first-person and locked-chase phases. Native tracking is
also enabled to exercise differing viewed and owned entity numbers.

The post-fix run passed all 14 checks: no remote physics prediction, no remote
origin mutation during rendering, continued replicated motion in all six
chase phases, return to free camera, and clean exits without QC exceptions.
Server-side mode selection is deliberate fixture setup; this test does not
claim to test mouse bindings or network latency.

Logs and `result.json`: `worldsrc/build/spectator-motion-listen/`.
The pre-fix prediction trace is retained under its `before-fix/` directory.

The production client was rebuilt and installed to `base/csprogs.dat`,
`base/maps/ftew_client.dat`, and `base/maps/parallel_client.dat`. Restart the
game session to load the rebuilt client code. Server protocol and field
layout are unchanged.

Related: [Remote player origin recovery](csqc-remote-player-stuck-at-world-origin.md)
and [Parallel Play spectator selection](parallel-play-spectator-cycling.md).
