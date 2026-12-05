---
title: FTEW floors and walls slowly appear on joining clients
date: 2026-09-24
category: runtime-errors
tags: [engine, ftew, rendering, multiplayer]
---

## Symptom

Remote players see floors and walls gradually appear after entering an FTEW
map. The listen host sees the complete map. Having the map and its resources
already installed does not prevent the problem.

## Cause

The FTEW loader calls `Terr_Patch_Insert` for each visible triangle. The shared
terrain insertion code sets `heightmap_t::brushesedited = true`, which normally
means that runtime edits must be synchronized with joining clients.

`SV_Prespawn_Brushes` sees this flag and sends `hmcmd_prespawning` followed by
every patch. `CL_Parse_BrushEdit` handles the first message by deleting the
client's already loaded geometry, then inserts patches as they arrive. The
`PRESPAWN_BRUSHES` stage runs **after** the player is spawned. Reliable packet
size, rate and round-trip limits stretch this unnecessary geometry transfer
across gameplay. The listen host ignores these duplicate edit messages.

This is distinct from missing material/image downloads. It reproduces with
both processes sharing exactly the same local map and assets. Dedicated
servers omit visual patches during loading, so the original bug is specific
to hosting with a client-capable engine in listen-server mode.

Relevant canonical engine code:

- `engine/gl/gl_fteworld.h`: `FTEW_Load`.
- `engine/gl/gl_heightmap.c`: `Terr_Brush_Insert`, `SV_Prespawn_Brushes`,
  `CL_Parse_BrushEdit`.
- `engine/server/sv_user.c`: post-spawn `PRESPAWN_BRUSHES` stage.

## Fix

After constructing each FTEW model, clear its terrain `brushesedited` flag.
File-backed geometry is the shared baseline, not a runtime edit. This also
covers inline submodels. Later real insertions/deletions still set the flag
through the unchanged terrain editing code.

Maintained module: `Tools/stiletto/engine/gl_fteworld.h`.
Installed source: canonical
`workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/gl/gl_fteworld.h`.

The earlier [patch-cache fix](ftew-joining-client-render-freeze.md) remains
necessary for actual network edits and older recorded geometry streams.

## Verification

`Tools/stiletto/test_ftew_join_geometry.py` launches a listen host plus a
separate rendered client, records incoming message types and captures frames.
Both processes use installed assets, with no missing-map download involved.

- Original host, `neden_1.ftew`: 294 brush-edit messages during the short
  probe, with an empty world view at the final capture.
- Fixed host, **unchanged original client**, same map: zero brush-edit
  messages; the final capture shows the textured world.
- Fixed host, `duel_alley.ftew`, normal CSQC game renderer: zero brush-edit
  messages, including a disconnect/rejoin. Both client initializations and
  incoming gameplay updates completed. Alley has three models, covering
  the world plus inline models.
- Full client engine compilation and source whitespace checks passed.

Artifacts are under `worldsrc/build/ftew-join-geometry/`, including per-run
`result.json`, logs, configurations and screenshots. Native-renderer captures
in the original Neden comparison inherit a small saved viewsize; the test now
sets viewsize explicitly. Packet logging is diagnostic, not a bandwidth
benchmark. This verification does not claim a measured Internet join time.

## Local installation

The tested runtime is installed as `fteqw64.exe` and `fteqw-world.exe`.
SHA-256: `3E7CD0C0AB0A234A3C8A95C04F4554DC603E3856BC5183775C5FD045329750DF`.
Previous standard runtime retained in
`worldsrc/build/ftew-join-geometry/before-install-20260924/`.

Restart the hosting process to use the fix. Updating a joining client alone
does not stop an old host sending the clear/rebuild sequence. Existing client
engines work with the corrected host. The public updater and archives have
not been published by this change.
