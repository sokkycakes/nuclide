# Vagrant — Knife Thrower

The Vagrant is a close-quarters skirmisher who throws knives, melees with blade swings,
and teleports via the **warpknife**.

## Viewmodel

Vagrant uses CSO's Cold Steel Knife at `base/models/v_coldsteel.mdl` for
the held weapon and ALT melee. The source is the female default knife,
`D:/Games/CSOnline Extracted/dstrike/models/v_knife_w.mdl`.
`Tools/stiletto/build_vagrant_coldsteel.py` embeds its external hand texture,
preserves the eight source clips, and adds a grenade throw and steady ready idle.
The original framing points the blade downward and clears the center; this
asset uses no additional lowering by default (`--lower` optionally adjusts it).

Ready idle is sequence 9 (`idle_ready`), holding the initial grip without the
long source idle motion. Regular melee uses the full `midslash1`/`midslash2`
clips (6/7); source `slash1`/`slash2` have only two frames. A damaging backstab
uses `stab` (4), selected after the hit trace so the base slash cannot overwrite
it. Blocked hits and misses keep their slash. Damage and cooldowns are unchanged.

Equip skips draw (3) for immediate round-start attacks. Primary uses appended
`throw` (8), retargeted from `dstrike/models/v_hegrenade.mdl` and mirrored to the
right knife hand. The knife disappears after release until the existing
two-second rearm ends. The projectile still launches immediately; the animation
does not add a gameplay windup.

The server starts the animation only when a projectile is launched and replicates
the weapon frame/timer. The client avoids the generic melee prediction path so
held/rejected primary input cannot restart the throw. ALT can interrupt it with
the original slash clips. Restart the game to load the updated model and weapon
definitions and rebuilt local gamecode. Melee callback/header edits require
rebuilding the server/client programs and their launch aliases.

To regenerate the model (Python with NumPy):

```powershell
python Tools/stiletto/build_vagrant_coldsteel.py "D:/Games/CSOnline Extracted/dstrike/models/v_knife_w.mdl" "D:/Games/CSOnline Extracted/dstrike/models/v_hegrenade.mdl" --textures "D:/Games/CSOnline Extracted/dstrike/models/texture"
```

## Controls

| Input | Action |
|-------|--------|
| **M1** | Throw knife projectile (arc physics, 1 shot, 2s reload) |
| **Q**  | Melee swing (89u, 2 HP, 1 s) + bullet cut + backstab; unarmed 44u, 1 HP, 0.8 s while the knife is thrown |
| **M2** | Warpknife: throw / teleport / hold-to-pickup (1.5s) |
| **R**  | — (no function) |

### One knife (shared resource)

Vagrant has one knife (sokky, 2027-01-01; melee tweaks 2027-01-02).

| Action | Damage | Reach | Cooldown |
|--------|--------|-------|----------|
| Primary throw | 3 | projectile | knife away **2 s** (`vagrant_knifeCooldown`) |
| Warpknife throw | 1 | projectile | knife away **2 s**, and while the warpknife is out |
| Melee with the knife | **2** (`vagrant_meleeDamage`) | 89u (def `melee_range`) | **1 s** (`vagrant_meleeCooldown`) |
| Backstab (knife only) | lethal | 89u | **2 s** |
| Unarmed melee (knife away) | **1** (`vagrant_unarmedDamage`) | **44u** (`vagrant_unarmedRange`) | **0.8 s** (`vagrant_unarmedCooldown`) |

- While the knife is away, neither throw can start. The melee still works,
  as the unarmed hit, which can't backstab.
- A melee's cooldown also holds off both throws (one resource).
- The knife is in hand again when the primary throw's 2 s rearm ends, or
  when Vagrant warps to the warpknife (teleport or phase charge), picks it
  up or it despawns. After a warp the melee is armed at once, but the
  throws still wait out the 2 s from the warpknife throw.
- `vagrant_oneKnifeOut 0`: a warpknife that is out no longer keeps the
  knife away past the 2 s.
- Warping, the phase charge, and the wall cling kick and dash are not knife
  uses.
- The HUD's grey knife counter and timer show the wait until a throw is
  possible (the longer of the melee cooldown and the knife being away).
- Unarmed still cuts bullets and still plays the knife slash on the
  viewmodel.

## Backstab

Hitting an enemy from **behind** with Q instantly sets their health to **0**,
bypassing HP and any future armor/barrier system.

Detection: the target's yaw angle is compared to the direction from target to
attacker. If the difference exceeds **120°** (the attacker is behind the target),
it is a backstab.

## Warpknife

- **Throw**: press M2. Spawns a sticky projectile that embeds in surfaces.
- **Damage**: **1 HP** on a hit (`damage_vagrant_warpknife`), against the normal
  throw's 3, so a throw plus a warpknife no longer kills a 6 HP ArchStiletto.
- **Teleport**: press M2 again while the knife is stuck. Teleports you to it.
- **Pick up**: hold M2 within **32 units** of the stuck knife for **1.5 seconds**.
- **Despawn**: the knife vanishes if you take damage after throwing it.

### Cooldown

Scaled by teleport distance:

| Distance | Cooldown |
|----------|----------|
| 0–512 units | **1s** (close reposition) |
| 512–2000 units | ramps 1s → **10s** |
| ≥2000 units | **10s** (max) |

### Wall Cling (vertical surfaces)

Teleporting to a knife on a wall puts you in a Smash-style **wall cling**
for **2.5 seconds**: flush against the wall with no drift, free to look
around. After 2.5s you drop into the normal wall slide. The right click
that warped you there never counts: the dash needs a new right click. There is no stun:
jump and right click work at once, but each starts a **0.6s windup** on the
wall before the kick or dash fires (the cling lasts until it does). Crouch
during the windup lets go without the action.

- **Jump**: wall kick, stronger than a normal wall jump (340 out / 300 up
  against 260 / 240). It follows your look direction but never goes into
  the wall.
- **Right click (hero tool)**: linear dash along your look vector at
  900u/s for 0.22s with no gravity, then 560u/s carried on. Aimed into the
  wall it slides along the wall instead. Dashing along the wall carries
  that speed into the wall cling along it. It does not throw a new warpknife.
- **Crouch**: let go into the crouch wall slide (a second tap within 0.3s
  is the wall drop).

Code: `src/shared/physics/stiletto_wallrun.qc` (shared, predicted). Test:
`Tools/tests/wall_moves.qc`.

### Long-Range Freeze

Teleports of **≥512 units** also apply a **1.3-second freeze** (`VFL_FROZEN`):
no movement, no gravity, then auto-release. Warps onto a wall skip the
freeze; the cling windup is the cost there.

## Normal Knife Throw

- 1 round clip, 2-second reload
- Projectile: MOVETYPE_TOSS, gravity 1.0, velocity 1100, modelscale 5
- During the 2s reload: throw and warpknife throw are blocked; melee is the unarmed hit (see One knife above)

## Melee

- 89 unit range (75% of Collier's 118) with the knife, 44 unarmed
- 2 damage with the knife, 1 unarmed (see One knife above)
- Simple forward traceline (no hull trace, no cleave)
- Can cut projectiles (`can_cut`) with a 1.75s deflect cooldown
- Full clip/ammo/reserve integration

## Projectile Definitions

### `projectile_vagrant_throwknife` (normal throw)
- Standalone (not inherited from `projectile_nail`)
- Damage 3 (`damage_vagrant_throw`)
- Sticky: no — passes through/impacts normally
- Same gravity/velocity/scale as the throw

### `projectile_vagrant_warpknife` (warpknife)
- `"stick_to_world" "1"` — embeds in surfaces
- Damage 1 (`damage_vagrant_warpknife`); the throw and the EX Tether Knife keep `damage_vagrant_throw` (3)
- Picked up within 32 units
- Despawns on damage event (`m_stilettoLastDamageTime > m_flWarpThrowTime`)

## Technical Notes

- Inherits **ncWeapon** directly (not ncWeaponBaseMelee)
- Melee re-implemented from ncWeaponBaseMelee as a simple traceline
  to avoid compiler crashes in fteqcc.exe (git-6739)
- Ghost on teleport: frame 13.40 of `treadwater`, alpha 0.3, 1s duration,
  faces horizontal travel direction
- Wall-stick uses `m_stilettoAirStallEnd` (air stall timer) for gravity
  reduction and `VFL_STILETTO_WALL` + `m_stilettoWallNorm` for wall cling
- Long-range freeze uses `VFL_FROZEN` cleared by `FreezeEndThink` think
- Viewmodel hides during reload via `m_weaponFireInfoValue` (networked to client)
