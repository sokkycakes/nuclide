---
title: Lobby rollover repeats when engine cursor paths use different scales
date: 2026-09-28
category: runtime-errors
tags: [webcore, lobby, input, audio]
---

## Symptom

Lobby options and Ruleset replay their navigation sound during mouse movement.
Guarding hover in the Preact lobby and rebuilding app.js did not resolve the
reported behavior. The standalone WebCore test passed because it sends one
consistent stream of native view coordinates, bypassing engine input dispatch.

## Engine fix and deployment

The canonical engine source at
`workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/client/m_webcore_menu.c`
already contained an unbuilt fix: `WebcoreMenu_MouseMove` normalizes physical
input positions once and caches them on `webcoremenu_t`; `WebcoreMenu_Draw`
reuses those coordinates instead of independently normalizing `mousecursor_x/y`.
`in_generic.c` can store those globals in either physical pixels or logical
`vid.width/height` units, depending on the input path. Mixing those scales can
send different hit-test positions during input and drawing.

The local configuration uses `vid_conheight 480` with a 1280x720 window.
The old runtime was built at 10:44, before the cursor fix in the source at 15:48.
Rebuilt with `Tools/stiletto/build_engine.sh` and installed the resulting
`fteqw-world.exe` as `fteqw64.exe`. Preserved the old executable as
`fteqw64-before-lobby-cursor-20260928.exe`.

**A full game restart is required.** Reopening the lobby reloads HTML but cannot
replace code in the running engine process.

## Verification and limits

- Compiled the production input handler and draw path through cursor dispatch
  into a probe, testing both row heights across four physical/logical resolution
  combinations. Input and draw positions stayed identical with either form of
  global cursor coordinates. Probe and results are under
  `worldsrc/build/lobby-cursor/`.
- Launched the rebuilt runtime in an isolated smoke run: LAN lobby reached
  WAITING and rendered correctly at 1280x720. Capture: `lobby-smoke.png`.
- Installed executable SHA256:
  `D575E33EC8962E0EDB3F80DA365EE1546C5F002014B972F7590D930B4DF3AD98`.
- Live mouse/audio behavior in the user's existing process was not retested;
  that process remains on the old executable until restarted.
