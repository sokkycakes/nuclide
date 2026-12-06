---
title: Lobby title overlay persists in gameplay and CSQC fonts fall back
date: 2026-09-14
category: runtime-errors
tags: [engine, webcore, menu, fonts, lobby]
---

## Symptoms and causes

After enabling `con_stayhidden 1`, starting a game from the lobby could leave
the title menu covering gameplay until Escape. The background-map auto-push in
`WebcoreMenu_Frame()` could reopen the title during the handoff, and the menu
had no cleanup for pregame pages once the client reached a real game.

The CSQC/VGUI and console font regression was separate from `con_stayhidden`.
The runtime build dynamically loads FreeType, but the Windows loader only tried
`libfreetype-6.dll` and `freetype6.dll`. The standalone package ships
`freetype.dll`. Tests that add MSYS2 to PATH can mask this mismatch.

## Fix

In `workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/client/m_webcore_menu.c`:

- Suppress background title auto-push during connection and lobby game handoff.
- Cancel deferred title requests when closing the menu or entering gameplay.
- Close linked title/lobby pages once a real game is active, preserving pause
  pages and arena selectors.

In `engine/gl/gl_font.c` in both the canonical engine tree and runtime worktree,
try the shipped `freetype.dll` first, retaining the existing names as fallbacks.
Developer logging now reports successfully loaded FreeType font families.

Keep `con_stayhidden 1` in `base/autoexec.cfg` so startup and disconnect still
show the title menu without requiring Escape.

## Verification

- Reproduced the title overlay after a real lobby start with the old binary.
- Rebuilt with `Tools/stiletto/build_engine.sh`.
- Ran host and guest clients over local LAN transport, starting map `ai` from
  the lobby. Both reached INGAME and showed the game/CSQC MOTD without the
  WebCore title overlay. Verified pause and return to title after disconnect.
- Ran an isolated before/after font probe with only Windows directories on
  PATH. Old binary: `Couldn't load freetype library.` New binary:
  `FreeType: loaded fonts/IBMPlexMono-Text.otf (IBM Plex Mono)` and
  `FreeType: loaded fonts/IBMPlexSans-Medium.otf (IBM Plex Sans)`.
- Installed the rebuilt executable as `fteqw-world.exe` and `fteqw64.exe`,
  preserving the previous main executable.

Logs, probe configurations, and screenshots: `worldsrc/build/lobby-fonts/`.
