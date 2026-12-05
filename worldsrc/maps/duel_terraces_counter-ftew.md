# Terraces — Counter Angles

Open `res://maps/duel_terraces_counter.tscn` in the Stiletto World Editor and use **Stiletto > Export + Play**. Native export: `base/maps/duel_terraces_counter.ftew`.

This is the larger revision implementing the terrace's counter-angle against ridge cover. The existing `duel_terraces_ridge.tscn`, including its user-applied 1.2 scale, remains available for comparison.

## Size

The new floor is **54 × 64 m**, compared with the previous scene's effective **36 × 43.2 m**. That is approximately 50% more width and length, or 2.22 times the footprint. The main terrace is now 10 m wide, the ridge is 10 m wide, and the primary walking ramps are 6 m wide.

Effective heights preserve the previous scene's 1.2 scale: central roof **3.6 m**, terrace **6 m**, ridge **10.8 m**, and shield crest **14.4 m**. The new scene has unit root scale; its dimensions are authored directly in metres. Export remains 32 FTE units per metre.

## Terrace utility and cost

The terrace now has projecting north and south ends. These look diagonally around the ridge shield, reaching a held position that is screened from shots across the central roof. The pale floor squares identify examples of those counter-angle positions. The muted red square on the outer ridge identifies the corresponding held position.

| Position | Gain | What it gives up |
| --- | --- | --- |
| Outer ridge, behind the shield | Cover against shots from the central roof while remaining elevated | The terrace ends can attack around that shield. The shield also blocks the holder's own direct shots toward the roof. |
| Terrace end | A diagonal shot into the screened ridge position, without climbing to the ridge | Exposure to the central roof. There is no additional cover on the firing patch. |
| Ridge beside the shield or on its crest | Restored shots toward the central roof | The protection of the screened holding position. |

These are reciprocal sightlines, not one-way firing positions. The middle of the terrace does not grant the same angle. A ridge player can still change position, hug the shield, or drop away to break particular shots. The terrace is a way to contest a useful hold, not a guarantee that every point on the ridge is exposed.

## Layout and access

- Symmetry is across **Godot Z=0**, between opposing starts. Godot X is west/east and Y is height.
- Floor bounds: X -32 to 22, Z -32 to 32. Starts: `(0, 1.5, ±27)`.
- Central roof: X -6 to 6, Z -6 to 6; broad mirrored ramps run 8 m and rise 3.6 m.
- Main terrace: X 12 to 22, Z -18 to 18. End wings extend inward to X 8, spanning Z 12 to 18 and -18 to -12.
- Terrace ramps: 6 m wide, 12 m run, 6 m rise. A 2 m floor strip separates their feet from the end boundaries.
- West lower ramps: 6 m wide, 20 m run, 6 m rise; end landings connect them to the upper approaches.
- Ridge deck: X -32 to -22, Z -12 to 12. Upper approaches are 10 m wide, with 12 m run and 4.8 m rise.
- Ridge shield: X -22 to -18, Z -2.5 to 2.5; solid from the floor to 14.4 m. Its rear walking ramp is 2.5 m wide, with 4.5 m run and 3.6 m rise.

All elevated playable surfaces have walking access. Movement abilities can shortcut the ascents. The floor remains continuous, with solid structural masses and no isolated rear flank corridor or enclosed under-ramp pockets.

## Editing

The scene is saved, editable geometry. It does not generate itself at load time. Numbered groups and Inspector descriptions identify the roles.

For box assemblies, move the `StaticBody3D` parent. Resize both its `Surface.size` and `Solid.shape.size`. The paired visual and native collision boxes avoid triangle-seam collision misses. Ramps are individual colliding `CSGPolygon3D` nodes. Preserve the Z mirror when adjusting the paired approaches, wings, or starts. Move the noncolliding floor markings separately.

The ridge shield's width, the width of its rear ramp, and the terrace ends' longitudinal offset jointly determine the counter-angle. A wider shield or an earlier-rising rear ramp can block the terrace shot. Check both ends after editing them.

Editor labels are excluded from the native export. Overview renders hide two perimeter walls only for presentation. The red standing target in the diagnostic renders exists only in the render helper, not in the map.

## Verification

The north/south geometry mirror passed, FTEW export succeeded, and **94 native collision, clearance, and sightline probes passed**. The sightline checks include:

- Nine central-roof firing locations against two target heights: all screened from the marked ridge hold.
- Four firing locations on each terrace end against four body-height/width samples: all reach the same ridge hold.
- Shots from the central roof to both exposed terrace positions.
- Returning fire toward the roof after moving beside the shield or onto its crest.
- Surface heights, walking approaches, turning space, and spawn clearance.

Height probes allow a 0.5 FTE-unit contact tolerance (1.56 cm). Clearance probes use the native test hull; they do not establish actual character traversal timings. The screenshots were rendered from the saved Godot scene.

Hand playtesting should focus on whether the added space suits the movement speeds, whether the terrace shot remains practical with the actual attacks and camera, and whether moving to contest ridge cover costs enough exposure to the central fight. Projectile size, splash, grapples, camera peeking, and matchup balance are not established by straight-ray checks.
