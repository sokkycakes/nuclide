# Dirge melee ribbon on Archstiletto's axe

Installed in Nuclide for **primary axe swings**, in third person and the held
first-person skullaxe. Restart FTE to load the new client/server programs and
weapon definition. `cg_axeTrail` defaults to `1`; `cg_axeTrail_debug 1` logs
attachment starts. ALT is a pommel jab and does not start this blade ribbon.

## What was recovered

The two melee captures, `20260917144722` and `20260917143756`, match unit 0 of
resident `r0001.fed`, definition 27, **VIN_KAKUTOU_01_LEAF_0**. The offline/online
resident packages contain equivalent authored data; the dump alone does not
uniquely identify the loaded container. This is the ribbon component of that
composition. Companion glow/spark emitters are outside this port.

Both dumps contain a 44-vertex triangle strip: 22 paired vertices, PRIM `0x5c`,
additive ALPHA `0x48`, TEX0 `2007be859d30bd80`. The original shared texture slot
6 supplies the soft cross-ribbon edge. Its raw indices and palette each match
uploaded chunks; there are eight matching upload chunks in each dump.

The following source behavior is retained:

- Eight historical positions on each edge, three subdivisions per interval.
- Cubic interpolation from `002a6dc8`: a tridiagonal derivative solve with zero
  endpoint derivatives. This produces `(8-1)*3+1 = 22` paired positions.
- Head RGBA `(128,64,40,128)`, tail `(64,12,128,0)`. Captured RGB differs from
  the float reconstruction by at most one GS color unit, consistent with
  single-precision accumulation and truncation.
- Original UVs: U `0..64`, V `1-i/22` in a 128x64 allocation. Only the first
  texture row is traversed longitudinally; substituting the whole image would
  change this effect.
- Nineteen effect ticks of lifetime. Full opacity through tick 7, then
  `128 - 17.919254303*t + 0.630222023*t*t`, with `t = tick-7`.
- Source additive modulation with GS alpha 128 as neutral. The PNG preserves
  raw palette alpha; the shader performs the PS2 modulation before blending.
- Source history drift and bounded, slowly changing noise parameters.

Relevant retail code: operation 106 constructor/update `002a1380`/`002a1690`,
attachment transform `002a19e8`, initialization `002a1a90`; operation 105 draw
`002abee0`, gradient `002ab310`, UVs `002ab610`, subdivision `002a6bd0`, spline
`002a6dc8`, paired triangle-strip submission `002ab930`. Read-only Ghidra exports
are in `exports/dirge/trail-code`. Complete parameters, texture provenance and
capture hashes are in `exports/dirge/weapon-trails/source.json`.

## Nuclide adaptation and fidelity limits

The original anchors span local X = -2..3 on Vincent's attachment transform.
The port replaces these with the existing `axe_head_a/b` IQM sockets. The
first-person model uses points `(19,0,-7)` and `(26,0,6)` in its animated
`Axe_Root` bone, measured against the shipped blade mesh. The two models have
different animations and blade dimensions, so they have independent histories.

Emission starts at `melee_hit_delay` (currently 26/60 seconds), stops following
the blade at `melee_active_end` (42/60 seconds), then drains/fades. This is the
existing Archstiletto damage window, not Vincent's attack timing. The effect
clock is 30 ticks/second, consistent with the earlier ports but not established
by these individual captures as a retail timing measurement.

History advances at fixed effect ticks using interpolation between observed
render poses. The newest edge is attached to the current pose between ticks.
Very low rendering rates therefore approximate motion between observations;
they do not recover unobserved bone curvature. Two views at the same client
time cannot double-step history. World movement is retained in saved points.

Residual drift is scaled from the source's five-unit width to the blade span.
Its noise basis is reconstructed around that span, and uses a local deterministic
hash instead of Dirge's shared RNG. Individual random paths are not identical
to the captured run. The source texture, gradient, spline, UVs and fade are
recovered; this is not a claim of whole-game or frame-perfect parity.

First-person polygons use FTE OpenGL's viewmodel depth projection. The native
test uses `fov_viewmodel 0`, matching the scene projection. A separate custom
engine viewmodel FOV, VR projection, and other graphics backends have not been
validated for this polygon path.

Guard, death, freeze, weapon/gesture changes, player removal and discontinuities
clear history. No collision, damage, attack duration or networking is added.
The implementation is client-only; at most two eight-knot histories are owned
by each rendered player. Source code is `src/client/dirge_axe_trail.qc`, with
narrow calls from the player and viewmodel render paths. The existing unrelated
model/floor quirk was not changed.

## Verification

`build_weapon_trail.py` verifies the two captured strips, texture upload hashes,
paired colors, gradient error and all UVs, then exports raw-alpha `ribbon.png`.

`test_weapon_trail_native.py` compiles disposable server/client programs and runs
one isolated hidden FTE session. It checks the real IQM/MDL attachments, an
independent numerical spline solution, fixed history stepping, duplicate views,
camera-basis preservation, windup/recovery, Guard/death/freeze/switch/teleport
cleanup, and three actual networked primary attacks through both render hooks.
It also saves a six-panel native preview. Evidence is under
`exports/dirge/weapon-trails/native` and copied into the Nuclide research folder.

The full matched game-code build publishes the main programs, editor/Parallel
Play aliases, HUD and rules only after compilation succeeds. Interactive feel,
remote observer views, and retail multi-frame timing remain useful follow-up
comparisons; no PCSX2 windows or running user game sessions were controlled.
