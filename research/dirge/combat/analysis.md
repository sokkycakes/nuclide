# FED combat effect ports — 2026-09-17

Six reusable components are installed in the Nuclide Godot reference project and
packaged as callable FTE CSQC geometry/animation. This round is static extraction
and code-based playback; the PS2 emulator was not controlled.

## Exact selections

Paths below are relative to the extracted game's `data/effect/` directory.

| Port | FED / definition slot | Original name | Included units | Active ticks |
| --- | --- | --- | --- | --- |
| Bullet streak | anything/a0050/a0081/fer/a0081.fed / 2 | JYU_LINE_01_LEAF_0 | 0, 1 (all non-null units) | 0–2 |
| Staggered streak burst | anything/a0050/a0070/fer/a0070.fed / 9 | VIN_JYU_LINE_01_LEAF_0 | 0–5 | 0–4 |
| Muzzle flash | resident/r0000/r0001/fer/r0001.fed / 4 | JYU_M_01_LEAF_0 | 0–4 | 0–6 |
| Ground impact flash/dust | resident/r0000/r0001/fer/r0001.fed / 20 | JYU_JIMEN_HIT_02_LEAF_0 | 0–2 | 0–7 |
| Expanding ring | anything/a0050/a0051/fer/a0051.fed / 5 | RING_LEAF_0 | 0 | 14–153 |
| Barrier hit / shockwave | anything/a0000/a0033/fer/a0033.fed / 6 | BARIA_01_HIT_01A | 0, 1, 3 (all non-null units) | 0–19 |

The tracer's two units last one and three ticks. The burst spawns three units at
tick 0, two at tick 2 and one at tick 3, preserving their individual lifetimes.
These are authored mesh streaks; the port does not turn them into generic moving
projectile particles or invent ballistic travel.

The muzzle flash combines three animated sprite layers and two mesh bursts.
The ground impact combines a two-layer changing sprite sequence with two mesh
flashes. The sprite sequence ends after 8 ticks at its authored 1.5× rate, even
though its owning unit lives longer. The ring and barrier hit retain authored
scale/rotation/color curves, UV movement and finite fades. The barrier's three
units supply an untextured geometric flash plus two textured mesh layers.

## Scope boundaries

The muzzle flash **does not include** JYU_M_01 unit 5 (operation 46 light) or unit
6 (operation 137 procedural sparks). The ground impact **does not include** unit
3 (operation 137). They are intentionally labeled visual components, not complete
weapon-event ports. These omissions remain machine-readable alongside the full
original definitions. The other four selections include every non-null unit.

Operation 137 reaches a dedicated VU submission path at `0027d770`; copying a
sprite or adding generic particles would not recover that behavior. Its CPU-side
spawn/update code and original parameters remain available for the next extension.

These are source-local reference ports, not runtime-matched scene reproductions.
The source world/parent matrices, draw projection and camera-facing flags are
preserved as provenance but evaluated in an isolated local frame for this port.
Raw draw parameter blocks are not silently overwritten in the delivered original
definitions. Sprite coordinates use the renderer's signed 12.4 convention and
operation 10's 0.1 model-helper scale; the VIF fast path itself has not been
separately runtime calibrated against these weapon captures.

## Implementation and evidence

- Source FED SHA-256, definition slot, complete parsed definitions, chosen units,
  exclusions, geometry offsets, palettes and texture bindings are retained in
  `exports/dirge/combat-ports/20260917/bundle/effects.json`.
- Meshes use the existing section-3 decoder. Sprite layers use bounded section-4
  VIF decoding, now including one-frame looping sprite resources used by flashes.
- Color operation 16 adds linear RGBA playback. Random rotation/scale operations
  23/24 follow `00274f68` / `002752e0` and the byte tables at `0046b300..328`.
  A chosen seed of 1 is used; it is not the captured game's random state.
- Existing position/rotation/scale/color curves, residual-preserving rekey, finite
  lifetimes, seeded flicker and texture-pixel UV offsets are evaluated by the
  bounded player. Unsupported operations still fail rather than disappearing.
- Null unit slots are now handled without renumbering. This matters for the
  tracer and barrier definitions, whose spawn tables reference holes.
- Shared atlas bindings match TEX0 exactly against the registered core bank.
  The tracer atlas uploads only 64×64 into a 128×64 surface; its destination
  rectangle is preserved instead of incorrectly reshaping it as 128-wide rows.
- FTE and Godot use the same sampled source-tick frames and scaled basis columns.
  FTE has 27 material/draw batches. The custom shaders retain 128-based GS color
  and alpha arithmetic, including alpha above unity, with raw palette bytes.

Frames are sampled once per source tick. Preview playback uses an explicitly
uncalibrated 30 ticks/s. Exact runtime clock conversion, fractional game updates,
parent transforms, scene visibility/fog, fixed-point rounding and framebuffer
color space can still change the result. No brightness boost was added to make
the naturally faint ring/tracer previews more dramatic.

## Installed entry points

- Godot: `nuclide/worldsrc/dirge_lab/combat/preview.tscn`; run current scene (F6).
- FTE: `nuclide/research/dirge/combat/fte/dirge_combat.qc`; include and call
  `DirgeCombat_Draw` from a CSQC effect renderer before `renderscene`.
- FTE assets/materials are beside the helper under `textures/`, `scripts/`,
  `glsl/`; put these folders on the active game's search path.

Existing gameplay weapons are not modified. Godot Export + Play does not
automatically wire these reference components into the FTE game.

## Validation

Six focused combat tests cover null slots, exact staggered birth/death windows,
the ring delay and UV track, partial texture placement, linear RGBA, basis-vector
orientation, valid draw resources and explicit omissions. The eight existing
playback tests and three sparkle tests also pass. Godot validates all frames and
renders the components on the RTX 3070 without script/shader errors. The FTE QC
helper compiles; its isolated validation harness reports one expected warning
about incomplete system headers. The FTE material still needs an in-engine render
comparison. Compilation alone does not validate its visual output.
