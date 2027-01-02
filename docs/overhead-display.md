# Overhead display (Doom number)

The Doom number over a marked player's head follows the rules of Deadlock's
overhead unit status (health bar and name). Code: `ArchHud_DrawDoom` and
`ArchHud_DoomHeight` in `src/shared/game/ArchHud.qc`.

Values below are the defaults registered in Deadlock's `client.dll`
(2026-12-31), and the rules come from the code that reads them. Nothing from
Deadlock is in this repository.

| Rule | Deadlock | Here |
| --- | --- | --- |
| Sideways position | Over the unit's origin. Only the height follows the pose. | Same |
| Height | Per-hero attachment + 16, at least 75 above the feet | Head bone + 10, at least 52 (75 scaled to our 61 unit head bone; theirs is 88) |
| Height easing | Exponential. Rate 2/s for changes up to 2 units, rising to 30/s at 10 units | Same |
| Size | A panel in the world, scaled 0.2 at the camera to 1.0 at 800 units, constant beyond | Same scale, full size 48 units (ours) |
| Far fade | Over 200 units past the viewer's gun range, or past 4000 with no range | Past 4000, over 200 |
| Your own | Not drawn (`citadel_unit_status_draw_local` 0) | Not drawn; you get the copy on your screen |
| Walls | Allies can show through walls | Hidden behind walls for everyone |

Because the world size grows with distance, the size on screen changes far less
than the distance does: from 200 to 800 units it shrinks to 0.63, not 0.25.

Not copied:

* Names fade out from 25 to 35 metres. The count has to stay readable while it
  runs down faster at range.
* Some units dim to 0.3 opacity as the viewer comes within about 224 units. We
  did not establish whether that includes heroes.
