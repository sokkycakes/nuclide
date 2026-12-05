---
title: "Spectators can cycle across Parallel Play arenas"
date: 2026-09-15
type: fix
module: "Parallel Play / spectators"
problem_type: runtime_error
status: resolved
tags: [quakec, parallel-play, multiplayer, csqc]
---

# Behavior

Spectator wheel next/previous and the observer list can select every living,
spawned player across all parallel arenas. Camera visibility follows the target;
the spectator's gameplay instance, queue membership and collision ownership stay
unchanged. HUD match data and warmup music follow the watched player, while menu
actions continue to use the local seat's participation.

# Causes and fixes

- `Spectator_IsValidChaseTarget` rejected targets with different arena IDs.
  That restriction is removed from spectator selection. Gameplay isolation still
  uses `PP_Compatible` for damage and interactions.
- Other arenas are absent from CSQC. Parallel spectator input is now selected
  only on the server, avoiding predictions against an incomplete player roster.
- `PP_UpdateSpectatorView` selects the target's visibility dimension without
  changing `pp_instance` or `*arena_id`. It preserves the spectator's own network
  entity in that dimension and survives per-frame ownership refreshes. Free-fly
  retains the last viewed arena when a target becomes invalid. Explicit arena
  assignment clears the old chase target and restores the assigned view.
- `specTarget` previously accepted only classname `spectator`, excluding the
  `ncPlayer` fake-spectator path used by Duel. It now accepts both observer types
  and checks that the requested slot is an in-range integer before edict lookup.
- Engine spectators arrived with flags zero. `changeClass("spectator")` could
  not take its client special case and had no spectator entityDef to load.
  `SpectatorConnect` now initializes `ncSpectator` and its network/free-fly state.
- `ArenaViewInfo_*` supplies watched-match HUD data separately from the existing
  local-participation `ArenaInfo_*` menu API. The standard gamecode build now
  includes `hud.dat` along with the core pair and rules modules.

# Verification

Run `python Tools/stiletto/test_parallel_spectator.py`. It compiles isolated test
programs, launches a dedicated FTE server with six real clients, creates two
simultaneous matches, and exercises one in-game observer plus one engine observer.

Both observers passed five forward wheel events and five reverse events (all four
players, both arenas, wraparound), explicit observer-list target commands, server
ownership/visibility checks, and eleven client camera/geometry checks each.
Client checks also verify watched HUD data and unchanged local menu data. All
processes exited cleanly without QC exceptions. Logs, screenshots and
`result.json` are in `worldsrc/build/parallel-spectator/`.

Built the server, client, HUD and shipped rules modules with FTEQCC. Existing
compiler warnings remain. This verifies separate network clients on Parallel
Lab; split-screen/MVD support and observing unspawned lobby players remain outside
the Parallel Play implementation's scope.

Related: [earlier spectator investigation](../../deferred/spectator-target-cycling.md).
