# In-match music

- Playlist: every `.ogg`/`.wav` in `base/music/arena/`, any file names, name order. One playlist for all maps.
- Modes: Duel, Freeze Tag and Archstiletto (`arena_state`). The Duel warmup loop is unchanged and fades out as before.
- Flow: silent through warmup and the first countdown; the track fades in (0.5 s) when the first round goes `LIVE`, keeps playing through `ROUND END`, round countdowns and `SUDDEN DEATH`, and fades out (2 s) at `MATCH END`. A rematch countdown stays silent until the fight.
- Track choice: the arena director bumps a per-match serial at the first `LIVE` and publishes it as `arena_music` (ahead of `arena_state`); clients play `serial % tracks`, so everyone in a match, including Parallel Play spectators, hears the same track. The first serial of a map is random.
- Looping: one track loops for the whole match on a private channel (`SOUNDFLAG_FORCELOOP`), mixed by `musicvolume` like the warmup loop. Client code is `src/client/music.qc` (`Music_MatchUpdate`).
- A renamed `soundupdate` keeps the old channel offset, so a different track always starts on a fresh emitter.

## Loop points (engine)

`Tools/stiletto/fix_ogg_loop_points.py` patches `engine/client/snd_ov.c` in both maintained FTE trees (originals kept as `snd_ov.c.before-loop-points-20260929`). The decoder reads `LOOPSTART` with `LOOPLENGTH` or `LOOPEND` (underscored spellings too) from Vorbis comments, in source frames. It sets `sfx->loopstart` and ends the stream at the loop end, so both mixers resume from the loop start. Tagged files loop however they are played, like WAV cue loops.

Built with the MSYS2 toolchain as `fteqw-looppoints-test.exe` (includes the 2026-09-29 GC fix source). Not installed over `fteqw64.exe`, which is the llvm-mingw GC-fix build awaiting its playtest. Without the patched engine, tagged files loop whole-file.

## Validation

- `python Tools/test_match_music.py`: native client VM, actual Duel warmup replication, then driven states with generated 3 s/4 s tones. Folder scan ignores non-audio files, serial picks the track, position advances at normal speed and wraps on time, full volume through round end/countdown/sudden death, match-end fade, silent rematch countdown, next serial's track, mode exit and cleanup. Passed on OpenAL (3,519 assertions) and WaveOut (2,971) with the installed engine, and on the loop-point engine.
- `python Tools/test_match_music.py --loop-points --engine fteqw-looppoints-test.exe`: 1 s intro, 2 s tagged loop, 1 s tail. Intro plays once, the loop repeats on time over six passes, the tail never plays. Passed on OpenAL and WaveOut. These are playback-clock checks; sample-level continuity was not captured.
- Real server state: a bot Duel on `duel_terraces_counter` went `WARMUP` > `COUNTDOWN` > `LIVE`; the server published serial 15 with the state and the client started track `15 % 3`.
- `python Tools/test_duel_music.py` still passes on both engines.
- Game code rebuilt and published locally with `Tools/stiletto/build_gamecode.ps1`. Nothing was uploaded to the playtest server.

## Menu low-pass (added later the same day)

- While any engine menu is open (pause, settings, the arena selector; not the console) the warmup loop and the match track are muffled. `Music_MenuOpen()` in `src/client/music.qc` follows CSQC focus and sets `SOUNDFLAG_LOWPASS` (16384) on the per-frame `soundupdate`.
- Engine: `Tools/stiletto/fix_sound_lowpass.py` adds channel flag `CF_CLI_LOWPASS` to both FTE trees (originals kept as `*.before-lowpass-20260929`). Toggling it on a playing channel glides over `snd_lowpass_time` (0.35 s); a sound started with it begins muffled. Cutoff is `snd_lowpass_cutoff` (700 Hz).
  - Software mixer (DirectSound, WASAPI, XAudio2, WaveOut): two-pole Butterworth whose cutoff sweeps on a log scale. The channel is painted alone, filtered, then rejoined with the mix. `S_UpdateSoundCard` rebuilds a channel on every update, so the glide and filter memory are carried across it.
  - OpenAL: EFX direct low-pass filter. EFX only offers a shelf around 5 kHz, so it is set to what the two-pole filter passes at 5 kHz; it sounds duller rather than identical.
- The engine was installed as `fteqw64.exe` and `fteqw-world.exe` (MSYS2 build of the patched worktree, including loop points and the GC-fix source). Previous binaries: `fteqw64-before-music-20260929.exe` (the llvm-mingw GC-fix build) and `fteqw-world-before-music-20260929.exe`.

### Validation

- `python Tools/test_match_music.py --muffle` records the software mixer through the engine's raw capture device and measures 300 Hz and 5 kHz tones. Menu open: high tone at about 2% of its clear level, low tone unchanged; both return when the menu closes. Six consecutive passes across default, WaveOut and no real device; the same test fails on the previous engine.
- The capture must be started from a script after the map loads: gamecode may not start one, and one started before the first frames crashes (also on the previous engine). The test sets `snd_inactive 1`, because the engine mutes sound when its window loses focus and that produced silent recordings.
- Real menu: in a bot Duel, `togglemenu` set the flag for the whole time the pause menu was open and `webcore_closemenu` cleared it; the arena selector at warmup also counts.
- Not measured: the OpenAL EFX path. It reported no errors on this machine's OpenAL (Creative router), but its output cannot be captured by this test.

## Continuous play and resume (added later the same day)

- This replaces the earlier flow: the track no longer fades at `MATCH END` and the rematch countdown is no longer silent. It plays through `LIVE`, `ROUND END`, `SUDDEN DEATH`, `MATCH END` and any countdown that follows them.
- Only `WARMUP` (or leaving the arena modes) fades it out. When the fade ends the client stores the playback position (`g_matchMusicResume`) and stops the channel; the countdown out of warmup stays silent, and the next `LIVE` restarts the same track at that position with the usual fade in.
- The start offset is passed only on the `soundupdate` that creates the channel; on a playing channel it would seek every frame. Positions past 600 s restart from the top, because the engine converts the offset to a 32 bit sample position.
- The server's `arena_music` serial now only picks the first track after a map load. The track changes on the next map load.
- `python Tools/test_match_music.py` was updated for this flow and passed on OpenAL (6,037 assertions) and WaveOut (5,068): one track through match end and the rematch, fade at warmup, stored position about 2.0 s into the four second fixture, resume from that position rather than the top.
- Only the client program changed; it was published to `base/csprogs.dat`, `base/maps/ftew_client.dat` and `base/maps/parallel_client.dat`.

## Random track after every warmup (added later the same day)

- This replaces resuming. Warmup fades the track out and stops it; the first `LIVE` out of warmup starts a random track from the top. Play is still uninterrupted through round ends, sudden death, match end and rematches, where no new track is picked.
- The arena director now publishes a random `arena_music` serial (0 to 32767) at each match's first `LIVE`, instead of a counter. Clients still play `serial % tracks` over the name-sorted folder, so everyone in a match starting from silence gets the same track. A client never repeats the track it played last; it takes the next one instead.
- `python Tools/test_match_music.py` was updated and passed on OpenAL (5,876 assertions) and WaveOut (4,987).
- Game code rebuilt and published locally with `Tools/stiletto/build_gamecode.ps1`.
