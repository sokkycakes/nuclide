---
title: "Arena round transition crashes on a stale weapon selection"
date: 2026-09-14
type: fix
module: "Player input / hero melee cleanup"
problem_type: runtime_error
status: resolved
tags: [quakec, arena, weapons, multiplayer]
---

# Symptoms

A local five-client playtest reported `NULL function from qc (inside
ncPlayer::SharedInputFrame)` following a sudden-death reaper kill. The faulting
`self` was an `NSXRInput`, not a weapon. The preceding kill stack also reported
`hero_collier_melee uncleanly removed` from `Arena_OnPlayerKilled`.

# Cause and fix

`input_cursor_entitynumber` contains a client-selected weapon edict number.
After inventory removal and respawn, a delayed selection can point to a freed
slot or a slot reused for another object. `GetWeaponEntity` rejects freed slots,
but a live XR input owned by the same player passed the ownership check.
`SharedInputFrame` then called the nonexistent virtual `IsWeapon()` method.

`src/shared/game/Player.qc` now consumes the selection before validation and
checks the weapon type flag and method availability without virtual dispatch.
It also requires current inventory membership. The previous active weapon is
validated before running its holster callback, since that reference can also be
stale. Legitimate weapon switching retains its draw and holster behavior.

The removal warning came from `HeroActions_ClearMeleeWeapon`, called by
`MakeTempSpectator` via `HeroActions_Reset`. The separate hero melee object was
removed with raw `remove()`. It now clears the player reference first, validates
ownership and weapon type, and uses `Destroy()` for normal cleanup.

# Verification

Run `python Tools/test_weapon_selection.py` from the repository root. This builds
an isolated test progs containing the real server classes and runs it in
`fteqw-world-server.exe`, without connecting to a live playtest.

Before the fix, the test reproduced the same null-function exception with
`self: entity ...(NSXRInput)`. After the fix, five simulated player owners across
40 inventory rebuilds pass stale XR, freed, foreign, non-weapon, uninitialized,
and non-inventory selection cases. Valid switching still draws and holsters;
repeated same-weapon selection does not redraw; stale old active references are
ignored; hero melee teardown is clean and repeatable.

Logs are written to `worldsrc/build/weapon_selection/`. This is a deterministic
server-VM regression, not a full five-network-client match soak test. Rebuild
and publish both client and server gamecode, then restart the playtest so both
sides use the new shared input code. No arena scoring or reaper timing changed.
