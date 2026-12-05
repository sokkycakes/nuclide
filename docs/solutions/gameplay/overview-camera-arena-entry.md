---
title: Use the Godot OverviewCamera for arena entry
date: 2026-09-17
category: gameplay
tags: [godot, ftew, duel, camera, parallel-play]
---

The arena entry UI was showing a player spawn view even though the Godot map
contained an OverviewCamera. The exporter previously ignored all Camera3D
nodes, and the server's spawn placement required a walkable floor within 64
units even for an intermission camera.

The exporter now writes the Camera3D named OverviewCamera as info_intermission,
converting its global position and orientation (including roll) to FTE axes.
Duplicate named cameras reject export; ignored subtrees remain excluded.
Other cameras remain editor-only. Thumbnail export continues using the same
camera; only the thumbnail takes its FOV/projection from Godot.

Spawn_PlaceAtSpot places observers at intermission points exactly, clears old
chase state and velocity, and sends the authored angle to CSQC. Regular player
spawns retain their floor/occupancy checks. Arena_OnPlayerSpawn also uses the
waiting view for entry outside warmup. Choosing Spectate or a hero keeps its
existing spawn path. Parallel Play uses each instance's translated point.

Rebuilt all paired gamecode using Tools/stiletto/build_gamecode.ps1 and
published the saved duel_alley.tscn to base/maps/duel_alley.ftew. Reload the map
in FTE to load the updated world and code.

Validation:

- Godot test_overview_camera.gd passes pose, roll, vertical direction,
  duplicate rejection, ignored cameras, and preserving a map on failed export.
- Alley roundtrip passes: all 644 triangles, vertex attributes, 87 colliders,
  three models and five original entities are unchanged; the camera is added.
- Tools/stiletto/test_overview_runtime.py passes with Parallel Play off and on.
  Native server placement and final CSQC rendered position/angle match the
  saved camera on entry and after returning from Spectate. Spectate leaves the
  camera; hero selection yields a living, grounded player.
- The translated copy places the camera at (3624.73, -1009.49, 80.6369),
  with the same (36.2044, 133.148, 0) angle. Native client logs confirm the
  rendered view. Logs/captures are under worldsrc/build/overview-camera/.
