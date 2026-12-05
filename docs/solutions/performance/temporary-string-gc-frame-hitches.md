---
title: Local gameplay frame hitches from QuakeC temporary-string GC waits
date: 2026-09-18
tags: [performance, engine, gameplay, profiling]
status: diagnosed
---

## Finding

The main game thread can exhaust the QuakeC temporary-string table while its
background garbage collection is still running. `PR_AllocTempStringLen()` then
waits in `COM_WorkerPartialSync()` until that collection finishes. A trivial
`argv()` call consequently blocks drawing or incoming entity updates for tens
to hundreds of milliseconds.

This is measured, not inferred solely from source inspection. In a 144 FPS
local reproduction on `duel_terraces_counter.ftew`, with per-frame log writing
disabled, the allocator trace and buffered frame capture agree:

| Capture time | Temporary-string capacity | GC wait | Complete frame |
| --- | ---: | ---: | ---: |
| 12.897 s | 523,264 | 11.368 ms | 19.245 ms |
| 20.880 s | 1,047,552 | 45.318 ms | 59.124 ms |
| 35.520 s | 2,096,128 | 69.219 ms | 79.642 ms |

The final row occurred with the WebCore HUD disabled. A longer Alley capture
hit a 148.506 ms GC wait at capacity 4,193,280, producing a 162.567 ms frame.
The normal frame average was approximately 6.95 ms. Average FPS therefore
conceals these occasional stalls.

## Controlled workaround test

Setting `pr_gc_threaded 0` before loading the map removed the blocking collector
waits in the matching Terraces reproduction. Across 6,046 measured frames
(approximately 42 seconds), the maximum was 12.626 ms with the HUD enabled and
14.553 ms with it disabled; no frames exceeded 16 ms. The threaded baseline
had maxima of 59.124 and 79.642 ms respectively. Evidence is under
`worldsrc/build/frame-hitches/gc-synchronous-control/`.

This is a tested temporary workaround, not a durable optimization: collection
now runs synchronously and still has a cost. Set the cvar before map/VM creation
(reload the map after changing it). This test did not save the setting to the
user's configuration. Longer sessions and other player counts are not covered
by the short control test.

## Allocation pressure

`src/shared/system/entityDef.qc: EntityDef_GetKeyValue()` searches declarations,
re-tokenizes their bodies and inheritance chains, and calls `argv()` repeatedly.
Its cache holds only the last class/key pair. `src/shared/system/Dict.qc:
ncDict::GetString()` similarly tokenizes and searches on every lookup.

The client function profile attributed 2.306 seconds of self time and
168,237,761 VM operations to `EntityDef_GetKeyValue()` in the initial profile
interval (which includes initialization). Its callers include movement,
animation, weapon, and arena UI code. `WebCoreArenaUI_Publish()` rebuilds hero
metadata JSON before comparing it with the previous snapshot, even during
gameplay; unchanged output does not avoid the lookup/allocation work.

The slow-call trace caught `argv()` in both `EntityDef_GetKeyValue()` and
`ncDict::GetString()`. These calls can appear under different broad profiler
labels: client drawing when run from `CSQC_UpdateView`, and server/input when
run from packet processing. They are not evidence of expensive GPU rendering.

The engine path is the canonical worktree's
`engine/qclib/initlib.c: PR_AllocTempStringLen()` (full table wait),
`PR_RunGC()` (collection scheduling), and `PR_QCGC_Sweep()` (string reclamation).
The allocator also expands the table after its wait without first checking
whether collection has made sufficient room. A fix should address allocation
pressure and GC behavior rather than lowering map detail or HUD resolution.

## Capture procedure and evidence

- `Tools/stiletto/build_hitch_profiler.py` builds a separate diagnostic executable
  from the canonical engine sources, restoring temporary source edits in a
  `finally` block.
- `Tools/stiletto/profile_frame_hitches.py` drives a local duel warmup with a
  selected Vagrant, movement and attacks, followed by a HUD-disabled phase.
  It disables automatic config saving and runs at 1280x720, capped at 144 FPS.
- `Tools/stiletto/analyze_hitch_frames.py` summarizes the buffered CSV.
- `worldsrc/build/frame-hitches/gc-wait/` contains the Terraces CSV, slow-call
  trace, and `buffered-summary.json` supporting the table above.
- `worldsrc/build/frame-hitches/gc-long/` contains the longer Alley capture.
- `buffered-detail/` independently recorded a 167.732 ms frame, 167.006 ms
  inside client drawing, with the HUD disabled; this preceded allocator tracing.
- `qc-profile/` contains the function profile. Printing the full function dump
  caused its own multi-second pause; exclude those dump frames from gameplay
  conclusions.

Buffered captures use `host_speeds 2` in the diagnostic executable and existing
`r_speeds 2` counters. Samples are retained in memory and written only after a
capture interval. Slow-call tracing writes only on slow calls. Stage timings
are elapsed wall time; nested counters must not be added together. The first
sample of each interval and gaps between intervals are excluded. No GPU fence
is introduced (`r_speeds > 2` would introduce one in this engine).

Initial setup experiments with a legacy picker, old BSP map, or a failed local
server are not representative. The later FTEW captures visually verified a
spawned hero and closed menus. This investigation reproduces local warmup
movement/attacks, not a live match against another human. It establishes the
stall mechanism, but does not identify a single historical commit that first
made it perceptible. No normal game executable, gamecode, or publishing payload
was replaced as a fix.
