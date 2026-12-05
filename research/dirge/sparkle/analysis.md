# Glints around the minibot: recovered animation

Capture: `20260917133223`, SLUS-21419 / CRC 44A5FA15. The selected effect is
the seven pale glints near the minibot, separate from its blue antenna light.
Original capture and hashes: `captures/dirge/runtime/20260917T133223/manifest.json`.
No emulator windows or running emulation were controlled.

## Result

The full **single-glint animation** is recovered from an original FED section-4
sprite sequence. It has **16 held states over 32 source ticks**, with no loop.
The animation changes vertex positions, layer count, RGBA and layer proportions;
it uses the same two atlas regions throughout. This is not a guessed sparkle
shader or an animation invented from a screenshot.

| Source ticks | Authored composition |
| --- | --- |
| 0–2 | Horizontal streak, bright core, soft halo |
| 2–14 | Horizontal streak + vertical streak + core + halo; grow, then contract |
| 14–16 | Vertical streak has ended; horizontal streak, core and halo remain |
| 16–32 | Only the shrinking/fading halo remains |
| 32 onward | No draw; source sequence is finished |

The core shifts from warm pink toward yellow; the halo shifts from blue-green
toward green as it fades. These are original per-state colors. The star and
core both sample atlas pixels approximately `(2,2)–(63,63)`; the halo samples
`(68,4)–(124,60)`. All layers use GS ALPHA `0x48`: source-alpha-scaled addition.
The soft glow is already explained by the sprite layers; no extra bloom pass
is needed to reconstruct this glint.

## Evidence beyond appearance

Matched sequence SHA-256:
`577a4a203bb4508f4b4b988a0036e8646737d7493c60c156508d40aeae761728`.
Example copies are `a0175.fed` section-4 slot 0, and resident `r0000.fed`
section-4 slot 13 at file offset 203568. Nine packages contain identical copies.

Seven instances match in each of four captured intervals: **28 comparisons**.
Texture coordinates, texture binding and blend mode agree; the first interval's
RGBA matches exactly. A single affine transform per instance fits every layer's
authored geometry to the captured geometry with at most **0.03896 pixel** residual
across all four intervals. This residual is below one GS position step (1/16 pixel).
This is geometric agreement after fitting placement, not a claim of screenshot
pixel identity or recovery of the original world transform.

| Instance in draw order | Interval 0 | Interval 1 | Interval 2 | Interval 3 |
| --- | --- | --- | --- | --- |
| 1 | 8 | 9 | 9 | 10 |
| 2 | 8 | 8 | 9 | 9 |
| 3 | 7 | 8 | 8 | 8 |
| 4 | 6 | 7 | 7 | 8 |
| 5 | 6 | 7 | 7 | 8 |
| 6 | 5 | 6 | 7 | 7 |
| 7 | 5 | 5 | 6 | 6 |

These are zero-based sequence states. Different ages explain why the glints
look different in the same screenshot. A longer, similarly colored sequence
was rejected for the multi-layer instances because its relative shapes differ.
A lone halo is less discriminating by itself.

Both shared-atlas uploads match the extracted bytes in every interval:

- Index upload, 81,920 bytes: `4cda8ffa23ffddfb76ae2ad18445abad1023abacfe94bb3aef1064585de3aedc`.
- Palette upload, 1,024 bytes: `109d6532568f291e04f80b4fbedba7a89d1889d5de67efb38d2840b588a90afd`.
- Source: `data/effect/core/core_ef.bin`, shared texture slot 7, TEX0 `4007bd06613137c0`.

## The code and definitions

`002775f8` (operation 10) and `0027ba98` (operation 21) select a section-4 frame
using its exclusive end-tick threshold. They advance to the next record when
age reaches the threshold. They do not morph the selected record's quads into
the next record. The duration and loop flag govern sequence completion.

`00307cf8` dispatches frame format 1 to `00309938`, which submits the frame's
VIF packet along with the outer transform and color. The bounded decoder reads
the packet's separate geometry, color/ALPHA and TEX0 streams. Each frame table
entry preserves its original byte offset and time threshold.

Operation 21 also controls spawning, age, position/velocity/acceleration, scale,
rotation and optional tint variation. `0027ca60` applies those particle values
before submitting the selected sprite record. Thus the reusable single-glint
animation and the surrounding emitter are distinct parts of the effect.

**Strong emitter candidate:** resident `POPUP_ITEM_01_LEAF_0`, definition 18,
unit 0. It references the matched sequence, uses neutral RGBA 128, has a
seven-particle pool and 32-tick particle lifetime. It emits at a configured
rate of one per source tick, then changes its emitter parameters at tick 7.
Other uses of this exact sequence include KIRA, crystal, pickup and spell
effects with different tints. The candidate is not yet confirmed by an EE
execution trace of the minibot's trigger. Its original parameters are preserved
in `emitter-candidate.json`; do not silently treat it as a proven game callback.

## Delivered implementations

**Godot:** `nuclide/worldsrc/dirge_lab/sparkle/preview.tscn`.
Open it in Stiletto World Editor and use **Run Current Scene (F6)**. It supports
pause, restart, speed, scrubbing and isolating draw layers. `glint.gd` is a
reusable Node2D whose owner supplies `age_ticks`, placement and scale. This
reference shows the isolated glint; it does not pretend to replay the minibot
or its particle trajectories. No existing lab scene was replaced.

**FTE port bundle:** `nuclide/research/dirge/sparkle/fte/`.
The generated CSQC `DirgeSparkle_Draw` submits the same authored quads at a
supplied age, position and camera basis. The GLSL material preserves the PS2's
128-based color/alpha convention, including the final halo's green values above
128. It uses the original raw-alpha atlas. The helper is ready to include in a
client effect renderer; it is **not connected to a gameplay entity or exported
automatically by Godot**. See that bundle's README for placement and invocation.

Both implementations preserve finite timing, quad order, UVs and colors.
Neither is a full GS emulator. Texture filtering, framebuffer precision,
color-space settings, fog and depth interaction can still affect exact pixels.
The preview's 30 ticks/second is an explicit viewing choice, not a measured
retail clock conversion. Repeating the preview adds a gap outside the source
animation.

## Verification and remaining work

- Decoder bounds/unsupported format rejection, finite frame boundaries, and all
  seven initial captured instances pass three focused tests.
- The Godot scene passes headless validation and was rendered on the RTX 3070;
  the saved GPU preview has no shader or script errors in its render log.
- The FTE QC helper compiles. Its isolated compile harness emits one warning
  about incomplete system definitions; it is not a full client build. The FTE
  material has not yet been rendered in-engine.

Remaining for a claimed full scene-level 1:1 port: confirm the emitter callback,
map the game clock to seconds, recover/validate the parent/world placement and
random particle trajectories, and compare the FTE material under runtime scene
settings. The complete single-glint visual sequence itself is no longer blocked
on a longer video capture.

Artifacts: `exports/dirge/sparkle-runtime/20260917T133223/` contains the animation
GIF, 16-state timeline, separated layers, GPU Godot preview, raw sequence data,
source owners, frame matches and engine bundles.
