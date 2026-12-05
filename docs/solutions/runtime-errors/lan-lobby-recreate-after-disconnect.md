---
title: LAN lobby shows stale zero-player state after disconnect and rehost
date: 2026-09-15
category: runtime-errors
tags: [engine, lobby, lan, disconnect, webcore]
---

## Symptoms

After leaving a game without exiting the process, creating another LAN lobby
could open an unusable lobby page with zero players. Another window on the same
PC could also fail to host because the previous lobby still owned its UDP port.

## Causes

- The title backdrop starts a two-slot coop server. Ordinary game networking
  binds 27500 and falls back to 27501 for the second process on the same PC.
  That second background server occupies the default lobby port even with no
  lobby open. This was confirmed in the user's two running title-screen
  processes: the first owned UDP 27500 and the second owned UDP 27501.
- Gameplay disconnect did not close the separate lobby session/transport.
- `Lobby_Close()` emitted its close event while the session was still active,
  then cleared the session without publishing the inactive snapshot. A failed
  socket bind could therefore leave the UI reading an active, empty CREATING
  session even though the actual session had already closed.
- Both title menus treated an accepted console command as successful creation
  and immediately opened the lobby page. The engine's direct create/menu
  commands likewise lacked failure/inactive guards.

## Fix

Canonical engine source is under
`workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/`:

- `common/net_wins.c`: `NET_InitServer()` keeps non-dedicated `sv_background`
  maps on the internal loopback connection regardless of their player-slot
  count. The flag is read before Nuclide worldspawn consumes and resets it.
  Subsequent gameplay therefore opens the configured external listeners.
- `common/lobby_session.c/.h`: track attachment to actual gameplay; close that
  session on disconnect; publish cleared state after close, including the
  cwd-local diagnostic mirror; publish a readable creation failure.
- `client/cl_main.c`: explicit `disconnect` closes even a pregame session or
  pending handoff. Internal disconnects used by `connect`/initial map setup
  preserve the lobby until a real gameplay connection has attached.
- `client/m_webcore_menu.c`: failed creation and inactive sessions cannot open
  the lobby page.
- Both `base/data/web/title-menu/` and `title-menu-v2/`: creation waits for a
  host seat in the engine snapshot. Failure stays in Create Lobby with an error
  and enabled retry buttons. Closing the dialog cancels pending navigation.

`Tools/stiletto/fix_lobby_reuse.py` applies the engine changes reproducibly and
preserves the original source under `worldsrc/build/lobby-reuse/source-before/`.
`Tools/stiletto/fix_lobby_background_ports.py` applies the backdrop listener fix,
with its source backup under `worldsrc/build/lobby-background/source-before/`.

## Verification

- Client and dedicated server builds passed.
- `python Tools/stiletto/test_lobby_background_ports.py --before` reproduced
  the title-screen collision with the previously installed executable. Two
  real `background02` maps occupied adjacent private test ports 28980/28981,
  and creating a LAN lobby failed despite there being no existing lobby.
- `python Tools/stiletto/test_lobby_background_ports.py` verifies those ports
  remain free with both backdrops loaded, then exercises lobby creation, a
  two-player match, disconnect, both backdrops loading again, swapped hosting,
  and a second match. Uses real server/client gamecode with rendering disabled.
- `python Tools/stiletto/test_lobby_reuse.py`: two persistent headless clients
  loaded the real gamecode, started a match, disconnected, swapped host roles,
  rejoined the new two-player lobby, and loaded a second match. Both published
  inactive state on disconnect. The headless renderer was selected explicitly
  with `vid_renderer headless`; `-headless` alone does not select it here.
- `python Tools/stiletto/test_lobby_reuse.py --pregame`: a second host attempt
  while the first owned the port published inactive state with a useful error.
  After the first host disconnected, the same second process hosted successfully
  and accepted the first process as its guest, showing 2/16 players.
- `python Tools/stiletto/test_lobby_create_ui.py`: both title-menu versions ran
  in the shipped WebCore DLL. Failed creation stayed in the dialog; retry opened
  the lobby only after successful creation; leaving the dialog prevented stale
  delayed navigation. The failure message was rendered and inspected.

Artifacts: `worldsrc/build/lobby-reuse/{after,pregame,ui}/`.
Backdrop-specific before/after evidence: `worldsrc/build/lobby-background/`.

The original reuse test disabled title backdrops and used separate test ports;
it did not cover the default-port collision. The backdrop regression above is
required coverage for this issue.

The graphical version of the gameplay regression stalled in terrain/model
batch rendering on the FTEW lab map, including before this lobby fix. Sampling
the guest thread found `Terr_DrawTerrainModel` called from `BE_GenModelBatches`.
That separate rendering issue was subsequently fixed; see
[FTEW joining-client render freeze](ftew-joining-client-render-freeze.md).
The original lobby lifecycle coverage above uses headless clients; the later
`test_lobby_reuse.py --render --parallel` regression also passes with OpenGL.

## Published build

Updated `fteqw64.exe` from the validated `fteqw-world.exe`; hashes matched.
Previous executable:
`worldsrc/build/lobby-reuse/before-publish-20260915-030126/fteqw64.exe`.
The subsequent backdrop fix was also published to `fteqw64.exe`, with SHA-256
`7A2AF09E0D223AC91EF9A9E7C4AAB1C324973978454601CDA467AE2770C76806`.
Its previous executable is preserved at
`worldsrc/build/lobby-background/before-publish-20260915-031743/fteqw64.exe`.
Close **all** already-running game windows and reopen them to load the updated
engine. An older second window can continue holding the lobby port even after
the first window has been restarted.
