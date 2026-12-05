---
title: Archstiletto delayed capture objective
date: 2026-10-03
category: gameplay
status: verified
---

# Archstiletto capture zone

The old challenger survival timeout is replaced by a point unlocking 80 seconds
after FIGHT. Boss or challengers win by holding it uncontested for 5 seconds.
Eliminating the opposing side still wins. Contested progress pauses; an empty
point or a change of capturing side resets it. Multiple challengers do not speed
up capture. Only living competitors standing on the platform count.

`arch_captureUnlock` (80) and `arch_captureTime` (5) tune those durations.
The director's timed sudden-death transition is disabled for this mode.

On arch_alley the floor center is `16 48 -368`, under the boss start. The square
is 224 units wide, with a 96-unit-high pale-yellow checkerboard hologram fading
to zero opacity upward. Locked opacity is reduced. Geometry is unchanged.
Other maps can provide a persistent entity with targetname `arch_capture_point`
at floor level; otherwise the rule uses the boss spawn minus 40 Z.

Rules: `base/src/rules/archstiletto.qc`. Rendering: `src/client/arch_capture.qc`.
HUD fields pass through `src/client/webcore_arena.qc` to `base/data/web/hud/app.js`.
Countdown, capturing side/progress, and contested state replace the old time-left
label. Client render bounds and server occupancy bounds must stay aligned.

## Verification

- `python Tools/stiletto/test_arch_capture.py`: 24 native FTE assertions with two
  real arena bots, including placement, unlock, duration, contest, leaving,
  vertical exclusion, both winners, elimination, HUD state, and round reset.
- `python Tools/stiletto/test_arch_capture_preview.py`: renders locked and active
  states on the real map. The active visual uses a test-only serverkey override;
  actual server capture behavior is tested separately above.
- Rebuild `base/progs/archstiletto.dat` separately from the framework. Client
  rebuilds must refresh `base/csprogs.dat`, `base/maps/ftew_client.dat`, and
  `base/maps/parallel_client.dat`.
