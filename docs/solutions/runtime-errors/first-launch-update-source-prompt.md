---
title: Disable first-launch FTE update-source prompts
date: 2026-09-14
category: runtime-errors
tags: [engine, menu]
---

FTE opened an "Enable update source" dialog on fresh installs because
`pkg_autoupdate` defaulted to `1`. The cvar is read-only from ordinary configs;
its persisted value comes from `set updatemode` in the root `installed.lst`.

In the canonical `workspace/fteqw/engine/client/m_download.c` and its
`_worktrees/webcore-cpu-renderer/` counterpart:

- Default `pkg_autoupdate` to `0`, independently of local plugin discovery.
- Return false from `PM_AreSourcesNew()` while updates are off, including for
  manifest sources (which previously bypassed the update-mode check).

Users can still explicitly enable sources and updates in the downloads menu.
Existing installations retain their saved update preference; the local runtime's
`installed.lst` was switched to mode `0`. Do not ship a developer's installed list.

Built with `Tools/stiletto/build_engine.sh` and installed the resulting binary as
both `fteqw-world.exe` and `fteqw64.exe`, preserving the previous main executable.
A headless client boot with an isolated basedir, no existing `installed.lst`, and
a manifest update source exited successfully. Its console reported
`"pkg_autoupdate" is "0" (default)`, `<1 sources, 0 enabled>`, and the scheduled
completion marker. Logs: `worldsrc/build/update-prompt-fresh/`.
