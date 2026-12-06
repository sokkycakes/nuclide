---
title: Guard cuts off a fired Juliet charge-shot sound
date: 2026-09-14
category: runtime-errors
tags: [guard, juliet, audio, quakec]
---

Juliet's charging loop and fired shot both use `CHAN_WEAPON`. The server's
`HeroActions_SetGuardHeld` previously stopped that channel on every new guard
press, even when `m_julietCharging` was already false because the shot had fired.

The guard transition now stops the channel only while actually storing an
active charge, before clearing `m_julietCharging`. Already-fired weapon sounds
can finish. Guard still preserves the stored charge level, clears charging and
the movement latch, and does not refill guard HP. Held-input refreshes do not
re-run the initial guard transition.

Compile `base/src/server/progs.src` and publish to `base/progs.dat` and
`base/maps/ftew_framework.dat`. No engine or client change is needed.

`python Tools/stiletto/test_guard_shot_audio.py` uses the installed engine and
native mixer diagnostics (`s_show 2`) to check that a shot is still playing
after guard, while a charging loop is stopped when guard stores it. This test
requires an available audio output device and runs at low volume, with automatic
configuration saving disabled. Output is under
`worldsrc/build/paige_plot_armor/shot_audio/`.

Validation: the installed-engine test passed both native mixer checks on ai: the fired charge shot continues across guard, and guard still stops an active charging loop. Both server programs are published.
