---
title: Arena map name stays at Connecting on remote clients
date: 2026-09-18
tags: [webcore, arena, client]
---

The arena screen could display `Connecting...` for the map while the other
arena state worked. `WebCoreArenaUI_Publish` queried `serverinfo.GetString("mapname")`,
which can be empty on a remote client. The page uses `Connecting...` whenever
the snapshot's `map` field is empty.

Publish the CSQC `mapname` global instead. FTE initializes it from the server's
`map` key, with the client's world model name as a fallback, before `CSQC_Init`
(`workspace/fteqw/engine/client/pr_csqc.c`, relative to the parent workspace).
This also avoids relying on a local server's map cvar.

Validation: compiled the full client successfully with FTEQCC and synchronized
`base/csprogs.dat`, `base/maps/ftew_client.dat`, and `base/maps/parallel_client.dat`;
verified their SHA-256 hashes match the compiled output. Live remote-client
visual verification remains to be done. Reload the map/server to offer the new
client program, then reconnect clients.
