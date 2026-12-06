---
title: Air dash and air stall onion skins
date: 2026-09-17
tags: [fte, csqc, movement, rendering]
---

# Air dash and air stall onion skins

Enabled by default with `cg_onionFX 1`; `cg_onionFX 0` disables them.
Restart the game/server after rebuilding: both player network serializers gained
public move-event fields, so client and server gamecode must be updated together.
The normal `Tools/stiletto/build_gamecode.ps1` publishes the matching programs to
`base/` and the FTEW/Parallel aliases. No engine executable rebuild is required.

- Air dash (including acro/drop dash): six frozen poses at roughly 30 ms intervals
  over the first 180 ms. Each blue silhouette fades quadratically over 220 ms.
- Air stall: one frozen violet pose with three expanding shells, fading over 300 ms.
- The local body and a first-person spectated target do not draw ghosts in that
  view. Third-person players draw them. There is no first-person weapon echo.
- Ghosts depth-test against the map and characters, do not write depth, and cast
  no shadows. They have no collision, gameplay callbacks, or network entities.

## Implementation

`src/shared/physics/stiletto_tuning.qc` records a successful move's input command
ID and kind. Unsequenced input uses a counter. Both fields are predicted,
rolled back, saved/restored and replicated in `PLAYER_HERO_ACTIONS`, which is
visible to other players; `PLAYER_STILETTO` is stripped for unrelated clients.
Effects are allocated only during rendering. A client-side high-water mark
prevents repeated prediction commands from restarting them.

`src/shared/game/StilettoOnionFX.qc` owns six reusable render entities per player.
Snapshots copy the final bone transforms with `skel_copybones` into independent
skeletons. Frame/blend/controller state is copied for the HL model path. Capture
uses the displayed origin, including remote visual extrapolation. The owned
copy is linked with `setsize`/`setorigin` so BSP visibility bounds match its pose;
the authoritative player is never moved by this effect.

Death, spectating, model changes, entity removal, disabling the effect, large
position jumps and gaps in rendering clear history. Expired slots are retained
for reuse until that cleanup. Slow frames are not backfilled with duplicate poses.
Material definitions live at `base/textures/vfx/stiletto/onion*.mat`; timing,
colors, alpha and shell expansion are in `StilettoOnionFX.qc`.

`cg_onionFX_debug 1` logs one `ONION_FX` event per activation per client view
history, with player entity, input sequence and kind (1 dash, 2 stall).

## Verification

- `python Tools/test_onion_fx.py`: native client assertions for real movement
  trigger functions, independent bones, replay deduplication, bounded capture,
  stall/drop selection, death, spectator, teleport and removal cleanup. Also
  renders dash/stall fixtures using the shipped FTE executable and materials.
- `python Tools/test_onion_fx_ingame.py`: isolated deathmatch on `envtest.bsp`,
  selects Vagrant after startup, executes real jump/movement console inputs,
  checks one event of each kind and visible blue/violet pixels in screenshots.
  Tests use separate processes with config saving and public networking disabled.
- Logs and screenshots: `worldsrc/build/onion_fx/`; complete build log:
  `worldsrc/build/onion_build.log`.

The native tests and BSP playtest passed on 2026-09-17. A separate remote-client
visual playtest and first-person weapon effects are outside this verification.
