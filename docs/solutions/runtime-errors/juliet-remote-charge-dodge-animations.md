---
title: "Juliet charge and dodge animations missing on remote clients"
date: 2026-09-14
type: fix
module: "CSQC player animation replication"
category: networking-protocol
problem_type: runtime_error
status: resolved
tags: [fteqw, quakec, csqc, multiplayer, animation, juliet]
---

# Juliet charge and dodge animations missing on remote clients

## Cause

`ncPlayer::predraw()` calls `UpdatePlayerAnimation()` for remote players, selecting
charge and dodge poses from `m_julietCharging` and `m_julietDashRecovery`.
Both fields originally used `PLAYER_STILETTO`, which `OptimiseChangedFlags()`
removes for recipients other than the player or their selected spectator.
The observer therefore replaced the server animation with ordinary locomotion
because the action state was missing. Local prediction had that state, explaining
why the controlling player's model looked correct.

## Fix

- Move those two fields to the already public `PLAYER_HERO_ACTIONS` group in
  receive, dirty evaluation, and send paths in `src/shared/game/Player.qc`.
- Mark both groups in `Juliet_Dirty()` in `src/shared/game/WeaponJuliet.qc`.
- Keep charge amount and the movement latch in the private prediction group.
  Preserve existing prediction save/rollback handling for all four fields.

Run `Tools/stiletto/build_gamecode.ps1` to build and publish all four runtime files:
`base/progs.dat`, `base/csprogs.dat`, `base/maps/ftew_framework.dat`, and
`base/maps/ftew_client.dat`. This
changes which conditional fields appear in each player update; old and new
client/server programs must not be mixed. Restart the server and reconnect clients.

## Verification

Both game-code targets compile successfully (existing unrelated warnings remain).
Two native clients on `duel_alley.bsp` exercised real primary, movement, and guard
inputs. The observer was a separate player (entity 2), not a spectator of Juliet
(entity 1). Observer CSQC dumps confirmed:

- Charge and resumed charge: charging = 1, animation 30 (`m_actCharge`).
- Dodge: charging = 0, positive recovery timer, animation 25 (`m_actChargeDodge`).
- Air charge: animation 29 (`m_actChargeAir`); landing preserves charge and holds
  animation 30 at its end time (0.233333 seconds).
- Idle, finished recovery, stored charge, and fired shot: both action fields clear,
  animation 2 (`m_actIdle`).
- Private charge amount and movement latch remain absent from the remote player.

Local test captures, runner, and assertion report are under
`worldsrc/build/juliet_remote_animation/`.

All nine state/animation assertions passed; both clients exited normally.

## Follow-up: saved launch configuration loaded an older server

The first deployment rebuilt only the two default files, and its test explicitly
selected `sv_progs progs.dat`. However, `base/fte.cfg` saves
`sv_progs maps/ftew_framework.dat`, while `sv_csqc_progname` defaults to
`csprogs.dat`. Normal startup therefore paired an older server with the new client.
The user reported `CLQW_ParseServerMessage: Illegible server message (0@238)`.
Moving the two action fields changes payload lengths when only one group is set;
matching sources alone do not establish matching loaded programs.

`Tools/stiletto/build_gamecode.ps1` now stages both successful compilations and
publishes identical copies to both runtime locations. It replaces files via a
temporary file and rename, as the existing compiler helper does, rather than
trying to overwrite a file that Windows may have mapped. An already running
server still needs to restart; replacing a file does not reload its VM.
Retested two clients without overriding either program cvar. The host log confirmed
`maps/ftew_framework.dat` + `csprogs.dat`. All nine animation assertions passed;
both processes exited normally, with no illegible-message or underread errors.
Saved-config test evidence: `worldsrc/build/juliet_remote_animation_saved_config/`.
