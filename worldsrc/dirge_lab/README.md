# Dirge effect lab

Open `dirge_lab/lab.tscn` in the Nuclide **Stiletto World Editor** project.
Use Godot **Run Current Scene (F6)** to play this research fixture. The Stiletto
**Export + Play** action does not export this player to FTE.

Choose a recovered effect, scrub its source ticks, pause, change preview speed,
or drag the empty viewport to orbit. The displayed 30 ticks/second is a viewing
choice, not a verified conversion of the game's clock. “Repeat preview” starts
a fresh isolated evaluation; it is not the game's motion-preserving rewind.

The ring and lightning examples include their finite spawn/lifetime windows.
The ember example shows the first authored window of a persistent unit. The
moving character card enters its recovered one-tick hold loop at tick 31; its
later exit keys require a game-side exit condition that this fixture does not
supply. Source world placement is omitted and each example is fitted to the
view. The JSON preserves source paths, hashes, definition records, geometry,
texture provenance, draw order, sampled transforms, colors and UV offsets.

Recovered behavior includes polynomial position/rotation/scale/color, keyframe
residual transfer, selected motion-preserving rewind, typed module references,
delayed spawning, a selected flicker path, and operation 20's texture-pixel UV
scrolling. Python evaluates these selected definitions into frame data; this
Godot scene plays that data and is not a general FED interpreter. Original PNG
bytes are also embedded in the JSON so the lab needs no texture import cache.
Pixel output is approximate:
Godot transparency sorting, gamma, filtering and clamping differ from the PS2;
original scene fog, parent/camera transforms and visibility are not reproduced.
Rotation uses host trigonometry instead of the game's runtime lookup table.

Source analysis and regeneration live in the sibling Ghidra research workspace,
under `tools/dirge/`. No original executable is distributed with this fixture.
Assets were extracted from the local disc; this folder is intended for local
research, and is not a public redistributable asset pack.
