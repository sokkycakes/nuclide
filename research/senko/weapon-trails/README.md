# Senko no Ronde SP weapon trail → Collier / Vagrant

Recovered 2026-10-07 from the user's GDL-0038 extraction in
`C:/Users/sokky/Documents/code/ghidra projects/mgs/analysis-senko/`.
This ports the recovered drawing recipe, with Nuclide strike placement and timing;
it is not original source code or pixel-identical NAOMI emulation.

## Identification and source evidence

The shared character constructor `8c0c3470` creates two blade histories at
`player+11e0` / `+11f4` through `8c098c68(6,8)`. The main-melee constructor
`8c0c223c` and sub-melee constructor `8c0c2cfc` call `8c0c5558` to extend those
blades. `8c0c5558` → `8c0c5c60` sets their target angle to `5555` (about 120°).
`8c0c558c` → `8c0c5c6c` retracts them. The shared character renderer `8c0c3f58`
draws the two arm transforms via `8c0c5a8c`, so this is the attack's blade/trail,
separate from the already-ported melee-hit flashes at `8c09b3e8` / `8c09b790`.

`8c0c5a8c` emits a triangle strip with nine point pairs. Outer radius is 3,
inner radius is 2.200000047683716; angle offsets are 1332 / 0e38. The current
extension angle is divided by eight with integer truncation. Source X hand
offset is ±0.9397220015525818; Z offset is −2.5+0.3419399857521057. Outer color
is ARGB ff4080ff, inner color ffffffff. U starts at .84375 and increments by
.00048828125 per segment; outer/inner V are .03125 / .1640625.

The constructor's `(6,8)` parameters allocate seven history rows with nine
points each (`8c0985c4` / `8c098950`). `8c0c5a8c` transforms the nine outer
points in reverse order and submits them to `8c098874`, once per game tick.
`8c0986b8` drains one oldest row per tick after emission stops.

`8c098a1c` interleaves each historical row with a half-tick Hermite sample from
`8c06f130`. Endpoint derivatives are one-sided; interior derivatives are
half the difference of neighboring points. Its geometry progressively
collapses the arc width into the first point at the oldest row. Its color
gradient is across the blade, from c8ffffff to a04080ff, with truncated byte
channels. History U alternates .84375 / .8509804010391235; V traverses
.1640625 to .0078125 across the arc. These are the source values, including
the unusual second U value.

`8c0c3f58` binds `8c0b5d80(0,2)` (COMMON texture group 2) and selects
texture index 4 through `8c040894(4)`.
It selects blend mode 2 via `8c0b6ae4`, the same SRC_ALPHA/ONE mode already
traced for the Senko guard/hit ports. The existing decoded
`base/textures/vfx/senko_melee/common_g02_t004.png` is reused unchanged.

Focused Ghidra decompilation and SH-4 disassembly are under `evidence/`.
The disassembly is authoritative when pseudocode merges adjacent float
literals or reports unreachable blocks. `Tools/senko/RecoverWeaponTrail.java`
reproduces the focused export against a disposable copy of `senkosp.gpr`.
Neither the original extraction nor its saved Ghidra project was modified.
Source/atlas hashes are in `source.json`.

## Update, 2026-12-30

The decoded atlas named above was never committed, so builds from this
repository drew the engine's missing-texture checkerboard. The trail and hit
materials now use original images painted by `Tools/vfx/make_melee_vfx.py`;
no source game texture is used. The hero swing also changed: the blade plane
no longer rolls from +70 to -70 degrees. It stays level with the aim, sixteen
units below the eye, and sweeps 70 degrees around the player from right to
left. That replaces the roll, hand travel and nine-unit offset described below.

## Nuclide adaptation

`src/client/senko_weapon_trail.qc` is a separate renderer, selected only by
`senko_weapon_trail 1` in `hero_collier_melee` / `hero_vagrant_melee`.
The existing player-render hook drives one world-depth trail in first-person,
third-person and remote views; the viewmodel hook does not emit a duplicate.
The engine camera basis is restored after computing blade placement.

Nuclide has no Senko arm bones or extension animation. Its socketless ALT
attack retains the existing strike cue window: start=max(0,hitDelay−.12),
duration .24 seconds. The original 0..5555 blade sector extends during the
first fifth of that window. A separate attack-driven arm adapter rolls the
blade plane from +70 to -70 degrees and moves the hand across the aim axis
(+2.5 to -2.5 local units), nine units below the eye. This supplies the animated
arm transform used by the source renderer: extension alone held the blade
base stationary and made a full afterimage depend on player/camera motion.
The twin weapon's hand offset is centered for one hero swing. Uniform units
are min(melee_range/8, hull_half_Y/2.7); forward placement uses melee reach.
These are explicit cross-game placement/timing choices, not recovered
character animations. The original recipe, texture, gradients, strip diagonals,
60-Hz seven-row history and midpoint smoothing are retained.

Collier history uses the predicted/networked `m_heroMeleeHolster` attack clock;
Vagrant's visible knife uses the replicated `m_weaponAnimSequence` /
`WeaponAnimTime()` for the definition's slash/backstab clips. Throws and idle
clips cannot emit a melee trail. History
interpolates the player's position/angles between fixed samples. Repeated
views do not advance it. Death, guard, freeze, spectator state, disabling,
teleporting, a new swing and the existing player cleanup path retire/reset
the history. Late visibility cannot invent an already-finished strike.
Draining lasts at most seven ticks after emission. Damage and hit-event code
have no changes.

`cg_senkoWeaponTrail_style 1` selects the new effect (default), `0` restores
the retained Dirge forward sweep. `cg_axeTrail 0` is still the master switch.
Archstiletto's socket-driven Dirge axe trail, thrown-knife trail, boss eye
trails and Senko contact effects retain their own renderers.

## Verification

Run `python Tools/senko/test_weapon_trail.py` from the Nuclide root.
It compiles disposable native server/client fixtures, checks recovered
geometry and independent Hermite values, 30/60/144-FPS history, extra-view
submission, cleanup, controls, style switching and teleporting. Real
server-side ALT attacks drive both heroes through the networked player
render hook. Native FTE captures world and first-person views and checks
that each contains the blue blade pixels. The existing real-networked
Archstiletto axe test runs afterward to check the shared integration.
Logs and screenshots are in `worldsrc/build/senko-trails/`.
