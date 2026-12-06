# Dirge combat components for FTE

`dirge_combat.qc` contains six directly callable CSQC visual components generated
from the same FED records and frame data as the Godot reference. It compiles with
FTEQCC. The material has not yet been rendered in FTE; this is not a claim of
runtime pixel parity or automatic weapon-event integration.

Install `textures/`, `scripts/` and `glsl/` in the active game's asset path.
Include `dirge_combat.qc` once after the CSQC polygon builtin declarations.
Call this before `renderscene` on every frame while the effect is alive:

```c
DirgeCombat_Draw(DIRGE_MUZZLE_FLASH, age_in_source_ticks,
    effect_origin, local_x_in_world, local_y_in_world, local_z_in_world);
```

The basis vectors include the selected world-unit scale and effect orientation.
They should represent the gun/impact surface or chosen local effect frame.
Do not blindly use a camera basis for all effects: mesh tracers, floor impacts,
rings and sprite cards have different placement needs. The owner's job is to
supply birth time, position and basis; the helper supplies the authored local
animation. Negative age and age outside the definition duration draw nothing.
No implied looping or spawn event is added.

| Constant | Active source ticks | Scope |
| --- | --- | --- |
| DIRGE_BULLET_LINE | 0–2 | Full JYU_LINE_01 local visual definition |
| DIRGE_BULLET_BURST | 0–4 | Full VIN_JYU_LINE_01; staggered births at 0, 2, 3 |
| DIRGE_MUZZLE_FLASH | 0–6 | JYU_M_01 visual units 0–4; no separate light/spark modules |
| DIRGE_GROUND_IMPACT | 0–7 | JYU_JIMEN_HIT_02 visual units 0–2; no procedural sparks |
| DIRGE_RING | 14–153 | Full RING; includes initial delay, growth, fade and UV scroll |
| DIRGE_BARRIER_HIT | 0–19 | Full BARIA_01_HIT_01A local visual definition |

`age_in_source_ticks` is currently sampled using floor. The 30 ticks/s used in
the reference is a viewing setting, not verified retail timing. Source definitions,
curves, random settings and frame data remain in the Godot `effects.json` so this
can later be upgraded to continuous evaluation with calibrated engine clocks.

The GLSL program preserves raw palette alpha and the GS 128-based modulation.
It premultiplies source alpha into RGB and uses additive ONE/ONE blending so
source alpha above 128 is not lost to ordinary alpha-factor clamping. Mesh vertex
colors are multiplied by unit colors and clamped/floored before interpolation.
Repeat/clamp and the source mesh depth-write flag are retained in materials.
The untextured material uses a neutral 128-RGBA texel to reproduce direct color.

The shader is an OpenGL/FTE implementation. Other rendering backends, fog,
scene-facing transforms, framebuffer rounding and sRGB settings need separate
verification. Gameplay code must choose how to trigger each component; this
bundle does not change existing weapons or effects.
