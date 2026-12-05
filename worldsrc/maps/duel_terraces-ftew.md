# Terraces: symmetric combat blockout

Open `res://maps/duel_terraces.tscn` in the Stiletto World Editor. Use **Stiletto > Export + Play**; the native map is `base/maps/duel_terraces.ftew`.

## Design brief

The user's direction is mostly symmetric stages, equal starts, and vertical hierarchy that changes pursuit. All positions need a fallback approach, while movement abilities let characters reach some positions faster. Height should provide **vertical cover**, not just an uninterrupted elevated shooting lane. The earlier Deckgrounds scene is retained separately for comparison.

This layout has one shared arena with geometry mirrored across both horizontal axes. Two opposing starts sit at the same height and have equal access distances to the central floor, either shelf, and either terrace. This establishes geometric symmetry; it does not establish matchup balance.

| Piece | Purpose during a fight | Cost or counterplay |
| --- | --- | --- |
| Shared central floor | Direct engagement, ground movement, and landing space. | Exposed to elevated attack angles; nearby shelves and terrace faces change those angles. |
| Two +1 m shelves | Normal-jump landing/reversal surfaces, launch points for pursuit, and ground below the high terrace's lip. | A player above can move to the edge or drop to follow; crossing back into the center restores other attack angles. |
| Two +5 m terraces | Fast ability-led ascents, changes of attack angle, and drop choices during a chase. | The 4 m rise from the shelf exceeds a normal jump; accessing it directly commits movement. A player standing back cannot see every position directly beneath the lip. |
| Four long ramps | Universal fallback access, with equal approaches for both starters. | Longer travel than a successful direct ascent. The ramps remain in the shared arena and exposed to the fight. |

The useful chase situation is: a defender rises to a terrace; the pursuer commits to a direct ascent or takes the ramp; the defender can hold, attack from the lip, or drop onto the shelf/floor and change the pursuit angle again. This is a playtest hypothesis, not a claim that the interaction is already balanced.

## Dimensions and movement assumptions

- Floor: 24 x 36 m; 8 m clear between the inner shelves.
- Starts: `(0, 1.5, -13)` and `(0, 1.5, 13)`, facing each other.
- Shelves: 4 x 8 m, top at 1 m / 32 FTE units.
- Terraces: 4 x 8 m, top at 5 m / 160 units; 4 m / 128 units above the shelves.
- Ramps: 4 m wide, 12 m run, 5 m rise (~22.6 degrees).
- Two-metre floor grid; all collision geometry is solid down to the floor. Platforms meet the outside walls, with no space behind or underneath them.
- Export scale: 32 FTE units per Godot metre.

The current default config uses jump impulse 265 units/s and gravity 800 units/s². A simple ballistic estimate gives a 43.9-unit / 1.37 m normal jump apex. The 32-unit shelves leave a margin below that; the 128-unit shelf-to-terrace rise intentionally requires additional movement or the ramp. These are geometric/ballistic checks, not recorded character traversal tests. Character-specific movement, camera behavior, and actual chase times need hands-on testing.

## Editing

Platforms, walls and ramps are independent CSG boxes/polygons with `Use Collision` enabled. The floor uses a native solid box for reliable collision across its center seam: move `FloorAssembly_24x36m` as a unit; when resizing, update both its `Surface.size` and `Solid.shape.size`. The scene is saved geometry and does not run a generator on load. Groups include descriptions in Godot's Inspector explaining their purpose.

`03_AbilityTerraces_5m` and `04_EqualRampApproaches` are the main height controls. When changing terrace height, update each ramp's uphill polygon point as well. Preserve the two mirrors when moving pieces; visual edge strips in `05_Markings_NoCollision` must be moved separately. `07_EditorNotes_NotExported` can be hidden in the editor and is excluded from FTEW.

## Next playtest questions

Verified locally: both geometry mirrors, successful FTEW export, and 20 native FTE collision/clearance checks. These include paired attack rays showing that standing back on the terrace loses the angle to a target close beneath its lip, while approaching the edge restores it. This does not verify character traversal times or combat balance.

1. Does a direct ascent save enough chase time to justify its movement commitment, while the ramp remains a credible fallback?
2. Can the lower player use the terrace lip to deny an attack angle, then re-enter the fight without a lengthy retreat?
3. Does either upper terrace become too comfortable to hold? Check both a pursuer coming up the face and one approaching from the ramp.
4. Do the 4 m-wide upper surfaces permit useful movement, and do descending attacks and tool-punish landings remain readable?
