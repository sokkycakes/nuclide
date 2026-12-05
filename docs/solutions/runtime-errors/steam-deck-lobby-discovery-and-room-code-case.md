---
title: Steam Deck lobby discovery, room-code timeout, and LAN map handoff
date: 2026-09-16
category: runtime-errors
tags: [lobby, networking, webcore, engine]
---

The Deck running the Windows playtest through Proton Experimental could not
find the PC in the LAN list, and room-code joining failed. The user confirmed
that `lobby_join 192.168.1.241:27501` connected and the PC listed the Deck.
That establishes working cross-device lobby UDP; it does not test gameplay
handoff or an internet connection between different networks.

## Causes and fixes

- WebCore's refresh calls `CL_QueryServers` without initializing the legacy
  browser's master list. Its explicit probe contacted only localhost. The
  canonical engine now also sends a broadcast to the configured lobby port.
- Both title menus read discovery results only immediately after refresh.
  They now collect replies for three seconds, preserve the selected row, and
  stop polling when closing/joining. Deferred bridge calls use animation frames
  so they execute within WebCore's host update context.
- Hosts generate six-digit uppercase hexadecimal codes, while joining passed
  lowercase input through to a case-sensitive broker path. The engine now
  normalizes generated hexadecimal codes, preserving other identifiers/URIs.
- Empty-list text now points to the host PC's LAN address, instead of recommending
  localhost for connections from another machine.
- ICE mDNS used the default multicast interface. On this multi-adapter PC,
  queries and replies did not reach the Deck through Ethernet. The engine now
  joins and sends on each available IPv4 interface from its ICE sockets,
  retaining private-address masking and the existing encrypted transport.
- LAN gameplay handoff advertised the first interface, which could be a
  link-local IPv6 address with a host-local scope or a virtual adapter. Clients
  now keep the accepted lobby peer's address and use the advertised gameplay
  port. Hosts prioritize the IPv4 game listener for LAN sessions, since IPv4
  and IPv6 listeners can have different ports.

The console command `lobby_join` only connects the transport. Run
`menu_webcore_lobby` to display the UI after manually connecting; the title-menu
Join action already issues both commands.

## Evidence

- The PC's running `fteqw64.exe` has an enabled private-network firewall allow
  rule. Queries to both localhost and its Ethernet IP received lobby replies.
  No firewall settings were changed.
- Before: `test_lobby_discovery.py --exe fteqw64.exe` captured only localhost.
  After: `--exe fteqw-world.exe` captured localhost and a LAN broadcast. On this
  multi-adapter PC, the observed broadcast source was its VirtualBox adapter;
  this test proves broadcast transmission, not delivery through every adapter.
- Follow-up: Deck hosting worked through a direct console join, but its lobby
  was absent from the PC list. Requiring the Ethernet source in the discovery
  test reproduced a remaining defect: the limited broadcast only used
  VirtualBox. `fix_lobby_broadcast_interfaces.py` now uses Winsock's interface
  list and real netmasks to send a directed broadcast to each active IPv4
  subnet from the existing poll socket, retaining the reply path. It skips
  loopback and point-to-point links and falls back to the original broadcast
  if interface enumeration or all directed sends fail. After rebuilding,
  `test_lobby_discovery.py --require-source 192.168.1.241` passed and captured
  the physical Ethernet source as well as the virtual interfaces. A direct
  probe also received the real Deck's correctly marked `lobby=1` response.
- With the user keeping the Deck lobby open,
  `test_lobby_live_discovery.py --expect-host 192.168.1.233:27501` passed:
  the real native WebCore `gethostcache` returned the Deck's lobby. The fixture
  quits only after finding that exact address; otherwise the test times out.
- Before: normal online room-code joining passed; lowercase joining failed.
  After: `test_online_lobby.ps1 -LowercaseRoomCode -Exe fteqw-world.exe` passed,
  including two named players and a 12-second heartbeat stability check.
- `test_lobby_create_ui.py` passes for both native WebCore title menus: creation
  failure/retry, canceled navigation, delayed LAN response, preserved selection,
  Join opening the lobby, and polling cancellation.
- The real Deck timed out joining diagnostic room `1785EB` before the multicast
  fix. After rebuilding the PC host, the same Deck build joined room `86EC24`.
  The user confirmed success; host logs independently recorded mDNS traffic
  from the Deck, a connected ICE session, and the admitted lobby participant.
- `test_lobby_lan_handoff.py --address 192.168.1.241` reproduced the original
  bracketed link-local IPv6 target with the old engine. With the fixed engine,
  two native clients joined through the PC's LAN address and the guest loaded
  gameplay at `192.168.1.241:29094`. This checks actual post-handoff client
  initialization, not just the lobby connection.

The reproducible engine edits are `Tools/stiletto/fix_lobby_network_discovery.py`
and `Tools/stiletto/fix_lobby_peer_routes.py` (the latter applies both). They
are supplemented by `Tools/stiletto/fix_lobby_broadcast_interfaces.py` for
multi-adapter LAN discovery. The broadcast interface API is documented in
[Microsoft's INTERFACE_INFO reference](https://learn.microsoft.com/en-us/windows/win32/api/ws2ipdef/ns-ws2ipdef-interface_info).
These scripts
target `workspace/fteqw/_worktrees/webcore-cpu-renderer` and back up the
previous sources under `worldsrc/build/lobby-network/source-before/`.
The rebuilt engine is installed for subsequent launches; an already running
game retains its old executable until restarted. Playtest packages are local;
the public update feed is not published by this fix.

Room-code joining and PC discovery of a Deck-hosted LAN lobby are verified
with the actual Deck over the same LAN. Joining between different internet
networks and Deck gameplay handoff remain device-validation checks. The handoff fix runs
on the client, so update the Deck as well as the PC before testing map loading.
