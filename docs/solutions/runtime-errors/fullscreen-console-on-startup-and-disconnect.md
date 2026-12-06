---
title: Fullscreen console on startup and disconnect
date: 2026-09-14
category: runtime-errors
tags: [engine, menu, startup]
---

## Cause

FTE's `con_stayhidden` cvar defaults to `1` in `engine/client/cl_screen.c`,
but `QUAKEOVERRIDES` in `engine/common/fs.c` explicitly sets it to `0`.
Our `base.fmf` selects `GAME quake`, so checking only the cvar declaration
misses the effective startup value. A runtime probe confirmed it was `0`.

With that value, `SCR_SetUpToDrawConsole()` activates a fullscreen console
when disconnected and idle. Escape then opens the title menu. This is an
active console, distinct from the renderer's console-background fallback.

## Fix

Set `con_stayhidden 1` in `base/autoexec.cfg`, after the engine's compatibility
defaults and saved configs. This selects the menu for idle/disconnected states
while retaining explicit console access. No engine rebuild is required.

## Verification

Ran the installed `fteqw64.exe` using `base.fmf`, with config saving disabled.
Confirmed the effective value is `1`; captured the title menu after startup
without sending Escape, loaded local map `ai`, disconnected, and captured the
title menu again. Invoking `toggleconsole` afterward displayed the normal
half-height console over the title menu. The process reached its scheduled
completion marker and exited successfully.

Artifacts: `worldsrc/build/console-startup/`.
