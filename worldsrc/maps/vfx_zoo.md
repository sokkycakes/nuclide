# VFX Zoo / 01

Run `play-vfx-zoo.cmd` from the Nuclide root. It opens the FTEW client directly
in singleplayer, with pause/title menus available and configuration saving off.
The map is `vfx_zoo.ftew`; in an editor-runtime session, `map vfx_zoo` also works.

Four automatically repeating, harmless displays:

| Station | Effect | Timing |
| --- | --- | --- |
| 1 | Explosion: flash, expanding fire puffs, sparks, smoke and temporary light | Every 4 seconds |
| 2 | Juliet-inspired energy orb: blue/white core, halo, ring and moving motes | Continuous |
| 3 | GoldSrc-style impact: short flash, yellow sparks, dust and temporary light | Every 1.25 seconds |
| 4 | Fire: rising flame tongues, base glow, smoke and embers | Continuous |

The orb is a stationary visual study, not a replacement for Juliet's projectile.
No damage, projectile physics, impact decals or particle bouncing are asserted by
this fixture. The bullet station reproduces the look of an impact at a fixed point;
it does not fire a hitscan weapon. There is no effect audio in this first pass.

## Controls

- `vfx_zoo_view 1` through `4`: move to the corresponding viewing position.
- `vfx_zoo_view 0`: return to the overview position.
- `vfx_zoo_solo 1` through `4`: emit only the selected effect. `0` restores all four.
- `vfx_zoo_enabled 0`: stop emission; existing particles finish their lifetimes.
- `vfx_zoo_enabled 1`: resume emission. Burst emitters retain their regular cadence.

Viewing-position controls move the first active player; this is a local gallery
convenience, not a multiplayer teleport feature. Movement controls remain normal.

## Editing

- `worldsrc/maps/vfx_zoo.tscn`: Godot layout, signs and native emitter nodes.
- Select an emitter's `FTEEntity3D` properties to change `effect_name`, `interval`,
  `spawncount` or `start_active`. Native forward follows the node's Godot -Z axis.
- `base/particles/vfx_zoo.cfg`: editable native FTE particle definitions. Each
  `r_part +name` adds another layer to that effect. Restart the playtest after edits.
- `worldsrc/assets/vfx_zoo/`: sign images and procedural texture originals.
- `base/textures/vfx_zoo/`: runtime copies used by the native particle definitions.
- `worldsrc/maps/vfx_zoo.qc`: native gallery controls, compiled to `base/maps/vfx_zoo.dat`.

Export + Play works for scene changes. The launcher explicitly chooses singleplayer
for a clean gallery; an ordinary editor launch in deathmatch may show the game's
normal hero/MOTD selection. Close those screens to inspect the effects.

Godot currently displays the layout and emitter transforms, not the native particle
simulation. This is an FTE runtime zoo, not the unfinished GPUParticles3D converter
or visual FTE particle-resource editor.

`python Tools/stiletto/create_vfx_zoo.py` regenerates the initial scene and texture
assets; it **replaces scene edits**, so only use it deliberately. It preserves the
hand-edited native particle definitions and MapC source. To rebuild MapC, use
`Tools/stiletto/compile_map.ps1` with this source and `base/maps/vfx_zoo.dat` as output.

## Validation

`python Tools/stiletto/test_vfx_zoo.py` launches the actual FTEW client, visits each
station, captures multiple effect phases, and checks all four emitters exist.
It also compares fire after all particles have expired against restarted emission.
Captures and a contact sheet are written to `worldsrc/build/vfx_zoo/` for visual QA.

The gallery has 692 triangles and uses the existing FTEW runtime/gamecode. Native
particle ramps use RGB 0..255, unlike `rgbf` (0..1); alpha remains 0..1. FTE's regular
particle rendering uses quarter-unit scale internally, so scale values need visual
calibration rather than direct copying from Godot dimensions.
