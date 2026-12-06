# Deckgrounds blockout

Open `res://maps/duel_deckgrounds.tscn` in the **Stiletto World Editor** project (`worldsrc/project.godot`). Use **Export world** or **Export + Play** in the existing Stiletto panel. The local runtime map is `base/maps/duel_deckgrounds.ftew` (`map duel_deckgrounds.ftew` in FTE).

This implements the proposed Deck16 + Campgrounds synthesis: Deck16-inspired multilevel atrium and rear circulation, plus a Campgrounds-inspired shortcut between elevated positions whose normal walking connection is longer. It is an original testing layout, not a reconstruction of either map.

## Editable geometry

Everything is ordinary, saved Godot geometry. There is no generator or script that must run when opening the scene. Each CSG box has its own Size and Position; each ramp is an editable CSG polygon with four points and an extrusion Depth. `Use Collision` is enabled on gameplay geometry, so geometry edits also change its exported collision. Keep CSG pieces under the existing plain Node3D groups; nesting one CSG piece under another changes how Godot combines their shapes.

| Scene group | Purpose / useful edits |
| --- | --- |
| `01_FloorAndBoundary` | Continuous floor catches failed jumps; outer walls contain the arena. |
| `02_RearRouteScreens` | L-shaped sightline break separates the rear approach from the atrium. |
| `03_UpperUGallery` | Blue deck connects the west and east sides through the north gallery. |
| `04_BridgeShortcut` | Gold bridge stub. Adjust its Size.x and Position.x together to move its end while preserving the west connection. |
| `05_WalkableRamps` | Teal wedges: two arena approaches and one rear approach to the upper deck. |
| `06_SurfaceMarkings_VisualOnly` | Non-colliding four-metre floor grid, route stripe and ledge markings. Move/delete these independently after changing geometry. |
| `07_PlayerStarts` | Two deathmatch starts and a single-player start. |
| `08_EditorLabels_NotExported` | Optional spatial notes; excluded from FTEW. Hide this group for an uncluttered editor view. |

`OverviewCamera` is ready for camera preview and the exporter's overview/intermission view. The world includes a WorldEnvironment and directional light. The native sky uses the existing `workshop` sky.

## First-pass dimensions

Godot uses metres here, exported at **32 FTE units per metre**.

- Floor: 48 x 44 m (1536 x 1408 units).
- Upper deck surface: 4 m / 128 units above the floor; deck thickness 0.5 m / 16 units.
- Galleries and ramps: 6 m / 192 units wide. Bridge: 5 m / 160 units wide.
- Two south ramps: 10 m run, 4 m rise (~22 degrees). Rear ramp: 12 m run, 4 m rise (~18 degrees).
- Bridge end: x = 6 m. East landing begins at x = 14 m. Gap: **8 m / 256 units**. Floor remains underneath.
- Sightline screens: 8 m high. Outer walls: 12 m high. Both have physical tops and can interact with advanced movement.

The main close-range fighting floor stays open. Players can take the upper U, approach through the screened rear route, move beneath the bridge/galleries, or attempt the direct elevated crossing. There are no pickups, hazards, jump pads, invisible barriers or map-specific mechanics in this pass.

## What to try first

1. Walk all three ramps in FTE and approach the bridge from both sides. Check how the 8 m gap feels with each character's actual movement. It is a tunable test distance, not a verified universal jump.
2. Fight once on the lower floor and once around the upper deck. Check whether the bridge gives useful approach/escape choices and whether the deck's underside is comfortable for the camera.
3. Try to hold the east gallery while the opponent approaches through the rear route. Check whether the screen gives enough protection without making the approach too slow.

The starting geometry deliberately keeps a small number of large pieces, so moving a wall, changing the gap, or widening a route is easy. The layout has been exported and checked for collision; competitive balance still needs playtesting.
