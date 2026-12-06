# Duel warmup music

- Track: `base/music/mgpo_warmuploop.ogg` (5.8295 seconds, stereo 44.1 kHz).
- Client music uses replicated `mode=duel` / `arena_state=WARMUP`, independent of the WebCore selector and local player participation.
- A private engine channel loops the track. Leaving warmup starts a linear 1.2-second fade, including the initial `COUNTDOWN` transition. `cltime` makes the fade independent of server pause.
- Returning to warmup restores the loop; leaving Duel or shutting down CSQC releases the channel.
- Volume follows `musicvolume` and engine master volume without changing either preference. Sound precache validation now accepts the same gamedir-relative fallback as FTE, allowing the asset to remain under `music/`.

## Validation

`python Tools/test_duel_music.py` passed in the native client VM on `envtest` with actual Duel warmup replication. The fixture then drives controlled countdown/live/warmup/mode-exit states. It checks decoded sample levels, a full loop wrap, fade completion, no restart during live play, countdown cancellation, preserved music volume, and cleanup.

The initial WaveOut-only check missed an OpenAL regression; see the correction below. A full two-player readiness sequence and listening comparison remain manual checks.

Client compilation passed with existing unrelated warnings. Published the compiled result to both `base/csprogs.dat` and `base/maps/ftew_client.dat`; hashes match the staged build. Runtime and compiler logs are under `worldsrc/build/duel_music/` and `worldsrc/build/duel-music-compile.log`.

## OpenAL correction

The per-frame volume updates exposed an engine bug: `S_UpdateSoundCard` replaced OpenAL's queued stream write cursor with the audible playback position, causing already-queued samples to be queued again. Volume-only updates now preserve the write cursor; explicit offsets retain their existing playback-relative behavior. Fixed both maintained FTE source trees and rebuilt with `Tools/stiletto/build_engine.sh`. The exact idempotent source patch is in `Tools/stiletto/fix_openal_soundupdate.py`.

Client code now uses a named `soundupdate`, which starts a missing channel. It no longer restarts based on `getsoundtime < 0`: OpenAL can legitimately report negative offsets when the queued write cursor has wrapped before playback reaches the loop boundary.

The regression now defaults to the normal audio backend and checks playback speed against elapsed time. The old runtime failed that check. The corrected runtime passed on OpenAL (1,685 assertions), including a complete loop, fade, cancellation and cleanup. WaveOut also passed (1,673 assertions), including nonzero decoded samples. OpenAL tests avoid `getchannellevel` because it invokes the streaming decoder at a playback offset behind its queued data; sample-level checks run on WaveOut. Logs: `worldsrc/build/duel_music/openal-fixed.log` and `waveout-fixed.log`.

Installed the corrected runtime as `fteqw64.exe` and `fteqw-world.exe`, plus both client programs. The old executable is preserved at `worldsrc/build/duel_music/fteqw64-before-openal-fix.exe`. Restart the engine to activate the fix.

A direct launch probe without `-manifest` or game arguments loaded `title-menu-v2` and exited normally, so the separately reported missing-background/title errors were not reproduced. Existing menu assets and saved configurations were present and unchanged by the music tests.
