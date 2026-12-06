# Dirge melee impacts in FTE

Installed in Nuclide on 2026-09-24. Source: SLUS-21419, resident
`data/effect/resident/r0000/r0001/fer/r0001.fed`, definition slots **26**
(`VIN_HIT_01_LEAF_0`) and **29** (`VIN_HIT_02_LEAF_0`). Original parameters,
definition JSON, source hashes, sampled animation, raw-alpha textures and
explicit port limits are retained in `exports/dirge/melee-impact`.

## Gameplay

- Normal melee uses HIT_01. Archstiletto's primary axe and alternate melee use
  HIT_02. This assignment is a Nuclide design choice, not a recovered retail
  event-to-weapon mapping.
- Both base melee and Vagrant's normal/backstab damage paths mark the damage
  dictionary. The player/prop accepted-damage handlers emit the network effect
  before death callbacks can remove the victim.
- Hits rejected by the existing arena, team, god-mode, damage invulnerability,
  or Guard rules do not emit this effect. A full Guard block still uses the
  existing barrier impact. Misses and non-damageable world surfaces do not emit
  a flesh/contact melee burst. Existing sounds and damage are unchanged.
- Contact and attack direction are server-authoritative. Reliable PVS multicast
  uses the victim as `self` for the existing Parallel Play arena wrapper.
- Up to 32 overlapping client effects, each with a finite 70-tick lifetime.
  Meshes and sprite particles preserve their own shorter authored lifetimes.

Weapon definition key: `melee_impact`: **0** off, **1** HIT_01, **2** HIT_02.
The base definition defaults to 1; both Archstiletto definitions override to 2.

Client settings: `cg_meleeImpact 1`, `cg_meleeImpact_scale 1.8`,
`cg_meleeImpact_tickRate 30`, `cg_meleeImpact_debug 0`.
World scale and ticks per second are explicit port settings, not measured
retail-to-FTE conversions. No gameplay damage/range changes are involved.

## Recovered layers and adaptations

| Layer | Source | Implementation |
| --- | --- | --- |
| Expanding contact shapes | Operations 11/20 | Original mesh vertices, colors, UVs, polynomial scale/rotation/tint and UV scrolling. Rotation orders 0/2/5 traced through table 0049e5c0. |
| Animated contact sprite | Operation 10, sequence 4 | Original section-4 sequence timing, quads and raw GS texture alpha. |
| Delayed sprite particles | Operation 21, sequences 3/7/12/15 | Authored spawn rates, start at tick 3, emission-stop keys, pool caps, sprite animation speeds, lifetime, box spawn extents, size/spin distributions, tint and ballistic coefficients. |
| Spark streaks | Operation 137 | FTE line-quad adapter using source spawn/cadence, speed/acceleration ranges, fixed12 quantization, unit scale/tint, two-sample tails and head/tail colors. |
| Brief contact light | Operation 46 | Source polynomial RGB/intensity; FTE dynamic-light attenuation/radius adapter (intensity × 8 × world scale). |

There are four source texture assets, 167 generated mesh/sprite draw batches,
and two finite definitions. Null unit 5 in HIT_01 remains null. No replacement
art is generated. Every non-null unit is accounted for; this does **not** mean
every unit is pixel-equivalent to the PS2 renderer.

Known differences:

1. No retail time-sequence comparison of these particular impacts yet. Do not
   describe this as a verified 1:1 port.
2. Isolated seeded random realizations are sampled offline. Repeated hits reuse
   them; the running game's shared RNG and VU RNG are not emulated. The spark
   adapter uses the recovered distributions with a host seed, not original VU
   random-state progression, line rasterization or exact history/fade behavior.
3. Camera-facing presentation uses the current FTE camera and an impact basis.
   PS2 projection-depth offsets, parent state, fog, sine-table/FCSR rounding and
   framebuffer saturation/alpha semantics are not bit-exact.
4. The source-alpha and additive passes are translated to premultiplied FTE
   materials. HIT_02 sequence 15 also uses **subtractive GS blending**. FTE's
   material path does not expose reverse-subtract blending; that pass explicitly
   uses **multiplicative darkening**. It is visibly dependent on the background
   and needs a renderer extension or scene-color path for exact subtraction.
5. FTE lighting is an adaptation of source color/intensity, not PS2 lighting.

## Files and reproduction

Research tools: `tools/dirge/build_melee_impacts.py`,
`install_melee_impacts.py`, `test_melee_impact_native.py`, and the associated
client/server source and test fixtures. The builder extends the existing
`build_combat_ports.py` and `export_combat_fte.py`; subtractive approximation is
opt-in, and unsupported operation layouts still fail explicitly.

Nuclide runtime: `src/client/melee_impact.qc`, `dirge_melee_data.qc`,
`dirge_melee_procedural.qc`, `src/shared/game/MeleeImpact.qc`, four textures under
`base/textures/dirge_melee`, and `base/scripts/dirge_melee.shader` plus its GLSL.

Build with the bundled Python runtime (NumPy/Pillow), install with the narrow
installer, then run the native test. Publish matched client/server/rules aliases
with Nuclide's `Tools/stiletto/build_gamecode.ps1`. Restart/reload the game to
pick up the bytecode and material changes; no user game window is controlled.

Native verification covers actual base/Arch/Vagrant melee application, accepted
prop damage, overlapping hits, rejected i-frame/parry/invulnerable hits,
non-melee damage, trace misses, replicated variant selection, engine predraw,
native shader rendering, the 32-effect limit, and timed cleanup. Logs and eight
screenshots are saved under `exports/dirge/melee-impact/native`.

Next accuracy step: capture the matching Dirge melee hits across their full
animation, then compare clock, apparent scale, sprite orientation, spark motion
and darkening against the port on matching backgrounds.
