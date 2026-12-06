---
title: Joining clients freeze while rendering FTEW maps
date: 2026-09-15
category: runtime-errors
tags: [engine, ftew, rendering, multiplayer, parallel-play]
---

## Symptom

Remote clients stop responding after joining Parallel Lab, including with
Parallel Play enabled. The listen host continues running. A headless client
does not reproduce the freeze.

Follow-up (2026-09-24): [slow geometry appearance on join](ftew-geometry-streams-after-joining.md)
fixes the loader incorrectly flagging file-backed patches as runtime edits.
The cache fix below still applies to genuine network edits and older recordings.

## Cause

FTEW uses terrain patch batches for rendering. Loading the map marks these
patches as edited, so the server sends them through its brush/patch replication
path during client sign-on. A remote client replaces its local patches with the
received versions. The listen host deliberately ignores this duplicate geometry.

`Patch_Deserialise()` received stack-allocated, uninitialized storage. It filled
the networked fields but left the local-only `tessvert` pointer and `tesssize`
dimensions untouched. `Terr_Brush_Insert()` copied that entire record and only
rebuilt the cache for patches with nonzero subdivisions. FTEW triangles use
zero subdivisions, so garbage cache metadata survived on remote clients.

The renderer interpreted the bogus pointer as a valid tessellated mesh. Large
garbage dimensions could hit the batch-capacity check indefinitely without
advancing to the next patch. Sampling a frozen client found the main thread in
`Terr_DrawTerrainModel()` / `Terr_Brush_Draw()`, called by `BE_GenModelBatches()`.
The freeze also reproduced with Parallel Play off; arena isolation was not its
cause.

## Fix

In canonical engine `engine/gl/gl_heightmap.c`:

- Initialize received patch cache pointers/dimensions to null/zero.
- Clear copied patch cache metadata on insertion, so each patch owns its own
  cache. Subdivided patches still regenerate it through `PatchInfo_Evaluate()`;
  ordinary FTEW triangles render directly from their control points.

Installer: `Tools/stiletto/fix_ftew_client_patch_cache.py`.
Original source: `worldsrc/build/ftew-client-freeze/source-before/`.

## Verification

- Client and dedicated engine builds passed.
- `test_ftew_patch_decode.py` compiles the actual decoder from the before/after
  engine sources and feeds it valid geometry in storage filled with `0xa5`.
  The old decoder retains poisoned cache data; the fixed decoder clears it
  while preserving positions, UVs, colors and subdivision settings.
- `test_lobby_reuse.py --render --parallel` explicitly selects OpenGL. Host and
  guest load two Parallel Lab matches with Parallel Play enabled, disconnect,
  swap roles and rejoin. Both remain responsive and produce screenshots in
  each match. Artifacts: `worldsrc/build/lobby-reuse/parallel-render/`.
- `test_parallel_runtime.py` now explicitly selects OpenGL and requires a fresh
  screenshot and a late responsiveness marker from each of four remote clients,
  in addition to the existing server-side arena-isolation checks. This prevents
  a headless renderer setting from silently bypassing the rendering regression.
  The rendered run passed: four responsive clients, two live arenas, isolated
  damage/scores/resets, leave/rejoin, fresh screenshots, and all five processes
  exiting normally.

Decoder evidence: `worldsrc/build/ftew-client-freeze/decode/`.
Four-client evidence: `worldsrc/build/parallel/`.

## Published build

Installed the validated engine as `fteqw64.exe` (SHA-256
`E09D27F562B8A640FE6700E80FA19D2E9A5F18C1904451800A0424800F50BA25`).
The previous executable is retained at
`worldsrc/build/ftew-client-freeze/before-publish-20260915-033143/fteqw64.exe`.
Restart running game processes to load the fix; remote machines need this
updated client executable too.
