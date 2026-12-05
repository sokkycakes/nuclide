# Parallel Play

## Try it

Restart the game, create a lobby, choose **Duel**, and select **Parallel Lab**
(`duel_parallel_lab`). Open **Lobby Options** and turn **Parallel Play** on.
Start the game. Players choose a hero and ready up as usual; ready players are
paired into separate copies of the arena. Turning the option off before the
next start restores the ordinary shared Duel and its queue.

The host owns the setting. It is stored in the lobby's settings, synchronized to
guests (including late joiners), and applied at game start. A new lobby defaults
to off. Changing it clears ready votes. The switch does not change a running map.

## Scope

- Duel and native `.ftew` maps. BSP and raw `.map` selections are blocked at lobby
  start when Parallel Play is on; the lobby explains how to proceed.
- Eight reusable duel instances, created on demand around the original freeplay
  map. Each contains the same selected arena. Extra ready players wait for capacity.
- Independent participants, scores, countdowns, round resets, sudden death,
  match results, and per-player HUD/music state.
- Instance collision/visibility groups, damage and trigger guards, scoped output
  names and effects, and spectator target filtering. Leaving releases the slot;
  a replacement can queue with the remaining opponent during match-end cleanup.
- Translated geometry and entity origins; no rotation, scaling, or file format
  change. Static render/collision resources are shared. Live entity state is not copied.
- Falling outside an arena's padded bounds counts as a death in that match.

This first version targets separate network clients. Split-screen and MVD
recordings are not supported by FTE's visibility dimensions. Sky/environment
settings remain world-wide. Maps should use arena-local native entities and
connections: global MapC/AddonC scripts are not instantiated or sandboxed, and
cloned outputs cannot address the global `!rules` delegate. Arbitrary global
scripts and every hero-specific effect have not been independently certified.

The selectable lab is a single authored scene, not a map containing baked arena
copies. Its two spawns face opposite sides; its trigger/light connection provides
a small local I/O example.

## Organization

| Layer | Responsibility |
| --- | --- |
| `base/src/rules/arena.qc` | Explicit match contexts and the existing match state machine |
| `base/src/rules/arena_session.qc` | Pair allocation, capacity queue, per-match ticking |
| `base/src/rules/duel.qc` | Duel policy, hero rules, per-match sudden-death data |
| `src/server/ParallelPlay.qc` | Template capture, placement, entity creation, ownership and reset |
| `src/server/api_func.h` | Stable RuleC-to-server instance API |
| `src/client/webcore_arena.qc` | Per-player arena state projection; original serverinfo path when off |
| Lobby UI and FTE lobby bridge | Host setting, replication, map eligibility and start handoff |

Server-owned `*arena_id` selects the match. `*pp_arena_*` userinfo projects its
HUD fields. Instance and generation fields are allocated by the main progs,
before RuleC loads. Reset invalidates old generations, removes instance-owned
transient entities, and rebuilds authored entities with fresh local names.
Player inventory is cleaned through the player lifecycle to preserve linked-list
integrity. Failed instance creation rolls back and is not retried every frame.

## Validation

- Compiled the server, client, and Duel modules with FTEQCC.
- Native WebCore render/input test: switch On/Off, reflected state, old-engine
  capability guard, unsupported ruleset, host/guest permissions, existing menus.
  Screenshot: `worldsrc/build/parallel/ui/parallel-play-settings.png`.
- Native plugin tests: valid On/Off commands and rejection of invalid/injected values.
- Real host and guest: repeated setting changes, late-join synchronization,
  guest authority rejection, and handoff into `duel_parallel_lab.ftew`.
- Four real clients with Parallel Play on: two live matches, grounded players on
  both translated worlds, same-arena damage allowed, cross-arena damage blocked,
  separate scores/HUD, isolated resets and void deaths, leave and rejoin.
- Four real clients with it off: one live match, two queued players, original HUD.

Evidence is under `worldsrc/build/parallel/`: `server-on.log`, `server-off.log`,
`lobby/result.json`, compiler logs, and `plugin-build.log`. Existing asset warnings
(including the Vagrant model precache and missing break-model index) remain;
these are not Parallel Play isolation checks.

## Reproduce / build

`Tools/stiletto/compile_map.ps1` compiles sources from their correct include directory.
Build `base/src/server/progs.src`, `base/src/client/progs.src`, and
`base/src/rules/duel.src` together. The core pair must also update the editor aliases
`base/maps/ftew_framework.dat` and `base/maps/ftew_client.dat` if those launch paths
are in use.

`Tools/stiletto/install_parallel_engine.py` applies the lobby changes to the
canonical `workspace/fteqw/_worktrees/webcore-cpu-renderer` tree. Build it with
`Tools/stiletto/build_engine.sh` (and `--server` for dedicated), and build/test the
plugin with `Tools/stiletto/build_parallel_plugin.sh`.

The authored demo is `worldsrc/maps/duel_parallel_lab.tscn`, exported by the existing
`addons/stiletto_tools/cli.gd` exporter to `base/maps/duel_parallel_lab.ftew`.

Compile `Tools/stiletto/parallel_probe.qc` to `base/progs/parallel_probe.dat`; stage
the core pair as `base/maps/parallel_framework.dat` and `parallel_client.dat`.
Run `python Tools/stiletto/test_parallel_runtime.py`, then the same command with
`--off`. `python Tools/stiletto/test_parallel_lobby.py` tests the native lobby,
and `python Tools/test_webcore_lobby.py` exercises the actual WebCore UI.

For direct dedicated-server use, set `g_gametype duel`, `g_parallelPlay 1`,
`sv_bigcoords 1`, `deathmatch 1`, and sufficient `maxplayers`, then load a supported
`.ftew` map. Set `g_parallelPlay 0` before loading the next map to disable it.
