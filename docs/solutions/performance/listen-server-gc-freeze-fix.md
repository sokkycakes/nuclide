---
title: Multi-second freezes on both ends of a hosted game (temp-string GC spiral)
date: 2026-09-29
tags: [performance, engine, qclib, networking, gameplay]
status: fixed-pending-playtest
---

## Symptom

Hosting a listen server, the game froze for up to several seconds at a time on
the host and the joined player simultaneously, getting worse the longer the
map ran. FTE's main loop runs SV_Frame and CL_Frame in one thread, so any stall
on the host stops snapshots to the guest: a network fault cannot freeze the
host's own camera, this could.

## Cause

`qclib/initlib.c: PR_AllocTempStringLen()`. When the temp-string table filled
while the threaded collector was still running, the main thread blocked in
`COM_WorkerPartialSync()` and then grew the table unconditionally
(`max*2+1024`). Collection time is linear in table size (~35 ms per million
entries measured; see temporary-string-gc-frame-hitches.md), so each wait
doubled the next one: 12 ms -> 34 ms -> 148 ms -> ... -> seconds.

The collector job was queued on `WG_LOADER`, behind model/texture loads, bot
`Route_Calculate` jobs and streamed world geometry, which is how the table
could fill before the collection even started.

Allocation pressure came from `WebCoreArenaUI_Publish()` (JSON + hero
entityDef lookups every rendered frame), `WebCoreHud_Draw()` (a dozen
`cvar_set(ftos())` per frame), `EntityDef_GetKeyValue()` re-tokenizing whole
defs (one temp string per `argv()`), and bots calling `GetDefString` every AI
tick.

## Fix

Engine (`workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/qclib/initlib.c`,
backup `initlib.c.before-gc-fix-20260929`):
- after waiting for an in-flight collection, grow the table only if it is
  still full;
- run the collector on its own thread (`Sys_CreateThread("qcgc")`), falling
  back to the loader queue only if thread creation fails; joined when consumed.

Game code (backups in `worldsrc/build/gc-fix-backups-20260929/`):
- `src/shared/system/entityDef.qc`: class|key -> value hash cache (hits and
  misses), invalidated whenever a def file is read;
- `src/client/webcore_arena.qc`: snapshot publish throttled to 20 Hz
  (`WebCoreArenaUI_PublishNow` for the immediate path);
- `base/src/hud/hud.qc`: HUD cvar publishing throttled to 30 Hz;
- `src/botlib/StilettoBot.qc` + `Bot.h`: hero tool kind cached per class.

## Installed

- `nuclide/fteqw64.exe` (llvm-mingw 20250924 build of the patched worktree);
  previous binary kept as `fteqw64-before-gcfix-20260929.exe`.
- `base/csprogs.dat`, `base/progs.dat`, `base/hud.dat` and the
  `base/maps/{ftew,parallel}_{client,framework}.dat` copies; previous files
  kept as `*.bak-gcfix-20260929`. Rules modules do not include the changed
  code and were left alone.

## Verification

- Windows client and Linux dedicated builds compile; all 13 progs compile
  without warnings in the touched files.
- Linux dedicated server ran the duel map with the new progs for 2 minutes
  with flat memory. (Adding bots to that headless harness segfaults in
  `getsurfacenearpoint` with or without the threaded collector; pre-existing,
  unrelated.)
- Playtest still needed: host a match for 10+ minutes; the freezes should be
  gone and `fteqw64.exe` memory should stay flat. `fteqw-hitch-profile.exe`
  is still the old engine; rebuild it with `Tools/stiletto/build_hitch_profiler.py`
  if a new capture is wanted.

## Rollback

Copy `fteqw64-before-gcfix-20260929.exe` over `fteqw64.exe` and the
`*.bak-gcfix-20260929` files over their originals.
