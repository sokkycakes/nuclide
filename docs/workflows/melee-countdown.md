---
title: Melee countdown motion in the WebCore HUD
date: 2026-10-06
type: workflow
tags: [hud, webcore, animation]
---

The centered arena countdown uses the Groove Gauge's outlined Helvetica Neue
Black Condensed Oblique number, animated with the original scale curves from
Super Smash Bros. Melee US 1.02. The five clips come from `IfAll.dat`'s `tdsce`
model and run at 60 frames per second, ending at frame 59.

Each digit pulses during frames 0–5 and then holds. Later digits have larger
authored scale values. The clips contain X/Y scale, constant vertical placement,
and digit visibility tracks; there are no rotation or opacity tracks. The HUD
uses the original scale curves and preserves its centered position and font.
Scale is normalized to the settled five, which retains the original Groove
Gauge number size. The terminal frame-59 keys are retained as authored.

`Tools/stiletto/import_melee_countdown.py` reads either a GameCube ISO filesystem
or an extracted DAT archive, selects the visible digit in each clip, and writes
`base/data/web/hud/countdown-data.js`. Its decoder follows HSD's packed
little-endian constant/linear animation streams inside the big-endian archive.

```powershell
python Tools/stiletto/import_melee_countdown.py --iso "D:\Games\Super Smash Bros. Melee (USA) (En,Ja) (v1.02).iso"
# Or, using an already extracted archive:
python Tools/stiletto/import_melee_countdown.py --dat worldsrc/build/countdown-melee/IfAll.dat
```

Source archive SHA-256:
`5b87322971fd5ede188da0b1b47a2691c2c7ad3517bc95012419c753a84b236c`.
The runtime asset contains scale keys; the DAT archive stays in the build folder.

The arena director publishes `arena_countdown_step`, carried through the
client's `getarena` snapshot as `countdownStep`. The HUD fits the original clip
to each server tick, including the half-second inter-round countdown. It starts
at the first drawable frame, restarts only when the number changes, clears at
zero, and caches the settled pose. Spectator views use the same animation.

Original source references:

- [iftime.c](https://github.com/doldecomp/melee/blob/master/src/melee/if/iftime.c):
  `ifTime_LoadModels`, `ifTime_GetCountdownSeconds`, `ifTime_UpdateCountdown`.
- [lb_00B0.c](https://github.com/doldecomp/melee/blob/master/src/melee/lb/lb_00B0.c):
  `lb_8000C0E8` selects the joint/material/shape animation clip.
- [fobj.c](https://github.com/doldecomp/melee/blob/master/src/sysdolphin/baselib/fobj.c):
  packed value/frame decoding and constant/linear interpolation.
- [aobj.c](https://github.com/doldecomp/melee/blob/master/src/sysdolphin/baselib/aobj.c):
  frame-zero restart and animation playback.

Verification evidence is in `worldsrc/build/countdown-melee/`: 1,200 extracted
frame values match the original C interpreter, and the native WebCore renderer
matches all 300 X/Y poses. Native rendering checks cover pulse/settle, increasing
size, repeated snapshots, clearing, unclipped retained/full rendering parity,
half-second playback, idle caching, resizing and HUD restoration. The animated
preview is `melee-countdown-preview.gif`.

A real native Duel additionally verifies five one-second ticks, three
half-second inter-round ticks, the complete client snapshot, clearing at LIVE,
and absence of numeric centerprints. Its log is `runtime.log` and screenshot
is `base/melee-countdown-runtime.png`. Local gamecode has been rebuilt, with
matching server/client launch aliases.
