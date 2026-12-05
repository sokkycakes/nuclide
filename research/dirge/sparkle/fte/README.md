# Dirge sparkle: FTE draw helper

This bundle contains the original 16-state / 32-tick quad animation, a raw-alpha
atlas and an FTE GLSL material. It is not yet wired into a gameplay entity.

1. Put `textures/`, `scripts/` and `glsl/` into the active game's asset search path.
2. Include `dirge_sparkle.qc` once in CSQC after the polygon builtin declarations.
3. Each rendered frame, before `renderscene`, call:

```c
DirgeSparkle_Draw(world_position,
    camera_right * world_units_per_source_unit,
    camera_up * world_units_per_source_unit,
    age_in_source_ticks);
```

Use camera-facing right/up vectors. Basis vectors include the selected world
scale; coordinates are original authored integers, not assumed PS2 world units.
Negative age and age >= 32 draw nothing. The function does not loop or create
particles. The owner supplies birth times, trajectories and emitter lifetime.

The matched source has three layers initially, four during the main flash,
three at ticks 14–16 and one halo for ticks 16–32. The same atlas regions are
reused; layer geometry and tint change at two-tick boundaries. Do not interpolate
between states. Send age in source ticks, not directly in seconds: the preview's
30 ticks/s remains an unverified viewing choice.

The custom GLSL program is required: incoming RGBA stores source bytes / 255,
then the shader restores the PS2's 128-based modulation and alpha convention.
An ordinary additive particle material would produce incorrect brightness.
Texture filtering, output color space, fog and depth integration still need an
FTE runtime comparison before claiming exact pixel parity. Only the QC helper
has been compiler-checked so far; the shader has not been rendered in FTE.

Source sequence SHA-256:
`577a4a203bb4508f4b4b988a0036e8646737d7493c60c156508d40aeae761728`.
The original sequence JSON and Godot reference are in
`worldsrc/dirge_lab/sparkle/`. This local research bundle contains extracted
game art and is not a public redistribution package.
