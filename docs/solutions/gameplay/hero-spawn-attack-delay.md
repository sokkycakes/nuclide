---
title: "Hero round-start attack lock caused by idle-as-draw animations"
date: 2026-09-16
type: bugfix
module: Weapon / Hero entityDefs
category: gameplay
status: resolved
tags: [quakec, weapons, arena, entitydef]
---

Collier, Juliet and Archstiletto could not attack immediately after a round
started. Arena creates their loadouts when the round goes live, which runs
`ncWeapon::_SwitchedToCallback()` and `Draw()`. Their weapon definitions used
`act_draw 0`, but sequence zero is the viewmodel's looping idle. `Draw()` uses
the sequence duration as the shared attack/reload lock, also blocking ALT melee
and Juliet's charge input.

The native VM reproduced 3.33333 seconds for Collier/Juliet's kingcobra model
and 8.33333 seconds for Archstiletto's current skullaxe model. Vagrant's existing
draw lasts only 0.1 seconds, explaining why it did not exhibit the long delay.

Changed `act_draw` to explicit `-1` (no draw animation) in `collier_sidearm.def`,
`juliet_charge.def` and `archstiletto.def`. Their idle remains sequence zero.
This removes the accidental animation-based lock at spawn/equip without
changing shot cadence, charge recovery or melee recovery. Vagrant is unchanged.
The correction is runtime entityDef data shared by client and server; restart
host and clients to reload it. No gamecode rebuild is required.

`python Tools/test_hero_spawn_attacks.py` passes **32 native assertions** across
all four heroes, checking fresh equip and re-equip, readiness within the first
110 ms, idle behavior, immediate ALT swings (where available), Juliet charge
start/fire, and normal recovery locks. It compiles an isolated test VM and does
not replace production binaries. Before/after logs live at
`worldsrc/build/hero-spawn-attacks-before.log` and
`worldsrc/build/hero-spawn-attacks-after.log`.
