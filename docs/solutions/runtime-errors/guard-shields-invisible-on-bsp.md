---
title: Guard shields missing on ai despite working in the FTEW zoo
date: 2026-09-14
category: runtime-errors
tags: [fte, csqc, particles, player, bsp]
---

Holding Q on `ai.bsp` sent `hero_guard 1` to the server, but the Paige shields
were absent. Replacing the engine executable was insufficient: two client
rendering issues were hidden by the original single-player FTEW zoo fixture.

The installed client, Q binding, effect cvar, model, and replicated guard state
were all correct. A CSQC core captured the hero as `ncPlayer`, with health 4
and `m_heroGuardState = 1`, but its engine `predraw` callback still referenced
`ncSurfacePropEntity::predraw`. The generic renderer bypassed player-specific
rendering, including guard effects and first-person body hiding.

`src/client/entities.qc` now explicitly binds `ncPlayer::predraw` after receiving
an `ENT_PLAYER` update. This also reasserts the correct callback across hero
changes without reconstructing the player or modifying its network state.

After fixing the callback, the scratch shield had the correct visual origin
but bounds still centered at world zero. On a BSP map this caused visibility
culling; the FTEW fixture did not expose it. `HeroGuardFX_Draw` now uses
`setorigin` for each owned shield render copy so the engine updates its bounds
and visibility information. This applies only to the effect entity; remote
player extrapolation still leaves authoritative player origins untouched.

Reproduce with `python Tools/stiletto/test_guard_fx.py --installed-map ai`.
This uses the installed `fteqw64.exe` and its normal server/client program
settings, keeps the normal WebCore HUD, switches to Vagrant through the native
hero command, and dismisses the initial VGUI desktop only inside the test
process using FTE's debugger. Real guard commands exercise sustained holds,
movement, both camera modes, and release. Screen-edge shields count too,
because nearby BSP walls can push the third-person camera close to the player.
Logs, comparisons, and results are under
`worldsrc/build/paige_plot_armor/installed/`.

Publish the rebuilt client to both `base/csprogs.dat` and
`base/maps/ftew_client.dat`. Restart existing game sessions to load it.
