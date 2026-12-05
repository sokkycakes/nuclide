---
title: "Arena countdown sounds sent at 1/255 volume"
date: 2026-09-15
type: fix
module: "FTE server audio / Duel countdown"
problem_type: runtime_error
status: resolved
tags: [audio, duel, parallel-play, engine]
---

# Cause

`Arena_PlaySound` uses `ex_localsound` to send countdown cues only to clients in
the relevant arena. In FTE's `PF_localsound_qex`, the internal `SV_StartSound`
call passed `1` for volume. That internal function takes integer packet volume
from 0 to 255, unlike QC's normalized 0-to-1 sound API.

The client consequently received normalized volume `0.00392157` (1/255).
At normal mixer gains the cue could be effectively silent. All four shipped
countdown Ogg files were present; decoding and arena countdown transitions
were working.

# Fix

`engine/server/pr_cmds.c` now passes `255` from `PF_localsound_qex`. This retains
reliable unicast, no attenuation, no reverb and the existing recipient/dimension
handling. User volume settings still apply normally.

Apply with `Tools/stiletto/fix_localsound_volume.py` in the canonical
`workspace/fteqw/_worktrees/webcore-cpu-renderer` tree, then rebuild the normal
engine and dedicated-server runtime. No gamecode or sound asset change is needed.

# Verification

The test-only `countdown_audio_client.qc` observes real network sound events and
returns false so normal mixer playback continues. The runtime test checks full
normalized volume, zero attenuation, the intended local recipient, and nonzero
left/right mixer channels for each cue. Test volume is reduced to 2% without
saving preferences.

Commands:

```
python Tools/stiletto/build_parallel_client_probe.py --audio
python Tools/stiletto/test_parallel_runtime.py --audio
python Tools/stiletto/test_parallel_runtime.py --off --audio
```

Before the fix, all four clients received volume `0.00392157`; the full-volume
and audible-mixer assertions failed. Afterward, the normal and mini countdown
ticks and end cues arrive at volume `1` and produce nonzero mixer output in the
two-arena test. The shared Duel test with Parallel Play off also passes.
Evidence is under `worldsrc/build/countdown-audio/`.

Restart the host and clients after replacing the engine executable.
