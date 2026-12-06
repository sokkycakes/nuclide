---
title: "MVD replay black screen on FTEW maps"
date: 2026-09-23
type: fix
severity: high
module: "CSQC replay / FTE MVD recorder"
category: runtime-errors
affected_runtime: FTEQW-WebCore
tags: [mvd, replay, csqc, ftew]
problem_type: runtime_error
status: resolved
---

# MVD playback on FTEW maps

The original `base/demos/test00.mvd` omitted Nuclide's custom entity updates. Independently, the client renderer expected a real local player entity, but an MVD viewer has a virtual spectator slot. It skipped drawing when that entity was absent. FTEW loaded and rendered correctly with the native engine camera; the map format was not the black-screen cause.

## Changes

- `src/client/entry.qc` renders MVDs using the selected custom player's recorded eye position and angles, or FTE's native free-camera state, without local player prediction or gameplay HUD callbacks. Recorded entities still use their regular rendering callbacks; the followed body is hidden for first-person viewing.
- `src/client/cmd.qc` routes wheel weapon binds to native player tracking. Native movement/attack/jump remain available for the spectator camera. Arena entry, hero/team selection and MOTD commands are suppressed during replay.
- `base/autoexec.cfg` and `base/default_cvar.cfg` enable full recording extensions and embedded client code, and increase the recording startup cache to 8 MiB. The current client program exceeds the engine's default 512 KiB startup buffer.
- The canonical FTE WebCore worktree has recorder fixes applied by `Tools/stiletto/fix_mvd_recording.py`: reserve resend storage before the first reset record; allocate/copy resend records using the pointed-to structure size; pass `&player->userinfo`, not `player`, as deferred MVD userinfo synchronization context. The latter caused an access violation in `InfoBuf_FindKey` when a spectator joined during recording. Embedded client transfers use the standard `csprogs.dat` wire name even when `sv_csqc_progname` points to a map-specific client file; playback otherwise ignores those embedded bytes.

The engine changes are required alongside the game-code/config changes. Reapply the idempotent patch script when rebuilding a replacement engine tree:

```powershell
python Tools/stiletto/fix_mvd_recording.py --engine ../workspace/fteqw/_worktrees/webcore-cpu-renderer
```

The existing projectile-trail changes also needed their `OnRemoveEntity` declaration/implementation made available to the correct client/server builds before game-code compilation could succeed.

## Use

Restart the local game/server to load the rebuilt runtime and client code. Record a new match:

```text
mvdrecord matchname
mvdstop
playdemo demos/matchname.mvd
```

Use the mouse wheel to follow recorded players. For an explicit free camera, run `autotrack user`, then `track off`; movement keys control it. `track <player-name>` or the wheel resumes following. The map and its external resources must still be installed; an MVD embeds client code, not the entire FTEW world and assets.

## Validation and limits

`Tools/stiletto/test_mvd_playback.py` compiles an instrumented client, records actual FTEW gameplay while a live spectator joins/leaves, and replays after removing the matching local test client/cache. It checks embedded-code recovery, recorded player entities, moving tracking/free cameras, wheel reacquisition, suppressed selectors, screenshots and runtime exceptions. Production client and server programs are compiled separately without the probe. The completed run at `worldsrc/build/mvd-playback/20260923-143927/result.json` passed all 23 checks, including a zero-error comparison between the rendered tracking camera and the recorded player eye position. Captures in that directory show the rendered FTEW world. The initial native-camera-only candidate was rejected because it selected a player without following its custom entity position.

Old recordings cannot recover entity updates that were never captured. `test00.mvd` also requests its original cached client, which predates this renderer fix. Do not overwrite that cache with incompatible code or assume that replacing `base/csprogs.dat` upgrades old demos. The original demo and cache are preserved.

Replay currently uses spectator rendering without the live player's weapon/ability HUD. Local runtime installation does not publish a playtest update.

Original investigation: [2026-09-23 verification](../../verification/2026-09-23-mvd-ftew-black-screen.md).

Runtime/game-code backups are under `worldsrc/build/mvd-playback/before/`. The running user session was preserved; restart to use the installed update.

Installed executables: `fteqw64.exe`, `fteqw-world.exe`, and `fteqw-world-server.exe`. Client aliases (`base/csprogs.dat`, `base/maps/ftew_client.dat`, `base/maps/parallel_client.dat`) match; server aliases (`base/progs.dat`, `base/maps/ftew_framework.dat`, `base/maps/parallel_framework.dat`) match. Hashes are saved in `worldsrc/build/mvd-playback/installed-hashes.json`. The dedicated-server recording smoke test also passed (`dedicated-result.json`).
