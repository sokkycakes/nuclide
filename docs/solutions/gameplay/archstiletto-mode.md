---
title: "Archstiletto arena mode on FTEW Alley"
date: 2026-09-18
type: feature
module: Arena / RuleC / Player / WebCore
category: gameplay
status: implemented
tags: [quakec, arena, rules, player, hud, ftew]
---

# Playing

Restart the game, create a lobby, choose **Archstiletto**, select **Alley**,
and start. The lobby loads `maps/arch_alley.ftew`. Each player joins, chooses
their challenger hero, and readies up. At least two ready players are needed.

Console alternative:

```text
g_gametype archstiletto
map arch_alley.ftew
```

# Rules

- One boss versus the remaining ready players, up to eight competitors total.
  The roster is fixed at countdown entry; late joins wait for the next match.
  Waiting players use the challenger team and a noncombatant spectator body.
  Hero selection, ready-up and team requests cannot spawn them during countdown
  or a live round; only slot-zero promotion assigns the boss team.
- The boss spawns as the internal `hero_archstiletto_boss`: 100 HP, the current
  axe/pommel/lunge kit, double incoming airborne damage, and no tool stun.
  Boss health does not regenerate during the round, and post-hit invulnerability
  and its translucent flash are disabled. Consecutive hits all count; guard
  mitigation remains active. Normal selectable Arch retains 8 HP and hit immunity.
- Vagrant backstabs deal exactly 12 damage to the boss, including while airborne,
  and reduce movement speed to 30% for two seconds. Repeat backstabs refresh the
  duration; blocked hits do not apply the slow. Normal backstabs remain lethal.
  Every successful Vagrant backstab also starts two seconds of melee recovery
  on Vagrant (all modes); ordinary weapon fire and tools remain available.
  Recovery is networked/predicted, and resets with the next life.
- The boss model is 1.2 times normal size with a dark gray monochrome material
  retaining the original texture detail, red cel-shaded shadow bands, and a thin red outline enabled by default
  (`cg_archBossOutline 0` disables it). Red
  fullbright glints follow both animated eyes, with red Dirge ribbons on motion.
- The WebCore match header replaces scores with a red boss HP bar and numeric
  current/max HP, a count of living challengers in the active roster, and round
  time remaining. Serverinfo feeds every viewer, including waiting spectators.
  The clock holds its final value at round end and resets for the next countdown.
  `WebCoreHud_PushBoss` sends the current values through the native
  `javascript:` stream to `WebCoreHud_ReceiveArena`, with changed-value updates
  and a one-second retry for page loading. The same fields are available in
  `getarena`. The installed plugin does not expose `cvar:` / `get_cvar` queries;
  HUD animation-time queries can also return null. Do not gate this header on
  those reads, and do not clear pushed state when a query returns null.
- The boss role is applied and announced before the first countdown number.
  Everyone is reset at FIGHT, so countdown movement cannot alter round starts.
- Arch spawns on the central platform inside the arena of Alley. Challengers alternate between the red and
  blue spawn platforms, with four separated starts per side. They are a single
  team regardless of spawn color. Normal friendly-fire settings still apply.
- Challengers use `#2F3FB7` for their team color and Secondary/outer clothing;
  Primary/body colors remain each player's own.
- Kill the boss to win as challengers; eliminate all challengers to win as boss.
  Surviving challengers win when the round timer expires. Simultaneous wipes draw.
  A draw ends the boss turn as well; there are no tiebreaker rounds.
- Each boss turn is one elimination round, with one life per competitor. Boss
  duty rotates after that round regardless of the result, including a boss win.
  The next player
  is the queued player whose last boss turn is oldest (FIFO for equal turns).
  This also considers players waiting beyond the current match's capacity.
- A departing competitor voids the match and the director rebuilds the roster.
  Hero changes cannot escape the current role; a boss's selected challenger hero
  is preserved and restored when their boss turn ends.
- Defaults: one round per boss turn, 60 seconds per round (`arena_roundTime`),
  with the shared arena countdown/end delays. The former
  `archstiletto_roundLimit` setting no longer controls this mode.

# Implementation

`base/src/rules/archstiletto.src` builds `base/progs/archstiletto.dat`.
`archstiletto.qc` supplies boss class/spawn policy and asymmetric round results.
The shared director adds variable boss rosters, shared challenger scores,
rotation policy, and optional class/spawn-point hooks; Duel and Freeze Tag
continue using their existing policies.

`hero_archstiletto_boss.def` inherits the current roster Arch, is precached by
this ruleset, and is deliberately absent from selectable hero lists. Combat
reads its `stiletto_arch_boss` marker for the vulnerability/stun/regen exceptions.
The backstab slow uses a networked, predicted timer cleared on respawn; horizontal
velocity is capped while vertical motion is preserved. The boss uses `modelscale`
for visual size with the standard collision hull. Its depth-tested outline uses
the expanded backface shader independently of guard cosmetic settings.
`Tools/stiletto/build_archstiletto_model.py` derives `archstiletto_boss.iqm`
from the current hunter model by replacing only material references; geometry,
joints and animations are preserved. Re-run it after exporting the hunter.
`arch_boss_skin.glsl` supplies the grayscale material with original cutouts.
With cel shading enabled, `models/player/arch_boss_cel` uses the shared
`killer7_skin#ARCH_BOSS` program: the original ramp alpha and band placement
are preserved, with red shadow colour over the charcoal lit surfaces.
`src/client/arch_boss_eyes.qc` attaches glints to measured HD-00 eye offsets and
reuses Dirge's ribbon texture, spline and eight-point history at 30 Hz. Histories
reset on teleport, visibility gaps, death, removal and role changes. First-person
eye effects are hidden; glints and ribbons remain depth-tested and unlit.
FTE tag positions omit entity scale, so the eye adapter scales the entire
socket offset and the boss uses origin-based render scaling (`drawflags` 96). This must be applied after
`RenderFXPass`, which clears those flags; setting it before the pass caused
the body and eyes to use different scaling origins and the eyes to float above
the hat. Glint scale is 0.02 (doubled from 0.01); ribbon half-width stays at 1.44
model units. The most recent size increase affects glints only.
Player model scaling writes the visual `scale` field directly. Generic
`SetScale` also rebuilds collision bounds from `m_internalMins/Maxs`, which can
be zero on clients and overwrite a freshly received hull during boss rotation.
Spawn/respawn standing hulls are linked directly from pmove dimensions as well,
so visual enlargement cannot scale the collision box.
The arena entry and HUD recognize `archstiletto`; no team-select step is added.

`Tools/stiletto/build_archstiletto_alley.py` derives `arch_alley.ftew` from the
current **FTEW** `duel_alley.ftew`, replacing only entities. All four other
sections (materials, meshes, instances and collision) are verified byte-identical,
including both ladder models and the original overview camera. No BSP is used.
Re-run it after exporting the editable Alley scene. Boss origin is `16 48 -328`
(the interior platform surface is Z=-368, with the player hull settling at Z=-332; the outer roof at Z=128 is not a valid play area); side positions derive from the authored red/blue starts.
The existing Duel map is unchanged.

Build gamecode with `Tools/stiletto/build_gamecode.ps1`. It discovers the new
rules module and updates the normal server/client/HUD binaries and FTEW aliases.
The imported Nucleus map was not changed; Alley is the verified playable map.

# Verification

- `python Tools/test_arch_boss_eyes.py`: **18 native assertions** for eye spacing,
  post-filter scale restoration, enlarged ribbon width, head animation, 30 Hz history, view deduplication, stop/teleport cleanup,
  role/death cleanup and first-person suppression. Charcoal materials and red
  motion ribbons were seen in native captures. `--assertions-only` runs without visual captures. Eye glint appearance remains for
  the user to check in-game; visual investigation stopped at their request.

- Full client/server/HUD/rules compilation passed and runtime outputs published.
- Playwright browser fixture checked the boss header at 1440x1080, 960x720 and
  1920x1080: proportional health fill, numeric HP, survivor count, remaining
  clock, zero/death/round reset and mode switching; no browser script errors.
  The fixture rejects arbitrary cvar queries and also tests direct updates
  while `getarena` returns null, including persistence across personal-HUD pushes.
  Native WebCore captures after the bridge fix show the HP bar, survivor count
  and remaining-time clock in the actual game (not just the browser fixture).
- `python Tools/test_archstiletto.py`: **53 real-client assertions**, five local
  clients on FTEW Alley (default `csprogs.dat`, or the hull diagnostic client
  with `--check-hulls`). The fifth client connects during the first live round.
  Covers late connection/hero-pick/queued-swap/console-swap/team-request/repeated-ready
  isolation, live HUD health/survivor/time publication, promotion at the next rotation, one-versus-three,
  expansion to five, shrinking to two, waiting with one, spawn placement and
  separation, visible boss selection during countdown, role/health/scale reset, late queueing, fair rotation, both victory
  conditions, timeout, draw rotation without tiebreakers, and departure recovery. All processes
  exit normally; no arena invariant or VM errors. The eight-slot limit is
  implemented; this integration run exercised at most five competitors.
- `python Tools/test_archstiletto.py --check-hulls`: observes live received
  boss and former-boss collision boxes on five clients before prediction,
  verifying normal 32-by-32-by-72 hulls and scale restoration.
- `python Tools/test_archstiletto_combat.py`: **46 native assertions** covering
  inherited kit, grounded/airborne damage, boss stun/regen/immunity exclusions, ordinary
  Arch damage/regen/immunity, boss model scale, exact grounded/airborne backstab
  damage, slow duration/refresh/reset, movement and momentum caps, blocked hits,
  frontstabs, two-second melee recovery/expiry/reset and blocked-hit exclusions,
  and all nine spawn hulls having clear space and solid floors, plus the boss floor
  at Z=-368 and the enclosing roof overhead.
- `Tools/test_archstiletto_lobby.ps1`: actual lobby availability and successful
  Archstiletto -> Alley handoff. Parses the client arena cvar from the engine log
  as JSON and verifies mode, warmup, local state, four hero choices and boss time.
  Native capture confirms the arena entry connects and presents its controls.
- `python Tools/test_freezetag.py --alley --default-client`: **49 assertions**.
- `python Tools/test_guard_parry.py`: **52 assertions**.
- `python Tools/stiletto/test_parallel_runtime.py --off --no-ui`: production
  Duel starts two competitors and queues the others; all four clients exit cleanly.

A synthetic check of ordinary Arch's tool-punish hit window failed both with
this change and with the boss exceptions removed. It is not counted among the
46 passing checks and was not treated as a new mode regression; that existing
path needs a dedicated in-game investigation. Baseline output is retained in
`worldsrc/build/archstiletto_combat/unchanged-duel-baseline.log`.

Logs: `worldsrc/build/archstiletto/ftew-alley/`,
`worldsrc/build/archstiletto_combat/`, `worldsrc/build/archstiletto-build.log`,
and timestamped `worldsrc/build/archstiletto/lobby-*/` directories.
Captures: `base/arch_boss_center.png`, `base/arch_challenger_side.png`,
`base/arch_lobby.png`, `base/arch_boss_outline_remote.png`. Boss scale and red
outline were visually checked locally and from a challenger with guard cosmetics disabled.

## Arena connection regression (2026-09-18)

Adding boss fields initially passed ten arguments to QC `strcat`, which accepts
only eight. FTEQCC warned that arguments would be ignored but returned success.
The missing time value and closing brace made the arena snapshot invalid JSON;
`getarena` rejected it, leaving the arena UI at "Waiting for arena state...".
Split the construction into two calls, each under the argument limit. The HUD's
direct update path had hidden this malformed shared snapshot during HUD-only
verification. The lobby regression now parses the actual client's complete
snapshot, in addition to checking the server/lobby handoff and native UI capture.
