---
title: "WebCore intermittently disappears in borderless mode"
status: unresolved
date: 2026-09-15
---

# WebCore borderless flicker

## Report and recovery

Both WebCore menus and the in-game HUD intermittently disappeared for several
frames in `D:\Games\stiletto test\actual final dist\game\fteqw64.exe`.
The user switched to windowed mode, then back to borderless, and the flicker
stopped. This is a recovery step, not a verified fix. It was not established
whether the original problem followed a cold launch or an earlier mode change.

The engine, plugin, and WebCore host hashes matched the Nuclide development
copy. The saved packaged configuration had an automatic renderer, 1920x1080,
`vid_srgb 0`, `vid_hardwaregamma 1`, and `vid_vsync 0`; its saved window mode
does not establish the live mode at the time of the report.

Video restart recreates the renderer and WebCore views/textures. The successful
mode round trip makes startup/transition state worth investigating, but does
not establish a root cause. Do not label this a CSS bug or a confirmed driver
bug. No production rendering fix was applied.

## Checks completed

Tests used the same machine (NVIDIA RTX 3070, driver reported as 596.49):

- A cyan/magenta HTML panel remained present in 48 sampled frames each on
  OpenGL, Vulkan, and Direct3D 11 in borderless mode.
- After the 3D background finished loading, the panel remained present in all
  48 samples. Earlier captures during map loading are not flicker evidence.
- The actual title menu's selected-row panel remained present in 48 samples.
- A temporary OpenGL probe read one framebuffer pixel after the final UI flush
  and before presentation on every rendered frame. It reported zero missing
  panel samples over at least 2,040 frames with development video settings and
  2,160 frames with the packaged gamma/sRGB settings (roughly 200 FPS).
- The actual title menu also reported zero missing selected-row samples over
  360 frames, with packaged gamma/sRGB settings. Its page was slower than the
  simple panel.

These are framebuffer checks, not external display/compositor recordings.
Readback introduces synchronization, even without saving screenshots. They
cannot rule out presentation timing faults or reproduce the user's original
startup state. Gameplay HUD reproduction remains unverified.

Artifacts: `worldsrc/build/webcore-flicker/`; console logs also appear as
`base/webcore-flicker-*.log`. Production `fteqw64.exe`, the WebCore DLLs, and
the affected packaged installation were not replaced.

## Reproduction tools and next capture

`Tools/stiletto/test_webcore_flicker.ps1` creates a temporary fixture, launches
its own borderless test process with config saving disabled, captures frames,
and removes the fixture/config. `-Backdrop -Title -PackagedSettings` checks
the title over its map. `-Renderer` selects `gl`, `vk`, or `d3d11`.

For per-frame diagnostics, `Tools/stiletto/probe_webcore_frames.py` temporarily
inserts a probe into the canonical engine's `engine/gl/gl_screen.c`. Build via
`Tools/stiletto/build_engine.sh`, then pass `-Probe -Exe fteqw-world.exe` to the
test. Always remove the probe with `--remove` and rebuild afterward. The
instrumentation was removed after this investigation.

If the issue returns, record whether it began on launch, after Alt-Tab, or
after a mode change, and capture the failing state before restarting video.
A temporary `cl_maxfps 60` comparison may help identify a timing dependency;
that comparison was suggested but no result was reported, so it is not a
confirmed workaround. Preserve and restore the previous cap when testing.

The OpenGL upload code currently deletes/recreates immutable texture storage
for each uploaded cinematic frame. This is a possible optimization target,
but the investigation did not establish it as the flicker cause.
