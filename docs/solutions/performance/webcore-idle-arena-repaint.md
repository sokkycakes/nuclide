---
title: Stop idle WebCore arena repainting and full texture uploads
date: 2026-09-16
category: performance
tags: [webcore, arena, cairo, engine, hud]
---

WebCore's CPU host repainted and extracted a complete image on every update;
the arena canvas also redrew continuously. The plugin copied damage regions
but still sent a complete texture through FTE's general image-upload path.
This competed with the game on its engine thread, even for stationary UI.

The host now retains a Cairo surface, collects ChromeClient damage, clears and
paints only the affected rectangle, and borrows its BGRA pixels synchronously.
Rendering updates are limited to 60 Hz; unchanged views do not paint. Initial
loads, resizes and resumed views still receive a complete paint. Scrolling
invalidates the moved region rather than relying on a native-window blit.

The plugin accumulates damage until display and uses an optional
`Media_TextureUpload_v1` engine interface. Desktop OpenGL updates a subrectangle
of an existing texture, preserving unpack state. Texture allocation, video
reset, incompatible sizes/formats and unsupported renderers retain the complete
upload fallback. The existing host ABI is unchanged. Views not displayed for
half a second suspend DOM timers and animation; unchanged HUD state is not
reinjected, and duplicate cursor events are discarded.

The arena redraws on state changes, input, asset/font completion and transient
feedback expiration. The static header is cached. Its cursor is a separate DOM
image, so moving it over empty space does not repaint the entire canvas.
The native 3D hero preview continues animating independently.

## Windows timer / bridge trap

FTE's Windows message loop can dispatch DOM timers outside `host.update()`.
The host intentionally exposes `fte_query` only while updating; a direct
query from a timer can therefore return null. Polling arena state directly
from `setInterval` caused alternating waiting/hero snapshots, flicker and
periodic full-canvas damage. The interval now schedules a `requestAnimationFrame`
callback to read the bridge during rendering. Reading unchanged state does not
schedule a canvas draw. The native regression test explicitly dispatches Windows
messages outside `host.update()` to exercise this case.

## Validation and diagnostics

See [verification](../../verification/2026-09-16-webcore-performance.md).

- `set webcore_profile 1` logs cumulative host update/paint counts and CPU time,
  uploaded bytes and CPU time, visibility, and separate hero-preview CPU time.
  Disable with `set webcore_profile 0`.
- `set webcore_full_upload 1` bypasses partial GPU uploads for diagnosis;
  `0` restores the default. It does not force otherwise-idle views to repaint.
- Run `Tools/tests/test_webcore_performance.py` for native host rendering tests
  and `Tools/tests/test_webcore_engine_performance.ps1` for the live engine smoke.
- Keep `resources/icudt67l.dat` with every tested host DLL, including backups
  selected through `FTEWEBCORE_DLL`.

This retains the free CPU renderer. It does not add a GPU WebCore backend,
move WebCore to another thread, or claim a measured improvement to gameplay FPS.
Animated pages and the native 3D preview still have real rendering costs.
