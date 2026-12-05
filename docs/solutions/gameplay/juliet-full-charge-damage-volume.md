---
title: Juliet full-charge orb passes through players and deals periodic damage
date: 2026-09-18
type: fix
module: Projectile / Juliet
category: gameplay
status: implemented
tags: [quakec, projectile, juliet, damage]
---

The full-charge orb inherited actor-impact detonation and a solid collision
box. It therefore disappeared on its first victim instead of delivering damage
ticks. Only `projectile_juliet_full` now opts into `damage_volume_interval 0.2`:
one base damage per target every 0.2 seconds while its enlarged bounds overlap.

The orb uses MOVETYPE_FLY with SOLID_TRIGGER, so engine movement clips against
brushes without blocking players. Separate overlap polling catches stationary
targets; each orb keeps independent per-target cooldowns. Leaving stops damage,
and re-entry cannot bypass the cooldown. World geometry blocks overlap damage.
Owner exclusion, ordinary damage rules, team restrictions and guard remain in
the standard damage path. `ignoreHitInvulnerability` bypasses only post-hit
immunity so the usual 1.3-second window does not swallow the ticks. God mode is
still honored. Tick knockback is zero. Existing airborne boss damage scaling
still applies.

Damaging ticks refresh a three-second air-stall/dash lock on the victim. Active
stall and additive dash movement are canceled; air dash, air stall, drop dash
and Juliet's charge dodge cannot start until the timer expires. Blocked damage
does not refresh the lock. Respawning clears it.

The 75% movement speed applies **only while overlapping a live orb**, independently
of the last-damage timer. The server checks actual bounds and world occlusion
before and after movement and networks occupancy for prediction. Leaving or
removing the last overlapping orb restores speed immediately; the action lock
continues for the remaining three-second interval. Multiple overlaps do not
stack. Vagrant's stronger 30% boss slow takes precedence instead of multiplying
with this slow. Horizontal momentum is capped; vertical motion is preserved.

Full-charge collision scale grows from 2 to 3.2 (bounds +/-35.2); full-charge
particle sizes, expansion and spark spread are multiplied by 1.6. Partial shots
retain their previous impact behavior. Flight speed is 70 HU/s and lifetime
is four seconds; brushes end the orb early.

The overlap timer is removed along with the projectile. Its cleanup avoids a
nested QC virtual destructor changing the caller's class receiver. A negative
cooldown slot must be guarded in a separate condition before indexing: this
QC configuration does not short-circuit boolean expressions.

Validation: `python Tools/test_juliet_orb.py` passes 43 native assertions using
real entityDefs and the real damage path, including actual server-frame flight
through a stationary player, multiple ticks, simultaneous victims, leave/re-entry,
walk-through hull traces, world occlusion, partial-shot behavior, and fuse/timer
cleanup, lock refresh/expiry, occupancy-only speed, overlapping orbs, blocked
hits, movement gates/recovery, stronger-slow precedence and respawn cleanup.
`python Tools/test_guard_parry.py` passes 52 native assertions, and
`python Tools/test_archstiletto_combat.py` passes 46. Full
gamecode compilation and publication completed with no new compiler warnings.
Restart the game to reload code, entityDefs and particle definitions.
