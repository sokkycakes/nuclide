---
title: "Freeze Tag: 2v2 arena rules and recoverable frozen players"
date: 2026-09-16
type: feature
module: Arena / RuleC / Player / WebCore HUD
category: gameplay
status: implemented
tags: [quakec, arena, rules, player, hud]
---

# Playing Freeze Tag

Restart the game to load the rebuilt client/server programs. Create a lobby,
choose **Freeze Tag**, select **Alley**, and start. Each player joins, chooses
a hero, and readies up. Four ready players form two teams; additional players
wait in the existing arena queue. The winning pair stays for the next match.

Console alternative:

```text
g_gametype freezetag
map ft_alley
```

Lethal damage freezes a competitor at zero health, preserving their body,
hero, equipment and match slot. Movement, attacks, abilities and manual
respawn are blocked. A living teammate within 96 units, with unobstructed
line of sight, thaws the body after three continuous seconds. Leaving range
or losing sight resets progress. Rescue restores hero health in place, with
one second of damage grace. A queued hero choice applies next round, never
as a way to escape a freeze.

An ice-white ring around each frozen player's feet marks the rescue radius
(96 units by default). Teammates stand inside it with clear line of sight to
start thawing. The ring follows the server's radius setting, remains visible
with cosmetic guard effects disabled, and disappears on thaw or when rescues
are unavailable, including sudden death.

If the outline appears but the rescue ring is missing after a restart, check
the deployed client copies: normal launches can use `base/csprogs.dat` even
when `sv_progs` selects `maps/ftew_framework.dat`. An older default client was
found alongside updated `maps/ftew_client.dat` and `maps/parallel_client.dat`;
the default binary lacked `ft_thawRadius`. Rebuilding with
`Tools/stiletto/build_gamecode.ps1` synchronizes all three from current source.
Verify their hashes match and test `python Tools/test_freezetag.py --alley
--default-client` to exercise the normal client filename.

Freeze both opponents to win a round. Simultaneous wipes draw. Default
matches use the existing arena's three-round scoring and sudden-death
tiebreakers. Team members share round points; teammates do not count as
opposing tied leaders. A competitor departing during a live match voids the
result, using the same queue recovery as Duel.

An isolated frozen body automatically recovers at a spawn after 30 seconds,
so an inaccessible body cannot remain stranded indefinitely. A fully frozen
team loses before any automatic rescue can occur.

After the round timer expires, sudden death disables both kinds of thawing.
A damaging hit freezes its target on the next server tick. Players remaining
below the reaper speed threshold for five seconds also freeze. Moving above
the threshold resets that timer.

| Setting | Default | Effect |
| --- | --- | --- |
| `freezetag_roundLimit` | 3 | Regulation rounds before match resolution/tiebreak |
| `freezetag_thawTime` | 3 | Continuous teammate rescue seconds |
| `freezetag_thawRadius` | 96 | Rescue distance in game units |
| `freezetag_autoThawTime` | 30 | Spawn recovery seconds; 0 disables |
| `freezetag_reaperTime` | 5 | Sudden-death stationary grace |
| `freezetag_reaperSpeed` | 100 | Movement speed that clears reaper buildup |
| `arena_roundTime` | 60 | Seconds until sudden death |
| `arena_countdownTime` | 5 | Initial match countdown |

# Implementation

- `base/src/rules/freezetag.{qc,src}` supplies mode policy. `arena.qc` now
  handles 2v2 scoring, leader comparison and winning-team rotation while
  keeping Duel's slot-based behavior. `arena_heroes.qc` shares existing
  entry/hero/queue callbacks with Duel.
- `VFL_INCAPACITATED` is replicated through existing player flags. The
  server's `Incapacitate` input lets RuleC consume a lethal hit before
  `Player::Death` tears down inventory. `Revive`, ordinary spawning and
  spectating clear the status. Shared physics/input suppress all actions;
  the camera treats incapacitation separately from death.
- `exists.LineOfSight` performs traces in the main server VM. FTE's server
  `set_trace_globals` writes main-program globals, so direct RuleC traces
  cannot reliably read the result. The API returns the boolean to RuleC.
- `*ft_frozen` / `*ft_thaw` feed the existing `getarena` snapshot. WebCore HUD
  uses that supported bridge for freeze status/progress, rather than relying
  on unsupported arbitrary cvar queries. It stays within the HUD safe rect.
  The status panel appears only while frozen; there is no permanent mode banner.
- Frozen players reuse the guard's tint and silhouette passes in gray/ice white,
  with twice the outline width (3 world units). The effect remains visible when
  guard effects are disabled and clears on thaw. Third-person camera placement
  uses `IsDead()` so incapacitated players retain their external camera at zero HP.
- `ft_alley` derives from `duel_alley`, with two match starts on each colored
  platform, four neutral warmup starts, a single-player fallback and an observer
  camera. Freeze Tag binds Blue Team (arena team 1) to `info_player_team2` and
  Red Team (arena team 2) to `info_player_team1`, matching the entityDefs' color
  conventions. This applies to every round, queue rotation and automatic thaw.
  Maps without those classes retain deathmatch starts. Previously both teams
  shared all four neutral starts, allowing mixed sides and 3:1 distributions.
  Regenerate its source and
  entity-only BSP variant using `Tools/stiletto/build_freezetag_alley.py`.
  Geometry, lighting and visibility remain the original Alley data.
- `Tools/stiletto/build_gamecode.ps1` discovers the new rules source and
  publishes the rules plus rebuilt server/client/HUD to local runtime paths.
  The rules Makefile also builds it. The packaged playtest distribution has
  not been republished by this task.

# Verification

- Full gamecode build passed. Freeze Tag and Duel rules compile without
  warnings; existing framework warnings remain.
- `python Tools/test_freezetag.py` and `python Tools/test_freezetag.py --alley`:
  **35 assertions each**, five real local clients, respectively native FTEW
  and shipped BSP geometry. Covers four-player gate, teams, queue overflow,
  actual lethal damage, frozen movement, respawn/hero bypass attempts,
  repeated kills, enemy proximity, solid-obstacle rejection, interrupted and
  completed rescue, hero health, auto-thaw, team scoring, round reset, queued
  hero application, pair retention, challenger promotion, frozen departure,
  void recovery, sudden-death entry/no-rescue, and simultaneous draw.
- `Tools/test_freezetag_lobby.ps1`: actual lobby catalog availability,
  successful Freeze Tag → `ft_alley` handoff, and rendered arena entry.
- `python Tools/stiletto/test_parallel_runtime.py --off --no-ui`: production
  Duel still starts two competitors, queues two others and publishes its HUD.
- `python Tools/test_guard_parry.py`: **52 native assertions** passed after
  the shared player changes.
- Inspected real engine captures of the frozen HUD and Freeze Tag entry.
- Visual follow-up: rebuilt gamecode and inspected normal, guard, frozen and
  thawed captures on `ai`, plus healthy/frozen HUD captures in Freeze Tag.
  Captures are under `worldsrc/build/freezetag/visuals-ai/` and `visuals/`.
- Team spawn follow-up: Alley passes **45 assertions**, including matching
  colored sides and no overlapping players on initial/next rounds, winning-pair
  rotation and replacement matches, plus both teams' automatic thaw positions.
  The test requires the full assertion count so map-specific checks cannot be
  silently skipped. All 16 non-entity BSP lumps remain byte-identical to Alley.
  The native-world fallback also passes its **35 assertions** with no team starts.
- Rescue ring follow-up: Alley passes **49 assertions**, adding authoritative
  radius publication, live setting changes/restoration and sudden-death hiding.
  Inspected a teammate's real-client captures with guard FX disabled:
  `base/ft_rescue_ring.png` and `base/ft_rescue_thawed.png`.
  A focused guard visual regression passed all 11 captures with doubled action
  spacing, including release cleanup in both camera modes. The faster depletion
  harness did not pass its transition/pixel thresholds on this run; its output
  is preserved in `worldsrc/build/freezetag-ring-guard-test.log`.
- Default-client deployment correction: `--alley --default-client` passes
  **49 assertions** with a visibly rendered teammate rescue ring. All three
  deployed client binaries match the freshly compiled output. Hashes, logs and
  captures: `worldsrc/build/freezetag/alley-default-client/`.

Artifacts: `worldsrc/build/freezetag/`, `worldsrc/build/freezetag-build.log`,
`base/ft_frozen.png`, and `base/ft_lobby.png`.
