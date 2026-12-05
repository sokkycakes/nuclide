---
title: "Free spectator camera for client-recorded QWD demos"
date: 2026-09-26
type: feature
module: "Local CSQC playback addon"
status: resolved
tags: [demo, spectator, csqc]
---

# Usage

Reload the demo after installing `base/csaddon.dat`, then run `demo_freecam`.
The same command returns to the recorded view; explicit `demo_freecam 1` and
`demo_freecam 0` are also accepted.

- Movement uses the keys bound to forward/back/strafe.
- Mouse turns the independent camera.
- Jump/gostand/moveup ascends; duck/movedown descends.
- Speed/sprint increases speed threefold.
- `demo_freecam_speed 600` sets the normal speed.
- Optional: `bind F6 demo_freecam`.

For the repaired user recording:

```text
playdemo test01-animations-fixed.qwd.gz
demo_freecam
```

This is a flying camera without collision. A QWD only contains the entity
updates delivered to its recording client; flying elsewhere cannot recover
players or events that were never recorded. MVD playback retains its native
`autotrack user` / `track off` camera.

# Implementation

`src/client/demo_camera.src` builds a small local `csaddon.dat`. FTE loads this
alongside a demo's cached client. Its `init` hooks the Nuclide view setup,
viewmodel, HUD, command parser, and VGUI input helper using FTE multiprogs.
It runs only for ordinary demos (`isdemo() == 1`), leaving live games and MVD
on their existing paths. It preserves the old demo decoder and all player
state. It works with the repaired September 18 client without another bytecode
patch or another rewritten demo.

The input hook receives events through the original `CSQC_InputEvent`, including
actual key bindings and relative mouse motion. Public `+demo_*` movement
commands also support custom bindings. The view origin/angles belong to the
camera, not a player. Real time controls flight independently of demo speed.
The game HUD and first-person weapon are hidden while detached, and both player
models render through `VF_VIEWENTITY = 0`.

`Tools/stiletto/build_gamecode.ps1` builds/publishes this addon with the other
local game programs. Standalone build:

```powershell
Tools/stiletto/compile_map.ps1 -Compiler ./fteqcc.exe -Source ./src/client/demo_camera.src -Output ./base/csaddon.dat
```

# Verification

`python Tools/stiletto/test_demo_camera.py` temporarily installs an instrumented
addon, plays the actual repaired `test01` recording, sends key/mouse events
through its original `CSQC_InputEvent`, and captures native entity/global dumps.
It restores the production addon in a finally block. All nine checks passed:
forward press/release, ascent, mouse look, horizontal/vertical flight, remaining
stationary while detached, returning to recorded view, and no runtime errors.
Evidence: `worldsrc/build/demo-camera/result.json`, logs and core dumps.
This tests the native input callback path, not OS-level physical input delivery.

Related: [recording-player animation repair](demo-recorder-player-animation.md).
