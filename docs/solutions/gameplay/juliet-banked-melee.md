---
title: Juliet melee and stored charge tiers
date: 2026-10-03
category: gameplay
tags: [juliet, melee, phantom-dust, animation]
---

Juliet can always use melee when free to attack. An accepted swing spends
the offloaded bank, even on a miss. Gun charge pauses and keeps its level.
The tool button still banks charge or quick-reloads from grounded neutral.

| Stored charge | Move | Damage | Active window | Recovery | Sweep length |
| --- | --- | --- | --- | --- | --- |
| Below 25% | Cannon Strike | 1 | 0.167–0.250 s | 0.600 s | 18 |
| 25% to below 55% | Extended Cannon Strike | 1 | 0.167–0.317 s | 0.600 s | 36 |
| 55% to below 85% | Psycho Knife | 2 | 0.200–0.400 s | 0.717 s | 48 |
| 85% and above | Psycho Blade | 3 | 0.500–0.792 s | 1.125 s | 64 |

Cannon Strike uses Clazy's right-hand attack (`Attack_Hand_1R`) at double
speed. The sweep starts at HandR and extends along the forearm. Movement
remains available. Knife and Blade begin at the cannon muzzle and use their
own root movement. Each move has fixed damage with no charge multiplier.

Juliet's `damus.animgraph` uses movement-facing locomotion, independent aim,
upper-body Cannon Strike, charge and guard, and additive hit and landing reactions. The
replicated gesture selects the attack after the bank is spent. Both Cannon Strike ranges
use the Waist subtree in AnimGraph and FTE. Psycho Knife and Psycho Blade
replace the full pose, including hips and legs, on the socket and travel clock.
Juliet descends using the last part of her own jump and holds the final
pose until landing. The Vagrant fall loop is unused.
To append the shared clips to a fresh native IQM, run
`python3 Tools/retarget_iqm.py --profile damus --src base/models/player/clazy_runner.iqm --dst base/models/player/damus.iqm --out base/models/player/damus.iqm --verify`.
The profile rotates the bind reference by 90 degrees to align the two rigs.
Use a fresh native export when changing the retarget settings because the
tool skips existing clip names. The original 38 sequences keep their indices.

The graph's `ag_*` clips share a pelvis orientation. Hip rotation is baked
into Waist and LegC so swapping the upper body preserves the charge pose
while the feet follow locomotion. Crouch walking is blended before foot
placement. The slide raises the right shoulder to clear the longer cannon.
Cannon Strike fades back to locomotion after the active window, before the
source clip's second weight shift. Its gameplay recovery stays at 0.6 s.

Run `python3 Tools/test_juliet_retarget.py` to check graph bindings, layer
alignment, limb directions against the Clazy source and ground contacts.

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

The original `pd_psycho_knife` and `pd_psycho_blade` sequences still drive
socket traces and root travel. First person holsters the gun during the swing.
The current charge, stored charge, attack lock and gesture use existing
prediction/network fields. No player layout fields were added.

`Tools/test_juliet_melee.py` exercises tier boundaries, acceptance/rejection,
consumption, gun-charge preservation, timing, damage, cache switching and death
cancellation in native FTE. `Tools/test_juliet_bank.py` covers existing tool
bank/reload behavior. `Tools/test_juliet_melee_remote.py` starts an isolated server
and two clients; the owner uses `+hero_melee`, and both owner and observer verify
the bank and full-body Psycho clip. Screenshots are `base/jm_observer_0.png` and `_1.png`.

Rebuild both `base/progs.dat` and `base/csprogs.dat`, plus their
`base/maps/ftew_framework.dat`, `ftew_client.dat`, `parallel_framework.dat`, and
`parallel_client.dat` copies. Restart a running game/server to load the changes.

## Slowed gesture looping fix (2026-10-04)

The shared animation update used to wrap `anim_top_time` at the source clip's
unscaled duration. At 0.4x speed, Blade therefore repeated its first 40% every
0.9 seconds instead of finishing its 2.25-second attack. Active timed
gestures now retain elapsed real time; `MeleeGestureTime` clamps their sampled
pose. This also prevents Knife's extended eased recovery from wrapping.
The native melee test advances both attacks through `UpdatePlayerAnimation`
at 120 Hz and checks monotonic playback and the final pose. With Blade now
at 0.8x and movement-lock coverage, the suite passes 292 assertions including
the existing combat and root-motion checks.

## Animated sword and cannon hit volumes (2026-10-04)

Knife and Blade sweep 48- and 64-unit sword segments respectively with 4-unit hull half-extents, starting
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
