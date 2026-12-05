---
title: "Arena bots: auto-join + Stiletto fighting brain (phases 1-2)"
date: 2026-09-29
type: feature
module: "botlib / Arena director / Duel rules"
category: gameplay
status: implemented
affected_runtime: FTEQW-SSQC, FTEQW-RuleC
tags: [quakec, bots, arena, duel, stiletto]
---

# Playing

Double-click **`play-duel-vs-bot.cmd`** (optional args: `<map> <hero>`, e.g.
`play-duel-vs-bot.cmd duel_terraces_counter.ftew collier`). It hosts a Duel on
`duel_terraces_counter.ftew` with `bot_minClients 2`, so one bot joins as soon
as the map is up. Open the Arena Menu (M), pick a hero and READY; the bot has
already readied itself, so the countdown starts immediately.

Console equivalents while hosting any arena mode:

```text
addBot marco          // any profile name from base/scripts/bots.txt
bot_minClients 2      // auto-fill to N clients (-1 = untouched)
kickAllBots
bot_hero vagrant      // hero id, or "random" (draws from bot_heroPool)
bot_skill 2           // 1 slow / 2 medium / 3 fast reactions + tighter aim
bot_stiletto_debug 1  // console trace of targets, throws, melee, arena state
```

# What was built

## 1. Server-side join flow (`base/src/rules/arena_bots.qc`)

Bots never see the WebCore class selector, so the director walks them through
the join flow itself. `ArenaBots_Frame()` (called from Duel's
`CodeCallback_FrameStart`) runs twice a second and, for every `is.Bot()` player
that is not a competitor or a spectator: ensures a valid team, records a hero
pick through `Hero_TrySelectEx(pl, hero, false)`, calls `Arena_SetReady` during
WARMUP (`bot_autoReady`), then `Arena_EnsureFreeplay` for the warmup body.
`CodeCallback_PlayerSpawn` short-circuits to `ArenaBots_OnPlayerSpawn` for bots
instead of stuffing `showClassSelectionMenu`.

Losers drop back to NOTREADY at match end and the same tick re-readies them, so
bot-vs-bot matches loop indefinitely (verified on a dedicated server: WARMUP →
COUNTDOWN → LIVE → ROUND END → MATCH END → WARMUP with two Vagrant bots).

Only `duel.src` includes `arena_bots.qc` today. Freeze Tag / Archstiletto need
the same two hooks (`ArenaBots_Frame()` in their FrameStart and the bot branch
in their PlayerSpawn) when bots are wanted there.

## 2. Fighting brain (`src/botlib/StilettoBot.qc`)

`ncBot` is already in every player's inheritance chain
(`ncPlayer → ncClient → ncBot`), and `ncPlayer::ServerInputFrame` calls
`RunAI()` for `CLIENTTYPE_BOT`. `ncBot::RunAI` now defers to
`StilettoRunAI()` whenever the classname starts with `hero_`
(`bot_stiletto 1`, default), so the stock Half-Life deathmatch brain still runs
for plain `player` games.

Per frame the brain:

- scans for the nearest valid enemy on a skill-based reaction timer (alive,
  solid, `DAMAGE_YES`, not `VFL_FAKESPEC`; teams respected only when the
  `teamplay` cvar is set, since Duel keeps both fighters on internal teams);
- picks a goal: visible enemy → last-seen position (4 s memory) → roam between
  `info_player_deathmatch` spawns ≥384 units away (or `Route_SelectDestination`
  when the map has more than three waypoints). Constant motion keeps the Duel
  reaper off it;
- steers with an orbit strafe at `bot_stiletto_orbit` (260) that re-rolls
  direction every 0.6–1.5 s and flips on taking damage; presses in inside melee
  reach;
- jumps: ledge hop when the goal is >40 up and <420 away, dodge hops while in
  a fight, wall jump when `VFL_STILETTO_WALL` and the goal is above, air dash
  (fresh jump press while airborne with `m_stilettoAirDodgeCharges`) to close or
  dodge, stuck recovery (speed <60 for 0.45 s → hop, flip strafe, drop goal).
  Jump is always a one-frame tap because the movement code is edge-triggered;
- aims with a lerped view, thrown-weapon lead (1100 u/s, 0.8 gravity) and
  skill-scaled wobble;
- attacks through the same input bits humans use: `INPUT_MELEE` inside
  `bot_stiletto_meleeRange` (80) when facing, `INPUT_PRIMARY` between
  `bot_stiletto_rangedMin/Max` (140–900) on a ~2 s cadence, optional
  `INPUT_HERO_TOOL` tap with `bot_stiletto_useTool 1` (off by default);
- when dead, taps PRIMARY on alternating frames so
  `CodeCallback_PlayerRequestRespawn` fires (the director decides whether that
  becomes a freeplay spawn or a wait for the next round).

`ncPlayer::Pain` does not chain to `ncBot::Pain`, so hits are detected by a
health drop inside the brain (`m_stbLastHealth`).

`Bot_AddBot_f` no longer refuses to add bots on maps without waypoints; it
warns and lets the line-of-sight brain handle it (`duel_terraces_counter.ftew.way`
has a single node).

## 3. Files touched

- `src/botlib/Bot.h` – `m_stb*` state, `StilettoBotEnabled/StilettoRunAI/...`
- `src/botlib/Bot.qc` – field init, RunAI hand-off
- `src/botlib/StilettoBot.qc` – new brain (SERVER only)
- `src/botlib/profiles.qc` – waypoint requirement relaxed to a warning
- `src/shared/include.src` – includes `StilettoBot.qc` after `Bot.qc`
- `base/src/rules/arena_bots.qc` – new; `duel.src` lists it before `duel.qc`
- `base/src/rules/arena_heroes.qc`, `duel.qc` – hooks
- `play-duel-vs-bot.cmd` – launcher
- rebuilt: `base/progs.dat`, `base/progs/duel.dat` (previous binaries kept as
  `*.bak-bots-20260928`). `csprogs.dat` was not rebuilt; the shared changes are
  all under `#ifdef SERVER`.

# Verification

Compiled with fteqcc built from `ThirdParty/fteqw/engine/qclib` (the shipped
`Tools/fteqw-linux-extract/fteqcc64` needs glibc 2.38). Ran a dedicated
`fteqw-sv64` (same tree, with `getsurfacenearpoint` stubbed because dedicated
builds have no surface meshes — that is a stock-engine limitation, not a game
bug) on `ai.bsp` with `bot_minClients 2 bot_hero vagrant`: both bots joined as
`hero_vagrant`, readied, the match cycled through all states repeatedly, and
both traded knife throws and melee hits (health deltas in the log). The
`.ftew` maps cannot load in the stock dedicated engine, so the terraces map
still needs a human playtest with `fteqw64.exe`.

# Phase 2 (2026-09-29)

- **Guard / parry reads.** Every 0.05 s the brain scans for projectiles
  (`projectile_*` classnames, or owned flying/tossed bboxes) whose velocity
  closes on the bot within ~56 units of miss distance, and for an enemy inside
  their melee reach + 48 facing us. Projectile reads are exact (ETA = distance /
  speed); melee reads are a skill-scaled gamble (15 / 30 / 50 %) and are skipped
  when the bot's own swing is ready, so two melee bots trade instead of
  turtling. Guard goes up `bot_stiletto_guard_lead`-ish seconds before impact
  (0.30 / 0.16 / 0.09 by skill; the perfect-parry window is the first 0.1 s), is
  held via `HeroActions_SetGuardHeld` for ≤0.6 s, faces the threat so the
  directional block counts, and has a cooldown (longer after melee guesses).
  With no guard HP left the bot only guards when a parry is plausible.
- **Hero tools** (`bot_stiletto_useTool`, default on), driven off the hero's
  `hero_tool` def key:
  - *warpknife* (Vagrant): throw at 220–800 when facing; once it is out, press
    again to phase-charge when it stuck in the enemy, or teleport when it stuck
    in the world near them while we are far away.
  - *lunge* (Archstiletto): hold 0.45 s (≤400 u) or 0.9 s (further) at 180–620
    and release toward the target; respects `m_stilettoLungeCooldown`.
  - *grapple* (Collier and any default hero): fire at a point 48 above the enemy
    when they are >110 higher or >520 away, ride it 0.5–0.8 s while keeping the
    view on the anchor, release for the hop; needs a grapple charge.
- **Per-hero kits** via `StilettoBot_HeroKit(classname)`: melee reach table
  (Collier 60, Vagrant 80, Arch 115, Juliet none; `bot_stiletto_meleeRange`
  overrides), Collier fires the revolver on a 0.5 s cadence and taps RELOAD on
  an empty clip, Archstiletto swings the axe (PRIMARY) inside 128 plus the
  pommel melee, Juliet runs a charge state machine: PRIMARY starts a rooted
  charge, the tier is chosen by distance (dart <0.25 beyond 600, mid 0.3,
  near 0.6, full orb 0.88 inside 220 — higher charge = slower, shorter orb),
  PRIMARY again fires with movement held neutral (the pmove charge code runs
  first and turns any wish into a dodge dash that stores the charge), a
  projectile read while rooted dodge-cancels, and a stored full orb is carried
  in to <260 before firing. Juliet keeps range unless carrying a full orb.
- **Goomba stomps** (`bot_stiletto_stomp`): airborne with the enemy >80 below
  and <220 away → pure xy pursuit and no air dash; on a ledge with them >120
  below → hop off toward them; enemy >64 above, <96 away and falling → hard
  sidestep.
- **Freeze Tag / Archstiletto** now include `arena_bots.qc` and call
  `ArenaBots_Frame()`. Bots ready in any arena state (mid-match readies queue
  for the next matchup, so a third Archstiletto challenger joins the next
  round). Frozen (`VFL_INCAPACITATED`) enemies are ignored; with no enemy in
  sight a bot walks to the nearest frozen teammate and stands on them to thaw.
- **Team filtering** asks the rule delegate (`IsTeamplay()`, i.e. the
  `teams` serverkey) instead of the classic `teamplay` cvar, which the
  launchers set to 0. Every arena mode registers teams, so challengers no
  longer knife each other in Archstiletto and duel warmup (everyone on the
  waiting team) is quiet until the countdown. `play-arch-vs-bots.cmd [map]
  [bots] [hero]` hosts a boss match; boss mode seats at most 8 per matchup.
- `bot_spawner_think` skips player-class entities that are not clients and logs
  its counts under `bot_developer 1`.

Soak results (dedicated, `ai.bsp` / `aerowalk.bsp`, 90–110 s each): Vagrant,
Collier, Archstiletto and Juliet mirror duels all land hits and cycle rounds;
a 4-bot random-pool Freeze Tag 2v2 and a 3-bot Archstiletto rotation both run
end to end; grapples fire on aerowalk's height (needs `+set sv_playerslots 16`
on a stock dedicated server or `spawnclient()` fails after two bots).

# Known gaps / next phases

- Warmup freeplay puts everyone on the waiting team, so friendly-fire rules
  make bots harmless until the countdown, same as human warmup.
- Melee guard reads are guesses (inputs are invisible); no EX/groove action
  use yet; no Juliet double-jump/dash-as-mobility beyond dodge cancels.
- No grapple/wall-jump waypoint links and no `.way` graphs for the arch/terraces
  maps (phase 3); vertical movement is purely reactive.
- `bot_hero random` draws from `bot_heroPool` ("collier vagrant archstiletto
  juliet"); a hero not in the team roster is rejected by `Hero_TrySelectEx`.
