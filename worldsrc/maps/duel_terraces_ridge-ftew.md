# Terraces — Ridge Yard

Open `res://maps/duel_terraces_ridge.tscn` in the Stiletto World Editor and use **Stiletto > Export + Play**. The exported native map is `base/maps/duel_terraces_ridge.ftew`.

## What changed

The small +1 m shelves are gone. A substantial central building, a +5 m terrace, and a continuous +9 m ridge now establish different fighting heights. Two ground ramps remain on each flank. On the west side, they climb outward to end landings, then turn back into longer upper approaches.

Symmetry is **between the north and south starting ends**, across Godot Z=0. The west and east flanks deliberately differ. Both players begin at the same height, face the central building, and have identical geometry and access distances. The earlier `duel_terraces.tscn` remains a separate comparison scene.

## What each piece does

| Piece | Intended use | Exposure or response |
| --- | --- | --- |
| Central building, +3 m; roof 8 × 10 m | Its solid sides block standing ground-level shots. The roof is large enough to fight, land, and change direction. Broad end ramps offer walking access. | The ridge can attack the roof. Dropping to the far side of the building can break that angle. |
| East terrace, +5 m; 4 × 8 m | Retains the original paired-ramp foundation and offers an intermediate height facing the roof. | The lip protects a player close below until the player above approaches the edge. The terrace is exposed to higher positions across the yard. |
| West end landings, +5 m | Connect each lower ramp to its upper ramp. These turns make the universal walking approach meaningfully longer than cutting directly upward with an ability. | A pursuer can cut across levels rather than following every turn. Actual time savings depend on the character. |
| West ridge, +9 m; deck 6 × 12 m | One continuous high route joins the two ends. Its inner cliff face creates a large vertical transition, direct ability targets, and drops back into the shared fight. | Standing back loses the angle to nearby low targets. The central building screens part of the opposite yard. |
| Ridge abutment, roof +12 m | A 3 m-tall obstacle interrupts the outer ridge sightline. Its sloped approaches make its roof accessible. A 3 m-wide inner passage continues past it. | Moving around it or onto its roof changes the upper fight. Its roof is small and should be tested for excessive camping value. |

All playable elevated surfaces have walking approaches. Ability use is required for some **direct cuts**, not for eventual access. There are no resource pickups driving a rotation. All major masses and ramp bases are solid to the floor.

## Reference relationships

These are adaptations of spatial relationships, not copies or claims that TF2 balance transfers to this game.

- **Dustbowl:** the second-stage final area juxtaposes the point, a raised ledge, and substantial cover. Different positions lose sight of different targets. Here the central building and its roof serve that selective-cover role. The low tunnel was not carried over. [Firsthand discussion of those Dustbowl positions](https://w.theville.org/forums/viewtopic.php?t=22260).
- **Frontier:** the first-point tower and adjoining cliffs give an elevated position a connected approach and frontage. That relationship informed the ridge, its end approaches, and its upper obstacle. [Official TF2 Wiki landmark descriptions, Russian edition](https://wiki.teamfortress.com/wiki/Frontier/ru).
- **Upward:** the third-area main ramp, platform, and lower trench provide a reference for separating adjacent fighting heights. Here the large ridge face and lower yard create that high/low relationship; the lower player has the central building to break a cross-yard angle. [Upward third-area callouts](https://comp.tf/index.php/Upward).

## Dimensions and editing

- Yard: 30 × 36 m; Godot X = west/east, Z = north/south, Y = height.
- Starts: `(0, 1.5, -14)` and `(0, 1.5, 14)`.
- Main lower ramps: 4 m wide, 12 m run, 5 m rise.
- Upper ridge approaches: 6 m wide, 8 m run, 4 m rise.
- Central roof approaches: 8 m wide, 6 m run, 3 m rise.
- Export: 32 FTE units per Godot metre. Floor grid spacing: 2 m.

The scene contains saved, editable geometry; no generator runs when it opens. Numbered groups and Inspector descriptions explain the pieces.

Box masses use a `StaticBody3D` parent with `Surface` and `Solid` children. Move the parent to move both together. When resizing, update **both** `Surface.size` and `Solid.shape.size`. The explicit solid boxes avoid collision misses along native mesh triangle seams. Ramps are individual `CSGPolygon3D` nodes with collision enabled; local X points uphill and the upper polygon vertices define the slope. Update adjoining pieces together when changing a height. Mirror layout edits across Z=0 to preserve equal starts.

Markings are separate, noncolliding geometry. Editor labels are excluded from FTEW. The overview PNG hides the east and south boundary walls only for presentation; those walls remain in the actual map.

## Verification and next playtest

The geometry mirror check passed, FTEW export succeeded, and 41 native FTE collision, clearance, and sightline probes passed. Height probes allow a half-unit contact tolerance (1.56 cm); the largest observed surface offset was under 0.3 FTE unit. Clearances use the engine's standard test hull and are not a recording of the game's characters traversing the map.

The probes confirm ground cover from the central mass, a sheltered ground position beyond it relative to the ridge, and the ridge lip's loss/recovery of a downward attack angle. They also check the walking approaches and the continuous inner ridge passage.

Hands-on testing still needs to establish whether the long ridge fallback remains relevant during a chase, whether actual movement tools make the intended cuts reliably, and whether the +12 m abutment becomes too rewarding to hold. The first tuning controls are ridge height, fallback approach length, and abutment height. Geometric symmetry alone does not establish matchup balance.
