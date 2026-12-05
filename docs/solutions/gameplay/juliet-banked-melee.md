---
title: Juliet offloaded charge powers Psycho Knife and Psycho Blade
date: 2026-10-03
category: gameplay
tags: [juliet, melee, phantom-dust, animation]
---

Juliet's melee button spends her stored/offloaded charge. The tool button keeps
its bank/grounded-neutral quick-reload behavior. Charge still in the gun cannot
power melee; a separate ongoing gun charge pauses without losing its level.

| Stored charge | Move | Damage | Active window | Recovery |
| --- | --- | --- | --- | --- |
| Below 55% | None; retain bank | — | — | — |
| Stage 2: 55% to below 85% | Psycho Knife | 2 | 0.200–0.400 s | 0.717 s |
| Stage 3: 85% and above | Psycho Blade | 3 | 0.500–0.792 s | 1.125 s |

Blade plays at 0.8x speed, including its root travel and impact timing. Knife
eases its final 0.2 seconds of source motion over
0.25 seconds, ending at 60% speed. The shared gesture sampler keeps visual
animation and collision-hull movement synchronized.

Stage boundaries follow the existing charged projectile tiers. Damage, hit
timing and reach are initial tuning in `base/decls/def/weapons/hero_juliet_melee.def`.
Both use animated right-arm socket sweeps, with the existing guard and
impact behavior. A miss still spends the bank. Death, guard, removal or a changed
gesture cancels a pending hit. The tool cannot quick-reload through melee recovery.

Source root travel now drives the player collision hull through shared predicted
physics: about **75.89 units forward** for Knife and **115.59** for Blade, plus
the original small lateral steps. The 60 Hz source samples are interpolated
over each attack, using the existing melee timer. Movement follows aim yaw,
stops/slides against geometry and can step over ordinary stairs. The authored
travel replaces player-controlled horizontal movement during the attack; gravity
is retained. Movement, jump, crouch and sprint inputs are suppressed before the
saved-input wall-jump/air-dodge paths, and horizontal drift is cleared. Movement
returns when recovery ends or the gesture is interrupted.
Death, guard, stun, frozen/vehicle states or a changed gesture suppress travel.
There is no residual lunge velocity when the clip finishes.

`Tools/phantomdust-retarget/root_motion.py` reproduces the generated shared QC
curves from source bone 6 and the saved retarget basis/scale. `install.py` also
regenerates them when installing a new retarget. The IQM stays in-place so travel
is not applied twice. Native tests compare 30/144 Hz travel, aim rotation, wall
collision and interruption; the live two-client test also checks forward travel.

The corrected `pd_psycho_knife` and `pd_psycho_blade` clips play on Juliet's whole
skeleton, not just the torso. First person holsters the gun during the swing;
there is no new first-person weapon model or Psycho blade effect in this change.
The current charge, stored charge, attack lock and gesture use existing
prediction/network fields. No player layout fields were added.

`Tools/test_juliet_melee.py` exercises tier boundaries, acceptance/rejection,
consumption, gun-charge preservation, timing, damage, cache switching and death
cancellation in native FTE. `Tools/test_juliet_bank.py` covers existing tool
bank/reload behavior. `Tools/test_juliet_melee_remote.py` starts an isolated server
and two clients; the owner uses `+hero_melee`, and both owner and observer verify
the bank and full-body clip. Screenshots are `base/jm_observer_0.png` and `_1.png`.

Rebuild both `base/progs.dat` and `base/csprogs.dat`, plus their
`base/maps/ftew_framework.dat`, `ftew_client.dat`, `parallel_framework.dat`, and
`parallel_client.dat` copies. Restart a running game/server to load the changes.

## Slowed gesture looping fix (2026-10-04)

The shared animation update used to wrap `anim_top_time` at the source clip's
unscaled duration. At 0.4x speed, Blade therefore repeated its first 40% every
0.9 seconds instead of finishing its 2.25-second attack. Active full-body
gestures now retain elapsed real time; `MeleeGestureTime` clamps their sampled
pose. This also prevents Knife's extended eased recovery from wrapping.
The native melee test advances both attacks through `UpdatePlayerAnimation`
at 120 Hz and checks monotonic playback and the final pose. With Blade now
at 0.8x and movement-lock coverage, the suite passes 292 assertions including
the existing combat and root-motion checks.

## Animated sword and cannon hit volumes (2026-10-04)

Both moves sweep a 48-unit sword segment with 4-unit hull half-extents, starting
18 units past HandR along ArmR -> HandR, matching the world cannon muzzle.
The cannon sour segment runs from ArmR to that muzzle with 7-unit half-extents.
Sword damage stays 2/3 for Knife/Blade; cannon damage is 1 with half push.
The sword is tested first at each sample, and each target can be hit only once
per swing. Existing non-cleave behavior is retained. Walls block damage.
These are authored gameplay volumes and windows, not recovered PD hitboxes.
Knife is active over source frames 12–24; Blade over 24–38 at 0.8x speed.

The generic socket-sweep path supports optional blade length/muzzle extension
and sour-segment tip extension through entityDef keys. Zero/missing keys retain
existing socket positions. Auxiliary sweeps disable inventory custom physics
so their think actually runs while the gun remains equipped. Pose sampling uses
MeleeGestureTime, including recovery easing. Native tests cover posed sword
hits, cannon-only sour hits, outside misses, repeat-hit suppression and timed
attack execution in addition to movement/animation regressions.
