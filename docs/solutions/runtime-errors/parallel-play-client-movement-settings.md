---
title: "Parallel Play hides global movement settings from remote clients"
date: 2026-09-15
type: fix
module: "Parallel Play / CSQC prediction"
problem_type: runtime_error
status: resolved
tags: [quakec, parallel-play, multiplayer, csqc]
---

# Symptoms

Remote clients report `assignment to read-only entity 0` in
`ncPlayer::Physics_Run (g_pmoveVars.::float[15])` after moving into a parallel
arena. The listen host can remain healthy. Repeated Vagrant/Juliet death and
respawn tests also produced a native client access violation with the old build.

This investigation followed a user report of `NULL function from qc (inside
spawnfunc_ncWeapon)` on respawn. That exception was subsequently reproduced and
traced to a separate engine bug; see [HUD script reentry](csqc-weapon-constructor-hud-reentry.md).
The movement fix alone does not resolve it. The shipped weapon constructor and
all eight direct constructor call targets exist in the compiled client program.

# Cause and fix

`PP_Assign` put every existing server entity into arena zero's visibility mask,
including the shared `g_pmoveVars` settings entity. `PVSF_IGNOREPVS` does not
bypass dimension visibility. A remote client moving into another arena could
lose those settings. Prediction subsequently wrote its temporary gravity value
through a missing reference. A removed settings entity could also leave a stale
reference to an edict later reused for another network object.

- `src/server/ParallelPlay.qc` makes the global movement-settings entity visible
  to all nine supported dimensions. Gameplay entities retain their arena mask.
- `src/client/entry.qc` clears the settings reference before removing its edict.
- `src/shared/physics/player_pmove.qc` waits for a valid movement-settings entity
  before predicting player physics.
- `src/shared/physics/pmove.qc` defers inherited hero settings until the global
  entity arrives; its existing receive handler then refreshes hero settings.

# Verification

`Tools/stiletto/parallel_probe.qc` now uses Vagrant and Juliet in separate pairs
and runs six extra death/respawn cycles in each arena. The runtime harness raises
the test round limit so the soak exercises round resets without ending a match.
It rejects QC exceptions, CSQC aborts and null-function errors in every client
log, in addition to requiring screenshots, responsive clients and server checks.

Two runs with the previous gamecode reproduced movement exceptions and one
native client crash each. With the fix, four real OpenGL clients completed two
simultaneous arenas, independent damage/scoring, void death, queue leave/rejoin,
and all repeated respawns without QC exceptions or abnormal process exits.
The four-client run with Parallel Play disabled also passed the original shared
duel, queue and HUD checks with no QC exceptions and all exits zero.

Evidence: `worldsrc/build/csqc-weapon-constructor/` (`before/`, `before-repeat/`,
`after/`, `baseline-repeat.log`, `fixed.log`). This is a bounded local network
test, not proof that every cause of the reported weapon-constructor crash has
been eliminated.

After publishing matching client/server gamecode, restart the host and clients
so existing sessions do not continue running the previous programs.
