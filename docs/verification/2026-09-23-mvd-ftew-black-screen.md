# MVD / FTEW black-screen investigation — 2026-09-23

Status: investigation complete; implementation and validation are documented in [the resolution](../solutions/runtime-errors/mvd-ftew-black-screen.md). The findings below describe the original runtime and recording.

## Recording examined

`base/demos/test00.mvd` (131060 bytes), recorded 2026-09-23 18:23:09 UTC on `maps/duel_alley.ftew`.

Its initial serverdata advertises FTE1 extensions `0x0140f008` and FTE2 extensions `0x00000002`. FTE1 does **not** contain `PEXT_CSQC` (`0x40000000`). The recording itself contains the warning that the server uses CSQC but the recorder's client/protocol lacks support. Thus it did not capture the custom CSQC entity stream needed by the normal Nuclide client.

The installed `fteqw64.exe` reports `sv_demoExtensions` as an empty default, and `sv_demo_write_csqc` also empty. In the canonical engine worktree's `engine/server/sv_mvd.c:1626`, an empty value selects the limited compatibility extension set without CSQC. Value `1` selects full extensions, including CSQC (`:1640`). The source declaration now defaults to `1`, but that change is not reflected in the executable tested here: trust the runtime query and the file header, not just the source default. `base/engine.h` saying MVD_RECORDING is undefined also does not describe this running binary, which successfully recorded the file.

## Why the screen is black

`src/client/entry.qc:530` selects a seat, then resolves `player_localnum + 1` as a networked local player. If the search returns world, it continues without calling the view renderer.

In MVD playback the engine deliberately assigns a virtual spectator slot beyond the real players (`engine/client/cl_parse.c:3563`). It does not create a corresponding Nuclide player. The engine exposes the followed player separately through `player_localentnum` (`engine/client/pr_csqc.c:136`). Consequently the current live-player rendering path is not a complete MVD viewer even for future recordings with CSQC enabled. This recording additionally lacks the custom entity updates that would populate that client state in the first place.

A correct playback path should explicitly handle `isdemo() == 2`, tracked-player and free-camera views, render when there is no local player entity, and avoid predicting a replay target using live viewer input. Arena entry/hero selection also needs a replay guard: this file includes a recorded `showClassSelectionMenu` command and it opened the arena overlay during the probe.

## FTEW findings

The recorded model list preserves `maps/duel_alley.ftew`; it does not substitute a BSP filename. Runtime successfully loaded 10 meshes, 10 instances, 87 colliders and 3 models.

FTEW v1 is the external world resource described in `worldsrc/FORMAT.md`: a 96-byte header followed by materials, meshes, instances, collision and entity sections. The engine uses terrain render batches and BIH collision. An MVD references the map; it does not replace the map and its external materials/textures.

With `cl_nocsqc 1`, native playback rendered the map and sky (`mvd-native.png`). This isolates the initial black screen to the custom client path, rather than failure to recognize or draw FTEW. It is **not** a usable playback workaround: a longer probe ended with `Host_EndGame: This server requires CSQC support, but "csprogsvers/c5ecd7c.dat" wasn't loaded.` The overview-test camera in the normal client also remained black.

## Follow-up identified during investigation

Before starting a **new** server recording, explicitly set:

```
sv_demoExtensions 1
sv_demo_write_csqc 1
```

The first includes the custom protocol data; the second embeds the client program to reduce future version mismatches. These settings have not yet been validated end-to-end with a new recording and a corrected replay renderer. They cannot reconstruct missing custom entity updates in `test00.mvd` and are not a complete fix for the independent virtual-spectator rendering problem.

Then implement and verify the MVD-specific client view path, guard live arena menus during replay, and test both tracking and free camera using a new full-extension recording. Preserve live spectator ownership/prediction behavior rather than globally changing the local-player lookup back to the tracked entity.

Evidence: `worldsrc/build/mvd-investigation/` contains normal and diagnostic screenshots and console logs. `mvd_diagnostic_console.txt` records successful FTEW loading and normal CSQC startup; `mvd_native_full_console.txt` records the actual recording defaults and the later CSQC requirement failure. No original demo or map was modified.

