---
title: Vagrant warpknife attachment and following phase charge
date: 2026-09-18
category: gameplay
components: [HeroActions, Player, Projectile, StilettoOnionFX]
---

Warpknife player impacts now attach to a player-local offset and follow that player on a 0.01-second scheduled update. Attached knives stop colliding and cannot repeatedly apply impact damage. Owner damage does not discard an attached player knife; owner/target death or removal cleans it up.

Activating an attached warpknife consumes it and starts a 1.6-second charge. The endpoint follows the target every movement step, at 1.5 times Vagrant's auxiliary melee range (currently 133.5 HU). Shared movement interpolates from the launch position toward the updated endpoint. The route ignores geometry and player collision; endpoint hull traces select a free position on the same distance ring. If an endpoint becomes obstructed, arrival falls back to the launch position. Loss of the target ends transit at the last endpoint.

Offense is locked throughout transit and for 0.8 seconds after arrival. The hero router, direct Vagrant throw path, and base weapon firing gate enforce this for melee, knife throw, and warpknife. A four-second warpknife cooldown starts at arrival and gates a fresh throw. Existing wall teleport behavior remains available. Death, spectating, and respawn clear phase state; respawn clears the old warpknife cooldown.

Transit time, recovery, launch point and moving endpoint are networked and predicted. The public transit timer drives continuous render-only onion history for remote views, using the existing dash material and six independent pose copies. Large travel steps during transit do not trigger teleport-history clearing. The effect stops emitting on arrival.

Validation:
- `python Tools/test_vagrant_warp.py`: 31 native assertions, including real projectile collision and scheduled attachment movement, target-following arrival, wall crossing in Alley, attack gates, cooldown, target death, actual owner death, spectator and respawn cleanup.
- `python Tools/test_onion_fx.py`: 18 native client assertions, including continuous warp emission and bounded independent pose history.
- `python Tools/test_archstiletto.py --check-hulls`: 53 assertions with five real clients; round rotation, late joiners, HUD state, and restored collision hulls pass.
- `python Tools/test_archstiletto_combat.py`: 46 assertions pass.
- `python Tools/test_juliet_orb.py`: 43 assertions pass when run alone. Its real-time overlap assertion was timing-sensitive under simultaneous engine test processes.
- `Tools/stiletto/build_gamecode.ps1`: client/server/HUD/rules rebuilt and published to base, including FTEW aliases.
