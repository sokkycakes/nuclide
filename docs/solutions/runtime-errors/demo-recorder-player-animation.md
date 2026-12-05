---
title: "Recording player's model does not animate during demo playback"
date: 2026-09-26
type: fix
module: "CSQC player animation and prediction"
problem_type: runtime_error
status: resolved
tags: [player, animation, csqc, demo]
---

# Cause

`ncPlayer::predraw()` excluded `player_localnum + 1` from the animation update
used for network-driven players. During client demo playback that slot still
identifies the recording player, but it cannot depend on live input prediction
to build its rendered pose. Ordinary QWD playback also entered `PreFrame`,
`PostFrame`, and `Predict_EntityUpdate`, allowing prediction and rollback to
interfere with the recorded state.

FTE's `isdemo()` returns 1 for ordinary demos and 2 for MVD playback. Checking
only 2 does not fix client recordings.

# Fix

- Update every demo player's animation in `predraw`, including the recorder.
- Skip player prediction and its matching rollback during playback.
- Treat playback entities as snapshots in `Predict_EntityUpdate`.

Live player ownership and the network payload are unchanged.

# Verification

`python Tools/stiletto/test_demo_animation.py` builds an isolated instrumented
client, records a real QWD with hero selection, movement and jumping, then
replays it. It checks the recorder's animation calls, rendered frame and clock
changes, recorded movement, living player state, absence of playback physics,
and runtime errors. Record before hero selection so the QWD contains the
initial custom player state as well as later deltas.

The pre-fix QWD probe at `worldsrc/build/demo-animation/20260926-131908/`
showed no animation updates or rendered pose changes, despite recorded motion,
and detected playback physics. The corrected fixture and fix passed all eight
checks at `worldsrc/build/demo-animation/20260926-132118/result.json`.
The production client also compiles successfully with existing warnings.

Installed the production client at `base/csprogs.dat`,
`base/maps/ftew_client.dat`, and `base/maps/parallel_client.dat`. The alternate
server programs were stale: the first MVD check failed with an illegible server
message. Synchronized `base/maps/ftew_framework.dat` and
`base/maps/parallel_framework.dat` with the existing `base/progs.dat` used by the
passing QWD test. Previous installed files are backed up under
`worldsrc/build/demo-animation/before-install/`.

The repeated MVD regression passed all 23 checks at
`worldsrc/build/mvd-playback/20260926-132352/result.json`, including live player
and spectator rendering, recording, embedded client recovery, tracking and free
cameras, and clean runtime exits.

Restart the local game to load the updated client. Existing demos may request
their original cached CSQC program; rebuilding `base/csprogs.dat` does not
automatically upgrade that code. Original demo caches are preserved.

# Existing recording: test01.qwd.gz

The user's screenshot showed the original September 23 recording, which requests
cached client `c5ecd7c.dat` (September 18). The source fix above was not executing
in that recording. The initial new-recording regression was insufficient evidence
that the user's existing demo was repaired.

Reproduced both frozen Collier and frozen Juliet in this exact demo. Owner frame
and frame time stayed at zero, and its skeleton was never built, despite recorded
movement and class changes.

`Tools/stiletto/repair_demo_animation.py` produces a separate repaired QWD and a
separately checksummed, **playback-only** client from that exact old build. It
validates the complete original client SHA-256 and all four statement patterns
before modifying them. It enables snapshot animation for the recorder and skips
prediction/rollback, retaining every decoder, field, and network payload. It
updates the new demo's two serverinfo client references and enclosing packet
lengths. Unsupported client builds are rejected. Never install this specialized
cache as a live `csprogs.dat`.

Created `base/test01-animations-fixed.qwd.gz`, using cache `f3708fdc.dat`.
Play with:

```text
playdemo test01-animations-fixed.qwd.gz
```

Before/after native playback at 20 and 500 seconds verified Collier and Juliet:
the original remains frozen, while the repaired copy builds a skeleton and
changes animation sequences and clocks. Screenshots confirm rendered poses.
All 11 assertions passed in `worldsrc/build/test01-animation/result.json`.
The original demo/cache hashes are unchanged. Captures, logs, entity dumps,
and the comparison scripts are retained beside the report.
