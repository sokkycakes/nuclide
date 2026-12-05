---
title: "Parallel Play join menus during live matches and XR input lifetime"
date: 2026-09-15
type: fix
module: "Arena UI / Duel session / player input"
problem_type: runtime_error
status: resolved
tags: [parallel-play, duel, queue, spectator, xr, csqc]
---

# Report

With four players, joining after the first pair left warmup could fail through
the menu. Leaving the queue also produced a server abort in
`ncXRManager::InputFrame` when it called a NULL input-device method.

# Findings and changes

The session allocator can create a second pair while the first pair is live;
the initial native test using normal console commands confirmed that behavior.
The menu and player lifecycle had separate faults:

- `WebCoreArenaUI_Publish` closed the selector for every non-WARMUP phase,
  including non-competing spectators. It now closes for competing players only.
- Arena UI reads used `player_localentnum`, which FTE can set to the viewed or
  chased entity. Personal arena state, hero and participation now use the actual
  local client slot (`player_localnum`) and don't require a visible CSQC entity.
- Rejoining a live arena left a non-competitor in that arena while choosing a
  hero. Parallel Play join/play now returns them to freeplay after releasing
  their old queue slot. READY UP continues to reserve a waiting opponent or an
  empty arena. Existing competitors and queued reservations are protected by
  the freeplay helper.
- `FindXRInput` skipped devices owned by the requested player and could return
  someone else's device. The ownership comparison is corrected and existing
  devices are rebound to their owner's XR space.
- Arena cleanup preserved players and inventory but could remove their XR
  space/input entities. These helpers now survive resets and follow the owning
  player's arena, as inventory does. Projectiles still follow arena cleanup.
- XR update/availability paths validate the cached helpers' lifetime, class and
  owner before using them, rebuilding invalid references before input dispatch.

The XR ownership and cleanup faults were established by source inspection; the
exact reported intermittent NULL-call stack was not reproduced in the initial
staggered run. The new lifetime checks exercise the unsafe cleanup boundary
directly without relying on the timing of entity reuse to produce a crash.

# Validation

`Tools/stiletto/parallel_stagger.qc` wraps the production Duel rules for testing
and schedules normal client commands only after four players have spawned.
`Tools/stiletto/test_parallel_stagger.py` runs a listen host plus three graphical
clients with the WebCore HUD/menu enabled. It covers:

- Host chooses Collier without readying; Vagrant/Juliet form the first live pair.
- The fourth player opens hero selection and readies after that pair is live.
- Host leaves and rejoins; a competitor also leaves and rejoins a running arena.
- Both pairs reach LIVE. Pair membership may change because the allocator fills
  waiting opponents first; the test checks capacity and participation instead
  of requiring the original pairings after departures.
- Three consecutive death/round-reset cycles in both arenas, with all players
  alive again and no server/client QC aborts.

Test-only server/client builds (`build_stagger_probes.py`) additionally check
input-helper ownership and survival across resets, and simulate a different
camera target while the local spectator reopens their selector. These checks
passed. `test_parallel_stagger.py --production` uses uninstrumented server/client
programs; its staggered joins, menu snapshots and repeated respawns passed.
Logs/results: `worldsrc/build/parallel-stagger/after` and `production`.

`build_gamecode.ps1` now compiles and publishes Duel rules alongside server and
client code, including both FTEW and Parallel Play aliases, to keep launch paths
consistent. Existing compiled programs were backed up under
`worldsrc/build/parallel-stagger/before-publish-*`.

Restart host and clients to load the rebuilt programs. Engine executables and
the WebCore plugin were not changed by this fix.
