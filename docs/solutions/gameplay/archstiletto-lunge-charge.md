---
title: Archstiletto lunge charge glow and aerial release
date: 2026-09-18
category: gameplay
components: [WeaponArchstiletto, StilettoMovement, HeroGuardFX]
---

The selectable Archstiletto character and inherited boss kit can charge Lunge in midair. Leaving the ground no longer cancels the charge. The grounded/airborne state at release determines power: an airborne release applies exactly half of the completed impulse, including the base speed and vertical component. Full charge is 920 HU/s on ground and 460 HU/s in air. Landing before release restores normal grounded power. Existing wall re-lunge behavior and cooldown remain unchanged.

Charge caps at 1.125 seconds. Charging state and amount now use the public PLAYER_HERO_ACTIONS update group, so remote players can see the body glow. Other lunge movement fields remain private and predicted. Pending launch value STILETTO_LUNGE_LAUNCH_AIR records an aerial charged release until shared movement consumes it.

ArchLungeFX adds a pale additive body wash, increasing from 0.06 to 0.38 opacity with charge. At full charge it smoothly pulses between 0.32 and 0.38 at 1.5 cycles per second. This replaces the original abrupt eight-cycle flicker with a slower, lower-contrast effect. The render pass preserves the original pose, material and render fields, and disappears immediately on release, death or spectator state. The dedicated lunge_charge material uses a small polygon offset: equal-depth overlays produced visible striping on the animated hunter model.

Verification:
- Tools/test_arch_lunge.py: 27 native assertions for ground/air charging, exact half impulse at tap/partial/full levels, ledge transitions, landing, vertical aim, cooldown and wall re-lunge.
- Tools/test_arch_lunge_fx.py: 8 native client assertions plus idle, half, bright-full and dim-full renderer captures under worldsrc/build/arch_lunge_fx.
- Original renderer captures were checked for increasing brightness and removal of striping. Pulse fixture timestamps now sample the smooth waveform at its maximum and minimum.
- Tools/stiletto/build_gamecode.ps1 rebuilt and published client/server/HUD/rules and FTEW aliases.
