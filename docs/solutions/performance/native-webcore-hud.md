---
title: Native-resolution WebCore HUD with retained widget painting
date: 2026-09-18
tags: [webcore, hud, performance, engine]
---

The HUD was limited by three independent scaling/work issues:

- `base/src/hud/hud.qc` passed logical HUD coordinates as texture dimensions.
- The WebCore plugin clamped all surfaces to fit 1280x720 (960x720 for 4:3).
- `base/data/web/hud/app.js` forced at least 2x canvas density and cleared,
  copied the full decorative ring, and redrew all widgets every animation frame.

The HUD now requests `HUDSize * VF_SCREENPSIZE / VF_SCREENVSIZE`, rounded per
axis, and still draws into the existing letterboxed HUD rect. The canonical
plugin at `../workspace/fteqw/_worktrees/webcore-cpu-renderer/plugins/webcore/`
bypasses its paint cap for `/data/web/hud/` only. Menu sizing stays as before.
With `set webcore_profile 1`, resized surface dimensions are printed to the log.

The page uses actual device pixel density and retains a separate, bounded
canvas for each widget. Only changed widget keys invalidate those canvases.
WebCore's existing damage tracking, retained CPU buffer, and partial texture
upload perform the rest. The full-size ring is copied only on invalidation;
stationary HUD frames do not paint or upload. Damage animation still runs on
animation frames. Settings/visibility/resize invalidate retained state. The
original full renderer remains for debug drawing and image regression checks.
Keep widget bounds in `render()` in sync when extending their drawing routines.

Validation on this machine:

- `python Tools/tests/test_hud_native.py`: real installed host DLL; 960x720,
  1920x1440 and 2880x2160 HUD surfaces. Idle paint count is zero. Retained/full
  image comparison covers normal, low/dead health, reload, warmup, boss,
  freeze/thaw, visibility and resize. Cairo blending differs by at most 4/255.
- Old 960x720 HUD: approximately 7.6 ms per host update. Native 2880x2160 HUD:
  approximately 0.8 ms during movement, 3.7 ms during simultaneous movement,
  repeated damage shake, ammo and reload changes. These are host CPU timings,
  not whole-game frame times. Results: `worldsrc/build/webcore-performance/`
  `hud-baseline.json` and `hud-native.json`.
- Plugin helper/behavior tests pass, including native 1440p/4K sizes, repeated
  size requests, invalid sizes and resizing back. HUD QC compiles successfully.
- `Tools/tests/test_hud_native_engine.ps1`: installed runtime, 1600x900 window,
  native 1200x900 safe HUD surface; unchanged by `r_renderscale 0.5 -> 1` or
  virtual console size `800x450 -> 1600x900`. Captures remained around the
  configured 144 FPS cap. Logs/captures: `worldsrc/build/hud-native/`.

Installed locally: `fteplug_webcore_x64.dll`, `base/hud.dat`, and the HUD web
assets. Restart the game to load the updated plugin and HUD. No server or
launcher distribution was published. Previous plugin, HUD program, and page
source are backed up under `worldsrc/build/hud-native/`.
