/*
 * Copyright (c) 2026 Marco Cawthorne <marco@icculus.org>
 *
 * Permission to use, copy, modify, and distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF MIND, USE, DATA OR PROFITS, WHETHER
 * IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING
 * OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
 */

#ifndef ARENA_H
#define ARENA_H

/* =========================================================================
 * Arena match director (shared RuleC include)
 *
 * A mode-agnostic round/match state machine for arena gamemodes. Each arena
 * gamemode is a thin rules progs that #includes this file (alongside
 * shared.qc) and configures it from CodeCallback_StartGameType:
 *
 *     Arena_Configure(match, ARENASHAPE_1V1, ARENAPROMO_WINNERSTAYS, roundLimit);
 *     Arena_SetHooks(match, Hook_RoundStart, Hook_PlayerDeath, Hook_RoundWinTest,
 *                    Hook_RoundEnd, Hook_SuddenDeath, Hook_SuddenDeathTick,
 *                    Hook_PlayerPain);
 *
 * The mode's CodeCallback_* entry points delegate up to the director's
 * Arena_* dispatchers. Arena owns the lifecycle, participation, roster,
 * results, and broadcast. Mode policy (one-hit sudden death, reaper, boss
 * pick, asymmetric win tests) lives in hooks — never by writing g_arena[match].State
 * or *arena_state from the mode.
 *
 * The director never ends the map between matches (no game.EndMap*); it runs
 * multiple matches per map load.
 *
 * --- Hook contract -------------------------------------------------------
 *  void(int)                          Hook_RoundStart        - LIVE/tiebreaker
 *                                                         round setup
 *  void(int match, entity victim, entity atk) Hook_PlayerDeath - a competitor died
 *  int(int)                           Hook_RoundWinTest      - 0 ongoing, -1 draw,
 *                                                         else winning slot (1based)
 *  void(int)                          Hook_RoundEnd          - round resolved
 *  void(int)                          Hook_SuddenDeath       - SUDDEN_DEATH entry
 *  void(int)                          Hook_SuddenDeathTick   - SUDDEN_DEATH per-frame
 *  void(int match, entity victim)             Hook_PlayerPain        - competitor pain/damage
 * Every hook is optional; the director null-guards each call. A mode that
 * registers no Hook_RoundWinTest falls back to a generic alive-count test.
 *
 * Hypothetical boss/VSH mode using only this public API:
 *   Arena_Configure(match, ARENASHAPE_BOSS, ARENAPROMO_WINNERSTAYS, roundLimit);
 *   Arena_SetHooks(match, VSH_RoundStart, VSH_PlayerDeath, VSH_RoundWinTest,
 *                  VSH_RoundEnd, VSH_SuddenDeath, VSH_SuddenDeathTick,
 *                  VSH_PlayerPain);
 * Boss pick belongs in VSH_RoundStart; asymmetric win in VSH_RoundWinTest;
 * specialized sudden death in the SD entry/tick hooks. None of that requires
 * editing Arena_Transition or Arena_ChangeParticipation.
 * ========================================================================= */

/* director states */
#define ARENA_WARMUP		0
#define ARENA_COUNTDOWN		1
#define ARENA_LIVE			2
#define ARENA_SUDDEN_DEATH	3
#define ARENA_ROUND_END		4
#define ARENA_MATCH_END		5
#define ARENA_SELECT		6	/* set play: both sides pick a hero (blind) */
#define ARENA_SET_END		7	/* set play: results, rematch vote */

/* team shapes (drive minimum-ready + promotion fill counts) */
#define ARENASHAPE_1V1		0
#define ARENASHAPE_2V2		1
#define ARENASHAPE_BOSS		2	/* slot zero vs all other occupied slots */

/* promotion policies */
#define ARENAPROMO_WINNERSTAYS	0
#define ARENAPROMO_ROTATE		1	/* oldest boss turn first; everyone requeues */

/* per-player queue state, stored in userinfo *arena_state (no entity .field -
   rules progs load after main progs init and cannot allocate new fields) */
#define ARENASTATE_NOTREADY		0	/* present, not queued (default) */
#define ARENASTATE_READY		1	/* in FIFO ready queue */
#define ARENASTATE_SPECTATOR	2	/* pure spectator, opted out */
#define ARENASTATE_COMPETITOR	3	/* currently competing */

/* match/round result — independent of lifecycle state */
#define ARENARESULT_NONE		0
#define ARENARESULT_WIN			1
#define ARENARESULT_DRAW		2
#define ARENARESULT_VOID		3

/* transition / participation reasons */
#define ARENAREASON_NORMAL			0
#define ARENAREASON_ROUND_RESOLVED	1
#define ARENAREASON_TIME_EXPIRED	2
#define ARENAREASON_PARTICIPANT_LEFT	3
#define ARENAREASON_NOT_READY		4
#define ARENAREASON_SPECTATE		5
#define ARENAREASON_DISCONNECT		6
#define ARENAREASON_INVALID_ROSTER	7
#define ARENAREASON_MATCH_COMPLETE	8
#define ARENAREASON_SET_CLOSED		9

/* =========================================================================
 * Set play (fighting-game style; on when arena_setFirstTo > 0)
 *
 * A set is first-to-N games between the same competitors; each game is the
 * director's usual rounds, ending as soon as one side has a majority (or
 * reaches fraglimit, when set). Before each game the competitors pick a hero
 * blind (SELECT); between games only the loser of the last game may change
 * (counterpick). At the end of a set (SET_END) each competitor votes
 * "set_rematch", "set_rematch_hero" (rematch, but pick again), "set_lobby"
 * (go on together in a private lobby) or "set_leave". Once every competitor
 * has voted to go on (rematch, new hero or lobby): one lobby vote takes
 * everyone to the lobby (the set closes with "lobby"), otherwise a new set
 * starts (a runback) in which only the new-hero voters pick again. A leave
 * or the timer closes the set: its competitors become non-ready waiting
 * players and arena_set_serial goes up, which tells clients to leave. Where
 * each player goes after a leave is the client's own choice. A competitor
 * who leaves while a set runs forfeits it. Finished sets are reported to the
 * engine with "live_set_seat" / "live_set_report" (Bulwark Live records),
 * which an engine without them ignores. Bulwark's set view
 * (bulwark-engine docs/spec/setflow.md) reads these keys:
 *
 *   arena_set        "firstTo game wins1 wins2 runbacks result winnerSide counterSide"
 *                    result: 0 running, 1 complete, 2 forfeit
 *   arena_set_serial number of sets closed on this map (a close tells clients to leave)
 *   arena_set_closed why the last set closed: "rematch declined", "time", "left", "void",
 *                    "lobby" (everyone voted to go on and one chose the lobby)
 *   arena_set_log    each finished game's rounds, e.g. "2-1 0-2"
 *   arena_set_left   name of the player who left the set, and "behind" or "even"
 *   arena_deadline   whole seconds left in SELECT / MATCH END / SET END, else ""
 *   arena_lock       per slot: 1 hero locked, 0 not ("1 0")
 *   arena_ents       per slot: the competitor's entity number, 0 for none
 *   arena_sideentsN  header side N's competitors as entity numbers, lead first
 *                    (2v2: both teammates; Archstiletto side 2: every challenger)
 *   arena_sidehpN    the same competitors' "health/max_health", e.g. "4/4 2/4"
 *   arena_vote       per slot: 0 none, 1 rematch, 2 rematch + new hero, 3 leave, 4 lobby
 *   arena_lobbylead  slot of whoever voted lobby first (they lead it), -1 none
 *   arena_lobbycode  that lobby's room code once its leader sent it ("set_lobbycode <code>")
 *   arena_heroN      slot N's hero, "" while picks are hidden
 * ========================================================================= */
#define SETRESULT_NONE		0
#define SETRESULT_COMPLETE	1
#define SETRESULT_FORFEIT	2

#define SETVOTE_NONE		0
#define SETVOTE_REMATCH		1
#define SETVOTE_REMATCH_HERO	2
#define SETVOTE_LEAVE		3
#define SETVOTE_LOBBY		4	/* go on together in a private lobby */

var float autocvar_arena_setFirstTo = 0;		/* games to win a set; 0 = no sets (winner stays) */
var float autocvar_arena_selectTime = 20.0f;	/* blind hero pick before a set's first game */
var float autocvar_arena_counterpickTime = 10.0f;	/* loser's hero change between games */
var float autocvar_arena_revealTime = 2.5f;		/* both locked: heroes shown before the countdown */
var float autocvar_arena_gameEndTime = 4.0f;	/* results between games */
var float autocvar_arena_voteTime = 15.0f;		/* rematch vote */
var float autocvar_arena_forfeitTime = 6.0f;	/* results after a forfeit */

/* sizing */
#define ARENA_MAXSLOTS		32	/* max competitors; boss mode seats every ready player, so this tracks ARENA_MAXQUEUE */
#define ARENA_MAXQUEUE		32	/* FIFO ready queue capacity */

/* tunable director constants (mode-specific tuning lives in the mode progs) */
var float autocvar_arena_countdownTime = 5.0f;	/* COUNTDOWN duration */
var float autocvar_arena_roundTime = 60.0f;		/* LIVE timer before sudden death */
var float autocvar_arena_roundEndTime = 3.0f;	/* ROUND_END pause */
var float autocvar_arena_matchEndTime = 5.0f;	/* MATCH_END pause before rotation */
var float autocvar_arena_invariants = 1.0f;		/* print roster/queue invariant failures */
var float autocvar_arena_timelimitScoreTime = 8.0f;	/* final scoreboard before the map restarts */
var float autocvar_arena_matchWinLimit = 0.0f;	/* first player to win this many matches ends the session; 0 = off */

/* mode hook table (set by the mode via Arena_SetHooks) */
var void(int) g_arenaHook_RoundStart;
var void(int match, entity victim, entity attacker) g_arenaHook_PlayerDeath;
var int(int) g_arenaHook_RoundWinTest;
var void(int) g_arenaHook_RoundEnd;
var void(int) g_arenaHook_SuddenDeath;
var void(int) g_arenaHook_SuddenDeathTick;
var void(int match, entity victim) g_arenaHook_PlayerPain;
var string(int match, entity pl, int slot) g_arenaHook_SpawnClass;
var string(int match, int slot) g_arenaHook_SpawnPoint;
var void(int match) g_arenaHook_MatchReady;
var int(int match) g_arenaHook_TimeUp;

/* --- public director API (called by the mode progs) --- */
void Arena_Configure(int match, int teamShape, int promotionPolicy, int roundLimit);
void Arena_SetHooks(int match, void(int) roundStart, void(int, entity, entity) playerDeath, int(int) roundWinTest, void(int) roundEnd, void(int) suddenDeath, void(int) suddenDeathTick, void(int, entity) playerPain);

/* Q3-style auto-join: when enabled, connecting players are auto-readied into
   the queue during warmup instead of being parked on the waiting camera.
   Default OFF (manual "ready") so 2v2/Boss modes are untouched. */
void Arena_SetAutoJoin(int match, bool enabled);
/* One elimination round per match, including a final draw (no tiebreaker). */
void Arena_SetSingleRound(int match, bool enabled);

/* Fixed competitor spawn class (Q3-faithful loadout, no hero/class pick).
   When unset (""), competitors spawn via the hero roster as before. */
void Arena_SetSpawnClass(int match, string className);
void Arena_SetSpawnClassHook(string(int, entity, int) spawnClass);
void Arena_SetSpawnPointHook(string(int, int) spawnPoint);
/* Called with the finalized roster, before the first countdown starts. */
void Arena_SetMatchReadyHook(void(int) matchReady);
/* Called when a LIVE round's timer runs out: return a winning slot (1-based)
   or -1 for a draw to resolve the round, or 0 to go to sudden death. */
void Arena_SetTimeUpHook(int(int) timeUp);

/* Inter-round COUNTDOWN (after the match has gone live). Prints count..1
   at `step` seconds per number (e.g. 3 at 0.5s → "3","2","1" over 1.5s).
   Match-start still uses autocvar_arena_countdownTime at 1s ticks.
   count <= 0 keeps the match-start countdown; step <= 0 keeps 1s ticks. */
void Arena_SetRoundCountdown(int match, float count, float step);
/* LIVE round length before sudden death. The named cvar is re-read at
   every round start (so lobby edits apply to the next round); a value
   <= 0, or no cvar, falls back to autocvar_arena_roundTime. */
void Arena_SetRoundTimeCvar(int match, string cvarName);
float Arena_RoundTime(int match);

/* Server time limit (FreeHL/FreeCS style): once `timelimit` minutes of map
   time have passed, every arena stops, clients get the final scoreboard for
   arena_timelimitScoreTime seconds, then the same map is reloaded so the
   session restarts in warmup. timelimit 0 disables it. */
bool Arena_SessionOver(void);

/* Round win limit: the `fraglimit` cvar (Lobby Options "Round win limit")
   turns every arena match into first-to-X round wins, overriding the mode's
   best-of-N / single-round default. A tie at or past X plays tiebreaker
   sudden-death rounds. 0 keeps the mode default. Re-read at every round end. */
int Arena_RoundWinLimit(void);

/* Match win limit: arena_matchWinLimit. Each player on the winning side of a
   match gets a match win (userinfo *arena_mwins, reset on connect/map load).
   The first to reach the limit ends the session exactly like the server
   time limit (final scoreboard, then the map reloads into warmup). */
void Arena_FrameStart(int match);
void Arena_OnPlayerConnect(int match, entity pl);
void Arena_OnPlayerSpawn(int match, entity pl);
bool Arena_OnPlayerRequestRespawn(int match, entity pl);
void Arena_OnPlayerKilled(int match, entity victim, entity attacker);
void Arena_OnPlayerPain(int match, entity victim);
void Arena_OnPlayerDisconnect(int match, entity pl);
bool Arena_OnClientCommand(int match, entity pl, string command);

/* --- queue UX (U4) --- */
void Arena_ChangeParticipation(int match, entity pl, int newState, int reason);
void Arena_SetReady(int match, entity pl);
void Arena_SetNotReady(int match, entity pl);
void Arena_SetSpectator(int match, entity pl);
void Arena_SpawnWaitingView(int match, entity pl);
void Arena_DemoteToFakeSpec(int match, entity pl);
void Arena_BroadcastState(int match);
void Arena_EnsureFreeplay(int match, entity pl);

/* --- queries (modes must use these instead of reading *arena_state) --- */
int Arena_GetState(int match);
int Arena_GetPlayerState(int match, entity pl);
int Arena_GetResult(int match);
int Arena_GetWinnerSlot(int match);
entity Arena_CompetitorAt(int match, int slot);
int Arena_ReadyCount(int match);
int Arena_CompetitorCount(int match);
bool Arena_IsCompetitor(int match, entity pl);
int Arena_SlotForPlayer(int match, entity pl);

/* set play */
bool Arena_SetPlay(int match);
void Arena_SetSets(int match, int firstTo);	/* a mode's own default; arena_setFirstTo set at Configure wins */
bool Arena_HeroLocked(int match, entity pl);
int Arena_TeamForSlot(int match, int slot);
bool Arena_SlotsShareScore(int match, int first, int second);

#endif
