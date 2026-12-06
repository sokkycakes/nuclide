---
title: "Late lobby guests never enter the running game"
date: 2026-09-15
type: fix
module: "FTE lobby session / transport"
problem_type: runtime_error
status: resolved
tags: [lobby, lan, drop-in, parallel-play, engine]
---

# Cause

`Lobby_RejectsJoins()` rejected every state from countdown onwards, including
`INGAME`. The initial game connection commit was also sent only to peers present
at launch. A guest arriving after launch therefore had no path into the game.
The native reproduction logged `Lobby: join rejected (busy)` on both late attempts.

# Fix

In the canonical `workspace/fteqw/_worktrees/webcore-cpu-renderer` engine:

- Allow `INGAME` lobby joins once the current start commit and listener endpoint
  are published. Countdown, startup and closing remain closed to new joins.
- After accepting a guest and sending the roster, send the published map and
  game endpoint to that guest through the reliable lobby transport.
- Share the same per-seat start-message helper with the original launch path.
  Use the existing endpoint selection for loopback, LAN and online destinations.
- Replay the message on join retries; existing client duplicate suppression
  ensures one connection. Existing peers receive no additional start commit.

Apply script: `Tools/stiletto/fix_lobby_dropin.py`.
Review patch: `docs/verification/2026-09-15-lobby-dropin-engine.patch`.

# Validation

`Tools/stiletto/test_lobby_dropin.py` runs three native graphical game instances
with the production QC and WebCore UI. One guest joins before launch. Another
joins after launch, disconnects, and joins the same running lobby again.
Run with no flags for Parallel Play, and `--off` for ordinary Duel.

Checks cover two late game initializations, two active INGAME transitions,
the host's three-person roster, no extra map initialization or reconnection for
existing players, clean exits, and absence of join rejection / QC aborts.
Results and logs are under `worldsrc/build/lobby-dropin/{before,on,off}`.
LAN loopback is exercised; separate-machine LAN and online broker transport
are not exercised by this test. The dedicated engine variant is build-checked.

The desktop executable must be fully restarted to load this engine change.
