---
title: Juliet weapon samples bypass positional audio on stereo-buffer backends
date: 2026-10-03
tags: [juliet, audio, spatialization]
---

Juliet's charge, charged shot and full-charge cue were reported at full volume
regardless of the emitting player's distance or direction. All five runtime
weapon samples were stereo, including the normal shot and ready cue. The QC
already emits from the player with attenuation and follow flags; the sound
definitions are not global. Stereo buffers can bypass positional playback on
OpenAL implementations without forced source spatialization support.

Converted `base/sound/weapons/julietcharge_loop.wav`, `juliet_charge_max.wav`,
`julietcharge_fire.ogg`, `julietready.ogg` and `julietshot.ogg` to mono. Updated
`Tools/stiletto/build_juliet_charge_audio.py` to downmix its stereo source while
retaining 218069 frames at 32006 Hz and the cue at frame 59211. The original
`julietcharge.wav` remains stereo source material, not a runtime sample.
Backups of the other source samples are under
`worldsrc/build/juliet-positional-audio/originals/`.

Validation: ffprobe confirms one channel for every runtime sample; ffmpeg
decodes each without errors. The loop builder asserts the frame count, sample
rate, cue offset and output PCM. No QC or engine changes were needed.
Live two-client listening remains unverified. Restart the clients to clear
cached sounds before comparing near/far and left/right playback from a second
player; the owning player's own weapon should remain full volume as usual.
