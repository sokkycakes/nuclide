# Duel Alley FTEW conversion

## Editable Godot scene

Open `res://maps/duel_alley.tscn` in the **Stiletto World Editor** project
(`worldsrc/project.godot`). Use the **Stiletto** bottom panel's **Export world**
or **Export + Play**. The scene's map name is `duel_alley`, so exporting updates
`base/maps/duel_alley.ftew`, which the Duel lobby's **Alley** choice loads.

Position **OverviewCamera** for the arena entry view and lobby image. Export
preserves its pose as `info_intermission`, used behind the arena UI on entry
until selecting Spectate or a hero. Reload the map to see the updated view.
Both editor export buttons
also capture its view as the map thumbnail; the lobby uses the generated
`base/data/web/lobby-menu/thumbnails/duel_alley.js` image pack. The companion
PNG is available for standalone use. Re-select Alley in the lobby to refresh
the capture after exporting.

The scene was reconstructed directly from the FTEW binary, without reading the
MAP or BSP. It contains:

- `Geometry`: ten native-material mesh nodes, with original positions, UVs,
  vertex colors, triangle winding, and visual-only collision flags.
- `SolidCollision`: 85 solid convex volumes, with useful centered transform
  handles. Select a volume's shape resource to edit its outward planes.
- `Entities`: red/blue player spawns and two ladders, each owning its own
  convex collision volume and native entity properties.
- `OverviewCamera`: the native arena waiting camera and lobby thumbnail view.
- `EditorEnvironment`: editor preview lighting. The exported world retains
  the native `workshop` sky; the editor uses a neutral background.

FTEW contains material-grouped triangle meshes, so this reconstruction does not
recover the original brush/CSG authoring history. Visual meshes and collision
volumes are separate: update both when changing a wall or floor. Native material
paths remain in each mesh's **Fte Material** property, preserving FTE glass and
masked ladder behavior. The copied compressed texture resources under
`duel_alley_assets/` provide Godot previews; changing a preview material alone
does not change its native material override.

`FTEConvexShape3D` preserves the imported collision planes, including hull
bevels, and supports node transforms on export. Invalid planes reject export
without replacing the last good world. The shape's planes are authoritative;
its points/gizmo are derived from them.

Reconstruction script: `addons/stiletto_tools/import_duel_alley.gd`, run using
Godot `--headless --path worldsrc --script
res://addons/stiletto_tools/import_duel_alley.gd`. It refuses to overwrite an
existing scene to protect editor changes. Its verification export goes to
`worldsrc/build/duel_alley_godot/`, leaving the live FTEW untouched.

Verified on 2026-09-17: saved-scene reload and export; exact preservation of all
644 triangles' positions, UVs and colors; equivalent collision planes/bounds
for 87 volumes; spawn directions and both ladder model references; rendered
Godot preview; native FTE loading and floor/player-hull/wall-interior traces.
The original exporter regression suite and transformed/disabled/invalid convex
volume checks pass. Verification files are in `worldsrc/build/duel_alley_godot/`.

## Original MAP-to-FTEW conversion

Load with `map duel_alley.ftew` in the current project engine. The explicit
extension selects this conversion alongside the existing MAP and BSP.

The source is `base/maps/duel_alley.map`; the original source and BSP are
unchanged. Rebuild from the Nuclide root with:

```powershell
python Tools/stiletto/convert_duel_alley_ftew.py
```

Python and Pillow are required. The converter handles this map's Valve 220
brushes, folds `func_detail` into the world, retains both deathmatch starts,
and gives the two `func_ladder` volumes separate inline collision models.
The result contains 644 visible triangles, 10 material meshes, 87 convex
colliders, and three models. The two decorative ladder brushes retain their
material's nonsolid behavior. Axial and edge bevel planes support player hulls.

Both worldspawn sky keys are explicitly set to `workshop`. The six existing
`base/gfx/env/workshop*.tga` faces supply the sky. Rendering uses generated
vertex-lit materials in `base/textures/fteworld/duel_alley/` referencing the
original textures; the JPEG checker is converted to a PNG there because the
shipped engine cannot decode JPEG. FTEW v1 has no BSP lightmaps or smooth
normals, so compiled BSP lighting and `_phong` smoothing are not transferred.
Texture axes, offsets, scale, ladder alpha masking, and glass surface metadata
are preserved. Existing waypoints are copied to `base/data/duel_alley.ftew.way`.

For distribution include the FTEW, that waypoint file, generated material
directory, referenced original textures, and workshop sky faces with the
normal game runtime. Exact texture dependencies and source/output SHA-256
hashes are recorded in `worldsrc/build/duel_alley_ftew_conversion.json`.

Verified on 2026-09-16: native FTEW format validation, deterministic rebuild,
dedicated-server and installed-client loading, point/player-hull floor traces
at both spawns, and solid-wall interior detection. Both runtimes exited
normally. A client capture confirmed textured geometry and the workshop grid
sky, with the JPEG decode issue resolved. Logs and numerical results are in
`worldsrc/build/duel_alley_ftew/`; the capture is
`base/duel_alley_ftew_preview.png`.
