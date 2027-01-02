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

#include "arena.h"

/* =========================================================================
 * Arena match director implementation.
 * See arena.h for the public contract and hook documentation.
 *
 * g_arena[match].State / g_arena[match].StateTime change only inside Arena_Transition.
 * Participation changes go through Arena_ChangeParticipation.
 * ========================================================================= */

/* --- director state --- */
/* Slot zero is the original world/freeplay area. Match contexts never share mutable state. */
#define ARENA_MAXMATCHES 9
typedef struct {
	int State;
	int Shape;
	int Promo;
	int RoundLimit;
	int SlotCount;
	int MinReady;
	int PromotionTurn;
	int Round;
	float StateTime;
	float Deadline;
	float RoundDeadline;
	float LiveSince;
	float NextBroadcast;
	int CountdownLast;
	float RoundCountdownTime;
	float RoundCountdownStep;
	bool SuddenNoTimer;
	bool Tiebreaker;
	bool MatchHasGoneLive;
	bool AutoJoin;
	bool SingleRound;
	string SpawnClass;
	string RoundTimeCvar;
	int Result;
	int WinnerSlot;
	int RoundResult;
	int RoundWinnerSlot;
	int LastReason;
	int TransitionFrom;
	entity Competitor[ARENA_MAXSLOTS];
	int Points[ARENA_MAXSLOTS];
	entity Queue[ARENA_MAXQUEUE];
	int QueueCount;
	int MusicSerial;
	entity CountdownFrozen[ARENA_MAXSLOTS];
	float CountdownMoveType[ARENA_MAXSLOTS];
	/* set play (see arena.h); SetFirstTo 0 = no sets */
	int SetFirstTo;
	int SetWins[3];			/* by side, 1 and 2 */
	int SetGame;			/* 1-based game of the current set, 0 = no set */
	int SetRunbacks;		/* rematches in a row between these competitors */
	int SetResult;
	int SetWinnerSide;
	int SetCounterSide;		/* SELECT: only this side may change hero (0 = both) */
	string SetLog;
	int SetSerial;
	string SetClosed;
	string SetLeft;
	int SetLobbyLead;		/* SET_END: slot + 1 of whoever voted lobby first, 0 none */
	entity SetLobbyLeadEnt;	/* ... that player, who may then send the lobby's room code */
	string SetLobbyCode;	/* the room code of the lobby that player opened */
	int SetLock[ARENA_MAXSLOTS];
	int SetVote[ARENA_MAXSLOTS];
	int SetGamesWon[ARENA_MAXSLOTS];
	entity SetSeat[ARENA_MAXSLOTS];	/* who sat in each slot this set (survives a departure) */
	int DepartSlot;
	int SetSettleCount;	/* players in the match when it last changed */
	float SetSettleAt;	/* a set may start once that count has held until then */
} arenaMatch_t;
var arenaMatch_t g_arena[ARENA_MAXMATCHES];
var int g_arenaMatchCount = 1;
var bool g_parallelPlay;

/* server time limit (see Arena_SessionOver in arena.h) */
var float g_arenaSessionEndAt;		/* 0 = session running */
var float g_arenaSessionChecked = -1.0f;	/* last `time` the limit was evaluated */
var int g_arenaSessionWarned;		/* last remaining-minute warning printed */
var string g_arenaChampion;		/* set when the match win limit is reached */
void Arena_SessionBegin(string headline);

int Arena_PlayerMatch(entity pl)
{
    int arenaIndex = userinfo.GetInteger(pl, "*arena_id");
    return ((arenaIndex >= 0 && arenaIndex < g_arenaMatchCount) ? arenaIndex : 0);
}

	/* 0 = same duration as match-start */
	/* 1s ticks unless a mode sets otherwise */

static int
Arena_PlayerState(int match, entity pl)
{
	return ((int)userinfo.GetFloat(pl, "*arena_state"));
}

static void
Arena_SetPlayerState(int match, entity pl, int state)
{
	userinfo.SetFloat(pl, "*arena_state", state);
}

void Arena_SpawnCompetitor(int match, entity pl, int slot);
void Arena_SpawnFreeplay(int match, entity pl);
void Arena_EnsureFreeplay(int match, entity pl);
void Arena_RefillVitals(entity pl);
void Arena_DemoteToFakeSpec(int match, entity pl);
void Arena_SpawnWaitingView(int match, entity pl);
static void Arena_MakePureSpectator(int match, entity pl);
static void Arena_Transition(int match, int newState, int reason);
static void Arena_ValidateInvariants(int match);
static void Arena_CancelPendingMatchup(int match, int reason);
static void Arena_VoidMatch(int match, int reason);
static void Arena_SetupRound(int match);
static void Arena_AssignSlot(int match, entity pl, int slot);
static void Arena_ReleaseSlot(int match, entity pl);
static void Arena_ClearMatchBookkeeping(int match);
static float Arena_CountdownStep(int match);
void Arena_PlaySound(int match, string sample);
string Arena_WinnerName(int match, int slot);
int ArenaSession_Reserve(entity pl);
static void Arena_SetForfeit(int match, int departSlot);
static void Arena_SetClose(int match, string why);
static void Arena_SetReport(int match);
static void Arena_BeginGame(int match);
bool Arena_SlotsShareScore(int match, int first, int second);

/* =========================================================================
 * Configuration
 * ========================================================================= */
void
Arena_Configure(int match, int teamShape, int promotionPolicy, int roundLimit)
{
	g_arena[match].Shape = teamShape;
	g_arena[match].Promo = promotionPolicy;
	g_arena[match].RoundLimit = (roundLimit > 0) ? roundLimit : 1;

	switch (teamShape) {
	case ARENASHAPE_2V2:
		g_arena[match].SlotCount = 4;
		break;
	case ARENASHAPE_BOSS:
		g_arena[match].SlotCount = 2;
		break;
	case ARENASHAPE_1V1:
	default:
		g_arena[match].SlotCount = 2;
		break;
	}

	g_arena[match].MinReady = g_arena[match].SlotCount;
	g_arena[match].PromotionTurn = 0;
	g_arenaHook_SpawnClass = __NULL__;
	g_arenaHook_SpawnPoint = __NULL__;
	g_arenaHook_MatchReady = __NULL__;
	g_arenaHook_TimeUp = __NULL__;
	g_arena[match].AutoJoin = false;
	g_arena[match].SingleRound = false;
	g_arena[match].SetFirstTo = max(0i, (int)autocvar_arena_setFirstTo);
	g_arena[match].SetGame = 0i;
	g_arena[match].SetRunbacks = 0i;
	g_arena[match].SetResult = SETRESULT_NONE;
	g_arena[match].SetSerial = 0i;
	g_arena[match].SetClosed = "";
	g_arena[match].SetLeft = "";
	g_arena[match].SetLog = "";
	g_arena[match].DepartSlot = -1i;
	g_arena[match].SpawnClass = "";
	g_arena[match].RoundTimeCvar = "";
	g_arena[match].RoundCountdownTime = 0.0f;
	g_arena[match].RoundCountdownStep = 1.0f;

	precache_sound("common/countdown.ogg");
	precache_sound("common/countdown-end.ogg");
	precache_sound("common/countdown-mini.ogg");
	precache_sound("common/countdown-end-mini.ogg");

	g_arena[match].QueueCount = 0;
	g_arena[match].Round = 0;
	g_arena[match].SuddenNoTimer = false;
	g_arena[match].Tiebreaker = false;
	g_arena[match].MatchHasGoneLive = false;
	g_arena[match].Result = ARENARESULT_NONE;
	g_arena[match].WinnerSlot = 0;
	g_arena[match].RoundResult = ARENARESULT_NONE;
	g_arena[match].RoundWinnerSlot = 0;
	g_arena[match].LastReason = ARENAREASON_NORMAL;

	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		g_arena[match].Competitor[i] = __NULL__;
		g_arena[match].Points[i] = 0i;
	}

	Arena_Transition(match, ARENA_WARMUP, ARENAREASON_NORMAL);
}

void
Arena_SetHooks(int match, void(int) roundStart, void(int, entity, entity) playerDeath, int(int) roundWinTest, void(int) roundEnd, void(int) suddenDeath, void(int) suddenDeathTick, void(int, entity) playerPain)
{
	g_arenaHook_RoundStart = roundStart;
	g_arenaHook_PlayerDeath = playerDeath;
	g_arenaHook_RoundWinTest = roundWinTest;
	g_arenaHook_RoundEnd = roundEnd;
	g_arenaHook_SuddenDeath = suddenDeath;
	g_arenaHook_SuddenDeathTick = suddenDeathTick;
	g_arenaHook_PlayerPain = playerPain;
}

void Arena_SetSingleRound(int match, bool enabled)
{
	g_arena[match].SingleRound = enabled;
	if (enabled) g_arena[match].RoundLimit = 1;
}

void
Arena_SetAutoJoin(int match, bool enabled)
{
	/* set play is always matchmade: whoever connects is there to play */
	g_arena[match].AutoJoin = enabled || (g_arena[match].SetFirstTo > 0i);
}

void
Arena_SetSets(int match, int firstTo)
{
	g_arena[match].SetFirstTo = max(0i, firstTo);
}

bool
Arena_SetPlay(int match)
{
	return (g_arena[match].SetFirstTo > 0i);
}

static int
Arena_SideForSlot(int match, int slot)
{
	if (g_arena[match].Shape == ARENASHAPE_2V2) {
		return ((slot < (g_arena[match].SlotCount / 2i)) ? 1i : 2i);
	}
	return ((slot == 0i) ? 1i : 2i);
}

void
Arena_SetRoundCountdown(int match, float count, float step)
{
	if (step <= 0.0f) {
		step = 1.0f;
	}
	g_arena[match].RoundCountdownStep = step;
	if (count > 0.0f) {
		g_arena[match].RoundCountdownTime = count * step;
	} else {
		g_arena[match].RoundCountdownTime = 0.0f;
	}
}

void
Arena_SetRoundTimeCvar(int match, string cvarName)
{
	g_arena[match].RoundTimeCvar = cvarName;
}

float
Arena_RoundTime(int match)
{
	if (STRING_SET(g_arena[match].RoundTimeCvar)) {
		float override = cvar(g_arena[match].RoundTimeCvar);
		if (override > 0.0f) {
			return (override);
		}
	}
	return (autocvar_arena_roundTime);
}

int
Arena_RoundWinLimit(void)
{
	int limit = (int)cvar("fraglimit");
	return (limit > 0i) ? limit : 0i;
}

void
Arena_SetSpawnClass(int match, string className)
{
	g_arena[match].SpawnClass = className;
}

/* =========================================================================
 * FIFO ready-queue primitives (single insert/remove path)
 * ========================================================================= */
bool
Arena_InQueue(int match, entity pl)
{
	for (int i = 0i; i < g_arena[match].QueueCount; i++) {
		if (g_arena[match].Queue[i] == pl) {
			return (true);
		}
	}
	return (false);
}

static void
Arena_QueueRemove(int match, entity pl)
{
	int dst = 0i;
	for (int i = 0i; i < g_arena[match].QueueCount; i++) {
		if (g_arena[match].Queue[i] != pl) {
			g_arena[match].Queue[dst] = g_arena[match].Queue[i];
			dst++;
		}
	}
	g_arena[match].QueueCount = dst;
}

void
Arena_QueueAppend(int match, entity pl)
{
	if (!pl || Arena_InQueue(match, pl)) {
		return;
	}
	if (g_arena[match].QueueCount >= ARENA_MAXQUEUE) {
		return;
	}
	g_arena[match].Queue[g_arena[match].QueueCount] = pl;
	g_arena[match].QueueCount++;
}

static void
Arena_QueuePushFront(int match, entity pl)
{
	if (!pl || Arena_InQueue(match, pl)) {
		return;
	}
	if (g_arena[match].QueueCount >= ARENA_MAXQUEUE) {
		return;
	}
	for (int i = g_arena[match].QueueCount; i > 0i; i--) {
		g_arena[match].Queue[i] = g_arena[match].Queue[i - 1i];
	}
	g_arena[match].Queue[0] = pl;
	g_arena[match].QueueCount++;
}

entity
Arena_QueuePopFront(int match)
{
	if (g_arena[match].QueueCount <= 0i) {
		return (__NULL__);
	}
	entity result = g_arena[match].Queue[0];
	for (int i = 1i; i < g_arena[match].QueueCount; i++) {
		g_arena[match].Queue[i - 1i] = g_arena[match].Queue[i];
	}
	g_arena[match].QueueCount--;
	g_arena[match].Queue[g_arena[match].QueueCount] = __NULL__;
	return (result);
}

static void
Arena_AssignSlot(int match, entity pl, int slot)
{
	Arena_QueueRemove(match, pl);
	g_arena[match].Competitor[slot] = pl;
	Arena_SetPlayerState(match, pl, ARENASTATE_COMPETITOR);
}

static void
Arena_ReleaseSlot(int match, entity pl)
{
	int slot = Arena_SlotForPlayer(match, pl);
	if (slot >= 0i) {
		g_arena[match].Competitor[slot] = __NULL__;
	}
}

static void
Arena_ClearMatchBookkeeping(int match)
{
	g_arena[match].Round = 0;
	g_arena[match].Tiebreaker = false;
	g_arena[match].SuddenNoTimer = false;
	g_arena[match].MatchHasGoneLive = false;
	g_arena[match].Result = ARENARESULT_NONE;
	g_arena[match].WinnerSlot = 0;
	g_arena[match].RoundResult = ARENARESULT_NONE;
	g_arena[match].RoundWinnerSlot = 0;
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		g_arena[match].Points[i] = 0i;
	}
}

/* =========================================================================
 * Queries
 * ========================================================================= */
int
Arena_GetState(int match)
{
	return (g_arena[match].State);
}

int
Arena_GetPlayerState(int match, entity pl)
{
	return (Arena_PlayerState(match, pl));
}

int
Arena_GetResult(int match)
{
	return (g_arena[match].Result);
}

int
Arena_GetWinnerSlot(int match)
{
	return (g_arena[match].WinnerSlot);
}

entity
Arena_CompetitorAt(int match, int slot)
{
	if (slot < 0i || slot >= ARENA_MAXSLOTS) {
		return (__NULL__);
	}
	return (g_arena[match].Competitor[slot]);
}

int
Arena_ReadyCount(int match)
{
	return (g_arena[match].QueueCount);
}

int
Arena_CompetitorCount(int match)
{
	int total = 0i;
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		if (g_arena[match].Competitor[i]) {
			total++;
		}
	}
	return (total);
}

int
Arena_SlotForPlayer(int match, entity pl)
{
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		if (g_arena[match].Competitor[i] == pl) {
			return (i);
		}
	}
	return (-1i);
}

bool
Arena_IsCompetitor(int match, entity pl)
{
	return (Arena_SlotForPlayer(match, pl) != -1i);
}

/* =========================================================================
 * Player-state transitions (spawning / spectating)
 * Nuclide owns the player shell. Waiting/queued players never ChangeToClass
 * spectator — that give/destroy cycle leaves CSQC with half-built weapons.
 * ========================================================================= */

/* Boss team membership is assigned only when promoting slot zero. */
int Arena_WaitingTeam(int match)
{
	return g_arena[match].Shape == ARENASHAPE_BOSS ? 2 : 1;
}

void
Arena_SpawnFreeplay(int match, entity pl)
{
	/* outside rounds a death pays the round-loss EX bonus itself */
	userinfo.SetString(pl, "*exrounds", "");
	/* Keep waiting boss-mode players on the challenger side. */
	if (teams.Valid((int)pl.team) == false || g_arena[match].Shape == ARENASHAPE_BOSS) {
		ents.Input(pl, "SetTeam", itos(Arena_WaitingTeam(match)), pl);
	}

	/* Same class policy as Arena_SpawnCompetitor — do not clobber a hero pick
	 * with player_mp (that made every selection look like the team default). */
	if (STRING_SET(g_arena[match].SpawnClass)) {
		ents.ChangeToClass(pl, g_arena[match].SpawnClass);
	} else {
		ents.ChangeToClass(pl, Hero_ResolveSpawnHero(pl));
	}
	/* Warmup bodies are reused too: nothing drained in free play carries. */
	Arena_RefillVitals(pl);

	game.TeleportToSpawnClass(pl, "info_player_deathmatch");
}

void
Arena_EnsureFreeplay(int match, entity pl)
{
	string heroID;

	if (g_arena[match].State != ARENA_WARMUP) {
		return;
	}
	if (Arena_PlayerState(match, pl) == ARENASTATE_SPECTATOR || pl.team == TEAM_SPECTATOR) {
		return;
	}
	if (STRING_SET(userinfo.GetString(pl, "*hero")) == false) {
		return;
	}

	heroID = Hero_ResolveSpawnHero(pl);
	if (is.Alive(pl) && pl.classname == heroID) {
		/* Already the right hero: readying up still resets health and ammo. */
		Arena_RefillVitals(pl);
		return;
	}

	Arena_SpawnFreeplay(match, pl);
}

/* A surviving competitor is already alive in the right hero class, so the
 * class change only re-runs MakePlayer, which keeps a living player's health.
 * Every round starts from a full bar. */
static void
Arena_RefillVitals(entity pl)
{
	if (pl.max_health <= 0) {
		return;
	}
	ents.Input(pl, "SetHealth", ftos(pl.max_health), pl);
	ents.Input(pl, "SetArmor", "0", pl);
	/* Same-hero respawns keep the weapon entities, and with them a drained clip. */
	ents.Input(pl, "RefillWeapons", "", pl);
}

void
Arena_SpawnCompetitor(int match, entity pl, int slot)
{
	int teamNum = Arena_TeamForSlot(match, slot);
	string spawnClass = g_arenaHook_SpawnClass ? g_arenaHook_SpawnClass(match, pl, slot) : "";

	ents.Input(pl, "SetTeam", itos(teamNum), pl);

	if (STRING_SET(spawnClass)) {
		ents.ChangeToClass(pl, spawnClass);
	} else if (STRING_SET(g_arena[match].SpawnClass)) {
		ents.ChangeToClass(pl, g_arena[match].SpawnClass);
	} else {
		ents.ChangeToClass(pl, Hero_ResolveSpawnHero(pl));
	}
	Arena_RefillVitals(pl);

	string spawnPoint = g_arenaHook_SpawnPoint ? g_arenaHook_SpawnPoint(match, slot) : "";
	if (STRING_SET(spawnPoint)) game.TeleportToSpawnClass(pl, spawnPoint);
	else game.TeleportToSpawn(pl);
}

void Arena_SetTimeUpHook(int(int) timeUp)
{
	g_arenaHook_TimeUp = timeUp;
}

void Arena_SetMatchReadyHook(void(int) matchReady)
{
	g_arenaHook_MatchReady = matchReady;
}

void Arena_SetSpawnPointHook(string(int, int) spawnPoint)
{
	g_arenaHook_SpawnPoint = spawnPoint;
}

void Arena_SetSpawnClassHook(string(int, entity, int) spawnClass)
{
	g_arenaHook_SpawnClass = spawnClass;
}

void
Arena_SpawnWaitingView(int match, entity pl)
{
	float savedTeam = pl.team;

	/* Never ChangeToClass("spectator") for waiting. That helper is:
	 *   changeClass → "player" Spawn (Actor::Spawned GiveItem weapons)
	 *   then MakeTempSpectator (Destroy those weapons).
	 * Repeating that give/destroy cycle leaves CSQC with half-constructed
	 * weapon edicts (truthy m_activeWeapon, NULL ClientFX / missing VM).
	 *
	 * If we are already a player/hero shell, only MakeTempSpectator.
	 * ChangeToClass("player") is a last resort for a raw connect edict. */
	if (pl.classname != "player" && substring(pl.classname, 0, 5) != "hero_") {
		ents.ChangeToClass(pl, "player");
	}

	ents.Input(pl, "Spectate", "", pl);

	if (teams.Valid((int)savedTeam) == false
		|| (g_arena[match].Shape == ARENASHAPE_BOSS && !Arena_IsCompetitor(match, pl))) {
		savedTeam = Arena_WaitingTeam(match);
	}
	ents.Input(pl, "SetTeam", itos((int)savedTeam), pl);
	game.TeleportToSpawnClass(pl, "info_intermission");
}

void
Arena_DemoteToFakeSpec(int match, entity pl)
{
	ents.Input(pl, "Spectate", "", world);
}

static void
Arena_MakePureSpectator(int match, entity pl)
{
	game.MakePureSpectator(pl);
	game.TeleportToSpawn(pl);
}

/* =========================================================================
 * Broadcast — after completed semantic mutations, plus throttled refresh
 * ========================================================================= */
void
Arena_CenterprintAll(int match, string msg)
{
	for (entity p = world; (p = next.Player(p));) {
		if (Arena_PlayerMatch(p) != match) continue;
		centerprint(p, msg);
	}
}

static string
Arena_StateName(int match)
{
	switch (g_arena[match].State) {
	case ARENA_WARMUP:
		return ("WARMUP");
	case ARENA_COUNTDOWN:
		return ("COUNTDOWN");
	case ARENA_LIVE:
		return ("LIVE");
	case ARENA_SUDDEN_DEATH:
		return ("SUDDEN DEATH");
	case ARENA_ROUND_END:
		return ("ROUND END");
	case ARENA_MATCH_END:
		return ("MATCH END");
	case ARENA_SELECT:
		return ("SELECT");
	case ARENA_SET_END:
		return ("SET END");
	}
	return ("?");
}

static string
Arena_ResultName(int match, int result)
{
	switch (result) {
	case ARENARESULT_WIN:
		return ("WIN");
	case ARENARESULT_DRAW:
		return ("DRAW");
	case ARENARESULT_VOID:
		return ("VOID");
	}
	return ("NONE");
}

static string
Arena_HeroIDs(int match)
{
	string result = "";
	int total = teams.TotalClasses(1);

	for (int i = 0i; i < total; i++) {
		if (i > 0i) {
			result = strcat(result, " ");
		}
		result = strcat(result, teams.ClassForIndex(1, i));
	}

	return (result);
}

void Arena_Publish(int match, string key, string value)
{
    if (!g_parallelPlay) { serverinfo.SetString(key, value); return; }
    for (entity viewer = world; (viewer = nextent(viewer));) {
        if (is.Client(viewer) && Arena_PlayerMatch(viewer) == match)
            userinfo.SetString(viewer, strcat("*pp_", key), value);
    }
}

/* set play keys for the set view (documented in arena.h) */
static void
Arena_BroadcastSet(int match)
{
	string locks = "";
	string votes = "";
	string ents = "";
	bool hidden = false;
	int s;

	for (s = 0i; s < g_arena[match].SlotCount; s++) {
		entity sc = g_arena[match].Competitor[s];
		locks = strcat(locks, (s > 0i) ? " " : "", itos(g_arena[match].SetLock[s]));
		votes = strcat(votes, (s > 0i) ? " " : "", itos(g_arena[match].SetVote[s]));
		ents = strcat(ents, (s > 0i) ? " " : "", sc ? itos((int)num_for_edict(sc)) : "0");
		/* picks stay hidden until every competitor has locked */
		if (g_arena[match].State == ARENA_SELECT && g_arena[match].SetLock[s] == 0i) {
			hidden = true;
		}
	}
	Arena_Publish(match, "arena_set", strcat(
		sprintf("%i %i %i %i ", g_arena[match].SetFirstTo, g_arena[match].SetGame,
			g_arena[match].SetWins[1], g_arena[match].SetWins[2]),
		sprintf("%i %i %i %i", g_arena[match].SetRunbacks, g_arena[match].SetResult,
			g_arena[match].SetWinnerSide, g_arena[match].SetCounterSide)));
	Arena_Publish(match, "arena_set_serial", itos(g_arena[match].SetSerial));
	Arena_Publish(match, "arena_set_closed", g_arena[match].SetClosed);
	Arena_Publish(match, "arena_set_log", g_arena[match].SetLog);
	Arena_Publish(match, "arena_set_left", g_arena[match].SetLeft);
	Arena_Publish(match, "arena_ents", ents);
	Arena_Publish(match, "arena_lock", locks);
	Arena_Publish(match, "arena_vote", votes);
	Arena_Publish(match, "arena_lobbylead", itos(g_arena[match].SetLobbyLead - 1i));
	Arena_Publish(match, "arena_lobbycode", g_arena[match].SetLobbyCode);
	if (g_arena[match].State == ARENA_SELECT || g_arena[match].State == ARENA_MATCH_END
		|| g_arena[match].State == ARENA_SET_END) {
		Arena_Publish(match, "arena_deadline", itos((int)ceil(max(0, g_arena[match].Deadline - time))));
	} else {
		Arena_Publish(match, "arena_deadline", "");
	}
	for (s = 0i; s < g_arena[match].SlotCount; s++) {
		entity hc = g_arena[match].Competitor[s];
		Arena_Publish(match, sprintf("arena_hero%i", s + 1i),
			(hc && hidden == false) ? userinfo.GetString(hc, "*hero") : "");
		/* the Groove Type goes with the hero: "ex" unless Drive was picked */
		string gt = hc ? userinfo.GetString(hc, "*groove") : "";
		if (hc && gt != "drive") gt = "ex";
		Arena_Publish(match, sprintf("arena_groove%i", s + 1i), (hc && hidden == false) ? gt : "");
	}
}

void Arena_BroadcastState(int match)
{
    /* Ahead of the state, so a client going live never reads the last match's track. */
    Arena_Publish(match, "arena_music", itos(g_arena[match].MusicSerial));
    Arena_Publish(match, "arena_state", Arena_StateName(match));
    Arena_Publish(match, "arena_countdown", g_arena[match].State == ARENA_COUNTDOWN
        ? itos(max(0i, g_arena[match].CountdownLast)) : "0");
    Arena_Publish(match, "arena_countdown_step", ftos(max(0.05f, Arena_CountdownStep(match))));
    if (Arena_RoundWinLimit() > 0i)
        Arena_Publish(match, "arena_round", sprintf("Round %i - First to %i", g_arena[match].Round, Arena_RoundWinLimit()));
    else
        Arena_Publish(match, "arena_round", sprintf("Round %i / %i", g_arena[match].Round, g_arena[match].RoundLimit));
    Arena_Publish(match, "arena_ready", itos(g_arena[match].QueueCount));
    if (!g_parallelPlay) {
        serverinfo.SetList("arena_heroes_", Arena_HeroIDs(match));
    }
    Arena_Publish(match, "arena_heroes", Arena_HeroIDs(match));
    Arena_Publish(match, "arena_result", Arena_ResultName(match, g_arena[match].Result));
    Arena_Publish(match, "arena_winner", itos(g_arena[match].WinnerSlot));
    Arena_Publish(match, "arena_minready", itos(g_arena[match].MinReady));
    /* the set keys appear once a set has started on this map, so a lone
       player (Training) gets no set view */
    if (g_arena[match].SetFirstTo > 0i && (g_arena[match].SetGame > 0i || g_arena[match].SetSerial > 0i))
        Arena_BroadcastSet(match);
    for (int i = 0; i < g_arena[match].SlotCount; i++) {
        entity c = g_arena[match].Competitor[i];
        if (c) c.frags = (float)g_arena[match].Points[i];
    }
    for (int side = 0; side < 2; side++) {
        int slot = g_arena[match].Shape == ARENASHAPE_2V2 ? side * 2 : side;
        entity competitor = g_arena[match].Competitor[slot];
        string label = competitor ? competitor.netname : "";
        string roster = label;
        if (g_arena[match].Shape == ARENASHAPE_2V2) {
            label = side == 0 ? "BLUE TEAM" : "RED TEAM";
            entity mate = g_arena[match].Competitor[slot + 1];
            roster = strcat(competitor ? competitor.netname : "Waiting", " + ", mate ? mate.netname : "Waiting");
        }
        if (g_arena[match].Shape == ARENASHAPE_BOSS) {
            label = side == 0 ? "ARCHSTILETTO" : "CHALLENGERS";
            if (side == 1) {
                roster = "";
                for (int j = 1; j < g_arena[match].SlotCount; j++) {
                    entity challenger = g_arena[match].Competitor[j];
                    if (challenger) roster = strcat(roster, STRING_SET(roster) ? " + " : "", challenger.netname);
                }
            }
        }
        Arena_Publish(match, sprintf("arena_score%i", side + 1i), itos(g_arena[match].Points[slot]));
        Arena_Publish(match, sprintf("arena_name%i", side + 1i), label);
        /* The side's competitors as entity numbers, lead first, so the
         * header's EX capsule finds them; team sides are labelled by team. */
        int sideFirst = slot;
        int sideEnd = slot + 1i;
        if (g_arena[match].Shape == ARENASHAPE_2V2) {
            sideEnd = slot + 2i;
        } else if (g_arena[match].Shape == ARENASHAPE_BOSS && side == 1) {
            sideEnd = g_arena[match].SlotCount;
        }
        string sideEnts = "";
        string sideHp = "";
        for (int k = sideFirst; k < sideEnd && k < g_arena[match].SlotCount; k++) {
            entity member = g_arena[match].Competitor[k];
            sideEnts = strcat(sideEnts, STRING_SET(sideEnts) ? " " : "",
                member ? itos((int)num_for_edict(member)) : "0");
            sideHp = strcat(sideHp, STRING_SET(sideHp) ? " " : "", member
                ? sprintf("%d/%d", max(0, member.health), max(1, member.max_health)) : "0/1");
        }
        Arena_Publish(match, sprintf("arena_sideents%i", side + 1i), sideEnts);
        Arena_Publish(match, sprintf("arena_sidehp%i", side + 1i), sideHp);
        Arena_Publish(match, sprintf("arena_p%i", side + 1i), sprintf("%s (%i)", roster, g_arena[match].Points[slot]));
        /* Scoreboard vitals come straight from the authoritative competitor
         * slot.  CSQC player entities can be absent/stale for remote players,
         * especially across spectating/parallel-play visibility changes. */
        Arena_Publish(match, sprintf("arena_health%i", side + 1i),
            competitor ? ftos(max(0, competitor.health)) : "0");
        Arena_Publish(match, sprintf("arena_healthmax%i", side + 1i),
            competitor ? ftos(max(1, competitor.max_health)) : "1");
    }
}

void
Arena_BroadcastThrottled(int match)
{
	if (g_arena[match].NextBroadcast > time) {
		return;
	}
	g_arena[match].NextBroadcast = time + 0.5f;
	Arena_BroadcastState(match);
}

/* =========================================================================
 * Invariants
 * ========================================================================= */
static void
Arena_InvariantFail(int match, string msg)
{
	print(sprintf("Arena invariant: %s\n", msg));
}

static void
Arena_ValidateInvariants(int match)
{
	int i;
	int j;
	int occupied;
	int slotsForPlayer;
	entity pl;
	int st;
	bool inQ;
	bool needsRoster;

	if (autocvar_arena_invariants == 0) {
		return;
	}

	for (i = 0i; i < g_arena[match].QueueCount; i++) {
		if (!g_arena[match].Queue[i]) {
			Arena_InvariantFail(match, "null queue entry");
			continue;
		}
		for (j = i + 1i; j < g_arena[match].QueueCount; j++) {
			if (g_arena[match].Queue[i] == g_arena[match].Queue[j]) {
				Arena_InvariantFail(match, "duplicate queue entry");
			}
		}
		if (Arena_SlotForPlayer(match, g_arena[match].Queue[i]) >= 0i) {
			Arena_InvariantFail(match, "queued player is also competing");
		}
		if (Arena_PlayerState(match, g_arena[match].Queue[i]) != ARENASTATE_READY) {
			Arena_InvariantFail(match, "queue/player-state disagreement");
		}
	}

	for (pl = world; (pl = next.Player(pl));) {
		if (Arena_PlayerMatch(pl) != match) continue;
		st = Arena_PlayerState(match, pl);
		inQ = Arena_InQueue(match, pl);
		slotsForPlayer = 0i;
		for (i = 0i; i < ARENA_MAXSLOTS; i++) {
			if (g_arena[match].Competitor[i] == pl) {
				slotsForPlayer++;
			}
		}

		if (st == ARENASTATE_READY) {
			if (inQ == false) {
				Arena_InvariantFail(match, "READY player not in queue");
			}
			if (slotsForPlayer != 0i) {
				Arena_InvariantFail(match, "READY player occupies a competitor slot");
			}
		} else if (st == ARENASTATE_COMPETITOR) {
			if (inQ) {
				Arena_InvariantFail(match, "COMPETITOR is also queued");
			}
			if (slotsForPlayer != 1i) {
				Arena_InvariantFail(match, "COMPETITOR without exactly one slot");
			}
		} else {
			if (inQ) {
				Arena_InvariantFail(match, "non-READY player is queued");
			}
			if (slotsForPlayer != 0i) {
				Arena_InvariantFail(match, "non-competitor occupying a slot");
			}
		}
	}

	occupied = 0i;
	for (i = 0i; i < ARENA_MAXSLOTS; i++) {
		if (!g_arena[match].Competitor[i]) {
			continue;
		}
		occupied++;
		if (Arena_PlayerState(match, g_arena[match].Competitor[i]) != ARENASTATE_COMPETITOR) {
			Arena_InvariantFail(match, "non-competitor occupying a slot");
		}
	}

	needsRoster = (g_arena[match].State == ARENA_COUNTDOWN || g_arena[match].State == ARENA_LIVE
		|| g_arena[match].State == ARENA_SUDDEN_DEATH || g_arena[match].State == ARENA_ROUND_END);
	if (needsRoster) {
		if (occupied != g_arena[match].SlotCount) {
			Arena_InvariantFail(match, "invalid competitor roster during active match");
		}
		for (i = 0i; i < g_arena[match].SlotCount; i++) {
			if (!g_arena[match].Competitor[i]) {
				Arena_InvariantFail(match, "null competitor in required roster");
			}
		}
	}
}

/* =========================================================================
 * State machine — Arena_Transition is the only writer of g_arena[match].State /
 * g_arena[match].StateTime.
 * ========================================================================= */
static bool
Arena_TransitionAllowed(int match, int from, int to)
{
	if (from == to && to == ARENA_WARMUP) {
		return (true);
	}

	/* a forfeit ends a set from any point of it */
	if (to == ARENA_SET_END && from != ARENA_WARMUP && from != ARENA_SET_END) {
		return (g_arena[match].SetFirstTo > 0i);
	}

	switch (from) {
	case ARENA_WARMUP:
		return (to == ARENA_COUNTDOWN || to == ARENA_SELECT);
	case ARENA_SELECT:
		return (to == ARENA_COUNTDOWN || to == ARENA_WARMUP);
	case ARENA_SET_END:
		return (to == ARENA_SELECT || to == ARENA_WARMUP);
	case ARENA_COUNTDOWN:
		return (to == ARENA_LIVE || to == ARENA_SUDDEN_DEATH
			|| to == ARENA_WARMUP || to == ARENA_MATCH_END);
	case ARENA_LIVE:
		return (to == ARENA_ROUND_END || to == ARENA_SUDDEN_DEATH
			|| to == ARENA_MATCH_END);
	case ARENA_SUDDEN_DEATH:
		return (to == ARENA_ROUND_END || to == ARENA_MATCH_END);
	case ARENA_ROUND_END:
		return (to == ARENA_COUNTDOWN || to == ARENA_MATCH_END);
	case ARENA_MATCH_END:
		return (to == ARENA_COUNTDOWN || to == ARENA_WARMUP || to == ARENA_SELECT);
	}
	return (false);
}

static void
Arena_ExitState(int match, int oldState)
{
	switch (oldState) {
	case ARENA_COUNTDOWN:
		/* Release the saved roster even if cancellation already cleared slots. */
		for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
			entity pl = g_arena[match].CountdownFrozen[i];
			if (pl && pl.movetype == MOVETYPE_NONE) {
				pl.movetype = g_arena[match].CountdownMoveType[i];
				pl.velocity = [0, 0, 0];
			}
			g_arena[match].CountdownFrozen[i] = __NULL__;
		}
		g_arena[match].CountdownLast = -1i;
		break;
	}
}

static void
Arena_SetupRound(int match)
{
	if (g_parallelPlay) parallel.Reset(match);
	for (entity p = world; (p = next.Player(p));) {
		if (Arena_PlayerMatch(p) != match) continue;
		if (Arena_IsCompetitor(match, p)) {
			continue;
		}
		if (Arena_PlayerState(match, p) == ARENASTATE_SPECTATOR || p.team == TEAM_SPECTATOR) {
			continue;
		}
		Arena_DemoteToFakeSpec(match, p);
	}

	/* Stiletto Guard Break stuns grow 3s/5s/8s per player (stiletto_combat.qc
	   in the game progs). Clear the count each round, or with
	   stiletto_guardbreak_scope 1 only when a match starts. Respawns within
	   a round keep it. */
	bool clearBreaks = (cvar("stiletto_guardbreak_scope") == 0 || g_arena[match].Round <= 1);
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		if (g_arena[match].Competitor[i]) {
			if (clearBreaks) {
				userinfo.SetString(g_arena[match].Competitor[i], "*gbreaks", "");
			}
			/* ArchStiletto grab stacks (arch_charge.qc) start a match at
			   none and drop by one with every new round */
			int grabStacks = userinfo.GetInteger(g_arena[match].Competitor[i], "*archgrabs");
			if (g_arena[match].Round <= 1 || grabStacks <= 1i) {
				userinfo.SetString(g_arena[match].Competitor[i], "*archgrabs", "");
			} else {
				userinfo.SetInteger(g_arena[match].Competitor[i], "*archgrabs", grabStacks - 1i);
			}
			userinfo.SetString(g_arena[match].Competitor[i], "*archhold", "");
			/* EX meter (HeroActions_InitResources in the game progs): it
			   carries over rounds, starts a match empty, and the loser of
			   the last round gets groove_ex_onRoundLoss (50) on top. */
			entity exc = g_arena[match].Competitor[i];
			userinfo.SetString(exc, "*exrounds", "1");
			userinfo.SetString(exc, "*exbonus", "");
			if (g_arena[match].Round <= 1) {
				userinfo.SetString(exc, "*exreset", "1");
			} else if (g_arena[match].RoundResult == ARENARESULT_WIN && g_arena[match].RoundWinnerSlot > 0
			    && !Arena_SlotsShareScore(match, i, g_arena[match].RoundWinnerSlot - 1i)) {
				string lossEx = cvar_string("groove_ex_onRoundLoss");
				userinfo.SetInteger(exc, "*exbonus", STRING_SET(lossEx) ? (int)stof(lossEx) : 50i);
			}
			/* Drive charges (HeroActions_InitResources in the game progs)
			   last the whole set: full again only when a set starts, or a
			   match when sets are off */
			if (g_arena[match].Round <= 1 && (g_arena[match].SetFirstTo <= 0i || g_arena[match].SetGame <= 1i)) {
				userinfo.SetString(g_arena[match].Competitor[i], "*drivereset", "1");
			}
			/* per-round damage/hit tallies kept by ncPlayer::Damage */
			userinfo.SetString(g_arena[match].Competitor[i], "*rdmg", "");
			userinfo.SetString(g_arena[match].Competitor[i], "*rhits", "");
			Arena_SpawnCompetitor(match, g_arena[match].Competitor[i], i);
		}
	}

	g_arena[match].SuddenNoTimer = false;
	g_arena[match].LiveSince = time;
	g_arena[match].RoundDeadline = time + Arena_RoundTime(match);
}

/* Clients map this onto the shared match playlist, so a match hears one track. */
static void
Arena_NextMusic(int match)
{
	g_arena[match].MusicSerial = (int)floor(random() * 32768.0f);
}

static float
Arena_CountdownDuration(int match)
{
	if (g_arena[match].Shape == ARENASHAPE_BOSS) return 5.0f;
	if (g_arena[match].MatchHasGoneLive && g_arena[match].RoundCountdownTime > 0.0f) {
		return (g_arena[match].RoundCountdownTime);
	}
	return (autocvar_arena_countdownTime);
}

static float
Arena_CountdownStep(int match)
{
	if (g_arena[match].Shape == ARENASHAPE_BOSS) return 1.0f;
	if (g_arena[match].MatchHasGoneLive && g_arena[match].RoundCountdownStep > 0.0f) {
		return (g_arena[match].RoundCountdownStep);
	}
	return (1.0f);
}

/* MATCH_END in set play: count the game towards the set */
static void
Arena_SetGameEnded(int match)
{
	g_arena[match].Deadline = time + autocvar_arena_gameEndTime;
	if (g_arena[match].Result == ARENARESULT_WIN && g_arena[match].WinnerSlot > 0i) {
		int gside = Arena_SideForSlot(match, g_arena[match].WinnerSlot - 1i);
		int lead = 0i;
		int trail = 0i;
		string winner = Arena_WinnerName(match, g_arena[match].WinnerSlot - 1i);

		for (int ps = 0i; ps < g_arena[match].SlotCount; ps++) {
			if (Arena_SideForSlot(match, ps) == gside) {
				lead = max(lead, g_arena[match].Points[ps]);
				g_arena[match].SetGamesWon[ps]++;
			} else {
				trail = max(trail, g_arena[match].Points[ps]);
			}
		}
		g_arena[match].SetWins[gside]++;
		g_arena[match].SetLog = strzone(strcat(g_arena[match].SetLog, STRING_SET(g_arena[match].SetLog) ? " " : "",
			(gside == 1i) ? sprintf("%i-%i", lead, trail) : sprintf("%i-%i", trail, lead)));
		if (g_arena[match].SetWins[gside] >= g_arena[match].SetFirstTo) {
			g_arena[match].SetResult = SETRESULT_COMPLETE;
			g_arena[match].SetWinnerSide = gside;
			Arena_CenterprintAll(match, sprintf("%s ^7WINS THE SET %i-%i", winner,
				g_arena[match].SetWins[gside], g_arena[match].SetWins[3i - gside]));
			Arena_SetReport(match);
		} else {
			Arena_CenterprintAll(match, sprintf("%s ^7WINS GAME %i", winner, g_arena[match].SetGame));
		}
	} else if (g_arena[match].Result == ARENARESULT_DRAW) {
		g_arena[match].SetLog = strzone(strcat(g_arena[match].SetLog, STRING_SET(g_arena[match].SetLog) ? " " : "", "draw"));
		Arena_CenterprintAll(match, "GAME DRAWN");
	}
}

static void
Arena_EnterState(int match, int newState, int oldState)
{
	bool wasLive;

	switch (newState) {
	case ARENA_WARMUP:
		Arena_ClearMatchBookkeeping(match);
		for (entity p = world; (p = next.Player(p));) {
		if (Arena_PlayerMatch(p) != match) continue;
			if (Arena_PlayerState(match, p) == ARENASTATE_SPECTATOR) {
				continue;
			}
			if (p.team == TEAM_SPECTATOR) {
				continue;
			}
			if (Arena_PlayerState(match, p) == ARENASTATE_READY) {
				Arena_SpawnFreeplay(match, p);
			} else {
				Arena_SpawnWaitingView(match, p);
			}
		}
		break;

	case ARENA_COUNTDOWN:
		g_arena[match].Deadline = time + Arena_CountdownDuration(match);
		if (g_arena[match].Shape == ARENASHAPE_BOSS) {
			/* Reset once, reveal the boss for three seconds, then count down. */
			Arena_SetupRound(match);
			g_arena[match].Deadline += 3.0f;
			for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
				entity pl = g_arena[match].Competitor[i];
				if (!pl) continue;
				g_arena[match].CountdownFrozen[i] = pl;
				g_arena[match].CountdownMoveType[i] = pl.movetype;
				pl.velocity = [0, 0, 0];
				pl.movetype = MOVETYPE_NONE;
			}
		}
		g_arena[match].CountdownLast = -1i;
		break;

	case ARENA_LIVE:
		wasLive = g_arena[match].MatchHasGoneLive;
		g_arena[match].MatchHasGoneLive = true;
		if (!wasLive) {
			Arena_NextMusic(match);
		}
		if (!wasLive && g_arena[match].Promo == ARENAPROMO_ROTATE) {
			g_arena[match].PromotionTurn++;
			userinfo.SetInteger(g_arena[match].Competitor[0], "*arena_turn", g_arena[match].PromotionTurn);
		}
		if (g_arena[match].Shape != ARENASHAPE_BOSS) Arena_SetupRound(match);
		g_arena[match].LiveSince = time;
		g_arena[match].RoundDeadline = time + Arena_RoundTime(match);
		if (g_arenaHook_RoundStart) {
			g_arenaHook_RoundStart(match);
		}
		Arena_CenterprintAll(match, "FIGHT!");
		if (wasLive) {
			Arena_PlaySound(match, "common/countdown-end-mini.ogg");
		} else {
			Arena_PlaySound(match, "common/countdown-end.ogg");
		}
		break;

	case ARENA_SUDDEN_DEATH:
		if (oldState == ARENA_COUNTDOWN) {
			if (!g_arena[match].MatchHasGoneLive) {
				Arena_NextMusic(match);
			}
			g_arena[match].MatchHasGoneLive = true;
			if (g_arena[match].Shape != ARENASHAPE_BOSS) Arena_SetupRound(match);
			g_arena[match].LiveSince = time;
			g_arena[match].RoundDeadline = time + Arena_RoundTime(match);
			g_arena[match].SuddenNoTimer = true;
			if (g_arenaHook_RoundStart) {
				g_arenaHook_RoundStart(match);
			}
		}
		if (g_arenaHook_SuddenDeath) {
			g_arenaHook_SuddenDeath(match);
		}
		Arena_CenterprintAll(match, "SUDDEN DEATH");
		break;

	case ARENA_ROUND_END:
		g_arena[match].Deadline = time + autocvar_arena_roundEndTime;
		break;

	case ARENA_SELECT:
		/* the caller set SetLock[] and SetCounterSide */
		{
			bool allLocked = true;
			for (int ls = 0i; ls < g_arena[match].SlotCount; ls++) {
				if (g_arena[match].SetLock[ls] == 0i) {
					allLocked = false;
				}
				g_arena[match].SetVote[ls] = SETVOTE_NONE;
				if (g_arena[match].Competitor[ls]) {
					Arena_SpawnWaitingView(match, g_arena[match].Competitor[ls]);
				}
			}
			if (allLocked) {
				g_arena[match].Deadline = time + autocvar_arena_revealTime;
			} else if (g_arena[match].SetCounterSide > 0i) {
				g_arena[match].Deadline = time + autocvar_arena_counterpickTime;
				Arena_CenterprintAll(match, "CHANGE HERO?");
			} else {
				g_arena[match].Deadline = time + autocvar_arena_selectTime;
				Arena_CenterprintAll(match, "CHOOSE YOUR HERO");
			}
		}
		break;

	case ARENA_SET_END:
		for (int vs = 0i; vs < ARENA_MAXSLOTS; vs++) {
			g_arena[match].SetVote[vs] = SETVOTE_NONE;
		}
		g_arena[match].SetLobbyLead = 0i;
		g_arena[match].SetLobbyLeadEnt = __NULL__;
		g_arena[match].SetLobbyCode = "";
		if (g_arena[match].SetResult == SETRESULT_FORFEIT) {
			g_arena[match].Deadline = time + autocvar_arena_forfeitTime;
		} else {
			g_arena[match].Deadline = time + autocvar_arena_voteTime;
		}
		break;

	case ARENA_MATCH_END:
		if (g_arena[match].SetFirstTo > 0i) {
			Arena_SetGameEnded(match);
			break;
		}
		g_arena[match].Deadline = time + autocvar_arena_matchEndTime;
		if (g_arena[match].Result == ARENARESULT_VOID) {
			Arena_CenterprintAll(match, "MATCH ENDED - NO RESULT");
		} else if (g_arena[match].Result == ARENARESULT_DRAW) {
			Arena_CenterprintAll(match, "MATCH DRAW");
		} else if (g_arena[match].WinnerSlot > 0i && g_arena[match].Competitor[g_arena[match].WinnerSlot - 1i]) {
			Arena_CenterprintAll(match, sprintf("%s ^7WINS THE MATCH",
				Arena_WinnerName(match, g_arena[match].WinnerSlot - 1i)));
		}
		break;
	}
}

static void
Arena_Transition(int match, int newState, int reason)
{
	int oldState = g_arena[match].State;

	if (Arena_TransitionAllowed(match, oldState, newState) == false) {
		print(sprintf("Arena: illegal transition %i -> %i (reason %i)\n",
			oldState, newState, reason));
		return;
	}

	Arena_ExitState(match, oldState);

	g_arena[match].TransitionFrom = oldState;
	g_arena[match].State = newState;
	g_arena[match].StateTime = time;
	g_arena[match].LastReason = reason;

	Arena_EnterState(match, newState, oldState);
	Arena_ValidateInvariants(match);
	Arena_BroadcastState(match);
}

static void
Arena_CancelPendingMatchup(int match, int reason)
{
	int i;
	entity c;

	for (i = g_arena[match].SlotCount - 1i; i >= 0i; i--) {
		c = g_arena[match].Competitor[i];
		g_arena[match].Competitor[i] = __NULL__;
		if (c) {
			Arena_SetPlayerState(match, c, ARENASTATE_READY);
			Arena_QueuePushFront(match, c);
		}
	}

	Arena_ClearMatchBookkeeping(match);
	Arena_Transition(match, ARENA_WARMUP, reason);
}

static void
Arena_VoidMatch(int match, int reason)
{
	g_arena[match].Result = ARENARESULT_VOID;
	g_arena[match].WinnerSlot = 0;
	Arena_Transition(match, ARENA_MATCH_END, reason);
}

static void
Arena_HandleCompetitorDeparture(int match, int reason)
{
	if (g_arena[match].SetFirstTo > 0i && g_arena[match].SetGame > 0i) {
		if (g_arena[match].State == ARENA_SET_END) {
			if (g_arena[match].DepartSlot >= 0i) {
				g_arena[match].SetVote[g_arena[match].DepartSlot] = SETVOTE_LEAVE;
			}
			return;
		}
		if (g_arena[match].SetResult == SETRESULT_NONE && g_arena[match].State != ARENA_WARMUP) {
			Arena_SetForfeit(match, g_arena[match].DepartSlot);
			return;
		}
		if (g_arena[match].State == ARENA_MATCH_END) {
			/* the set was decided; the leaver just skips the vote */
			return;
		}
	}

	switch (g_arena[match].State) {
	case ARENA_WARMUP:
		break;
	case ARENA_COUNTDOWN:
		if (g_arena[match].MatchHasGoneLive == false) {
			Arena_CancelPendingMatchup(match, reason);
		} else {
			Arena_VoidMatch(match, reason);
		}
		break;
	case ARENA_LIVE:
	case ARENA_SUDDEN_DEATH:
	case ARENA_ROUND_END:
		Arena_VoidMatch(match, reason);
		break;
	case ARENA_MATCH_END:
		break;
	}
}

static void
Arena_ApplyParticipationShell(int match, entity pl, int oldState, int newState)
{
	if (newState == ARENASTATE_READY) {
		/* The round roster is fixed at countdown. Ready-up cannot leave an
		 * outsider's freeplay body alive in an ongoing match. */
		if (g_arena[match].State != ARENA_WARMUP && !Arena_IsCompetitor(match, pl)) {
			Arena_DemoteToFakeSpec(match, pl);
			return;
		}
		if (pl.team == TEAM_SPECTATOR || oldState == ARENASTATE_SPECTATOR) {
			if (g_arena[match].State == ARENA_WARMUP) {
				Arena_SpawnFreeplay(match, pl);
			} else {
				Arena_DemoteToFakeSpec(match, pl);
			}
		} else {
			Arena_EnsureFreeplay(match, pl);
		}
	} else if (newState == ARENASTATE_SPECTATOR) {
		Arena_MakePureSpectator(match, pl);
	}
}

void
Arena_ChangeParticipation(int match, entity pl, int newState, int reason)
{
	int oldState;
	int savedLife;
	bool wasCompetitor;
	bool skipShell;
	bool transitioned;

	if (!pl) {
		return;
	}

	oldState = Arena_PlayerState(match, pl);
	wasCompetitor = (oldState == ARENASTATE_COMPETITOR) || Arena_IsCompetitor(match, pl);
	skipShell = (reason == ARENAREASON_DISCONNECT);

	/* competitors keep their slot until a real departure, not a ready-up */
	if (wasCompetitor && newState == ARENASTATE_READY) {
		return;
	}

	Arena_QueueRemove(match, pl);
	g_arena[match].DepartSlot = Arena_SlotForPlayer(match, pl);
	if (wasCompetitor && newState != ARENASTATE_COMPETITOR) {
		Arena_ReleaseSlot(match, pl);
	}

	Arena_SetPlayerState(match, pl, newState);

	if (newState == ARENASTATE_READY) {
		Arena_QueueAppend(match, pl);
		/* Rejoining during a match-end delay keeps a temporary spectator body,
		 * but must restore the internal team before promotion examines the queue. */
		if (pl.team == TEAM_SPECTATOR || g_arena[match].Shape == ARENASHAPE_BOSS)
			ents.Input(pl, "SetTeam", itos(Arena_WaitingTeam(match)), pl);
	}

	/* Spectate must own the pure-spec shell before a cancel transition:
	 * WARMUP entry skips SPECTATOR players and would otherwise leave them
	 * on a competitor/freeplay body. */
	if (skipShell == false && newState == ARENASTATE_SPECTATOR) {
		Arena_MakePureSpectator(match, pl);
	}

	savedLife = g_arena[match].State;
	if (wasCompetitor && newState != ARENASTATE_COMPETITOR) {
		Arena_HandleCompetitorDeparture(match, reason);
	}
	transitioned = (g_arena[match].State != savedLife);

	if (skipShell == false && transitioned == false && newState != ARENASTATE_SPECTATOR) {
		Arena_ApplyParticipationShell(match, pl, oldState, newState);
	}

	Arena_ValidateInvariants(match);
	Arena_BroadcastState(match);
}

/* =========================================================================
 * Semantic match operations
 * ========================================================================= */
static int
Arena_DefaultRoundTest(int match)
{
	int occupied = 0i;
	int aliveCount = 0i;
	int aliveSlot = 0i;

	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		entity c = g_arena[match].Competitor[i];
		if (!c) {
			continue;
		}
		occupied++;
		if (is.Alive(c)) {
			aliveCount++;
			aliveSlot = i + 1i;
		}
	}

	if (occupied < 1i) {
		return (0i);
	}
	if (aliveCount == occupied) {
		return (0i);
	}
	if (aliveCount == 1i) {
		return (aliveSlot);
	}
	if (aliveCount == 0i) {
		return (-1i);
	}
	return (0i);
}

static int
Arena_EvaluateRound(int match)
{
	if (g_arenaHook_RoundWinTest) {
		return (g_arenaHook_RoundWinTest(match));
	}
	return (Arena_DefaultRoundTest(match));
}

/* Scores and winner-stays operate on sides for 2v2, on slots for Duel. */
int Arena_TeamForSlot(int match, int slot)
{
	if (g_arena[match].Shape == ARENASHAPE_1V1) return slot + 1;
	if (g_arena[match].Shape == ARENASHAPE_BOSS) return slot == 0 ? 1 : 2;
	return slot < g_arena[match].SlotCount / 2 ? 1 : 2;
}

bool Arena_SlotsShareScore(int match, int first, int second)
{
	if (g_arena[match].Shape == ARENASHAPE_1V1) return first == second;
	return Arena_TeamForSlot(match, first) == Arena_TeamForSlot(match, second);
}

string Arena_WinnerName(int match, int slot)
{
	if (g_arena[match].Shape == ARENASHAPE_BOSS && slot > 0) return "CHALLENGERS";
	if (g_arena[match].Shape == ARENASHAPE_2V2)
		return Arena_TeamForSlot(match, slot) == 1 ? "BLUE TEAM" : "RED TEAM";
	entity pl = Arena_CompetitorAt(match, slot);
	return pl ? pl.netname : "";
}

static void
Arena_ResolveRound(int match, int winTest)
{
	if (winTest == -1i) {
		g_arena[match].RoundResult = ARENARESULT_DRAW;
		g_arena[match].RoundWinnerSlot = 0;
		for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
			if (g_arena[match].Competitor[i]) {
				g_arena[match].Points[i]++;
			}
		}
		Arena_CenterprintAll(match, "DRAW");
	} else if (winTest > 0i) {
		g_arena[match].RoundResult = ARENARESULT_WIN;
		g_arena[match].RoundWinnerSlot = winTest;
		for (int i = 0; i < g_arena[match].SlotCount; i++) {
			if (Arena_SlotsShareScore(match, i, winTest - 1)) g_arena[match].Points[i]++;
		}
		entity winner = g_arena[match].Competitor[winTest - 1i];
		if (winner) {
			Arena_CenterprintAll(match, sprintf("%s ^7wins the round", Arena_WinnerName(match, winTest - 1)));
		}
	} else {
		return;
	}

	if (g_arenaHook_RoundEnd) {
		g_arenaHook_RoundEnd(match);
	}

	Arena_Transition(match, ARENA_ROUND_END, ARENAREASON_ROUND_RESOLVED);
}

static int
Arena_LeaderSlot(int match)
{
	int best = -1i;
	int bestSlot = 0i;
	bool tie = false;

	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		/* Teammates share a point total; only compare each side once. */
		if (i > 0 && Arena_SlotsShareScore(match, i, i - 1)) continue;
		if (!g_arena[match].Competitor[i]) {
			continue;
		}
		if (g_arena[match].Points[i] > best) {
			best = g_arena[match].Points[i];
			bestSlot = i + 1i;
			tie = false;
		} else if (g_arena[match].Points[i] == best) {
			tie = true;
		}
	}

	return (tie ? 0i : bestSlot);
}

static void
Arena_AwardMatchWin(int match, int winnerSlot)
{
	int limit = (int)autocvar_arena_matchWinLimit;
	string champions = "";

	if (winnerSlot <= 0i) {
		return;
	}
	for (int i = 0i; i < g_arena[match].SlotCount; i++) {
		entity c = g_arena[match].Competitor[i];
		if (!c || !Arena_SlotsShareScore(match, i, winnerSlot - 1i)) {
			continue;
		}
		int wins = userinfo.GetInteger(c, "*arena_mwins") + 1i;
		userinfo.SetInteger(c, "*arena_mwins", wins);
		if (limit > 0i) {
			bprint(PRINT_HIGH, sprintf("%s ^7has %i / %i match wins.\n", c.netname, wins, limit));
			if (wins >= limit) {
				champions = STRING_SET(champions) ? strcat(champions, " + ", c.netname) : c.netname;
			}
		}
	}
	if (STRING_SET(champions) && !STRING_SET(g_arenaChampion)) {
		g_arenaChampion = strzone(champions);
	}
}

static void
Arena_ResolveMatch(int match, int resultType, int winnerSlot, int reason)
{
	g_arena[match].Result = resultType;
	g_arena[match].WinnerSlot = winnerSlot;
	if (resultType == ARENARESULT_WIN) {
		Arena_AwardMatchWin(match, winnerSlot);
	}
	Arena_Transition(match, ARENA_MATCH_END, reason);
}

static void
Arena_BeginMatch(int match)
{
	int slot;
	int assigned;
	entity pl;

	/* Snapshot the ready roster for this match; arrivals wait until rotation.
	 * Choosing the oldest boss turn across the whole queue avoids starving
	 * challengers when the ready population exceeds the eight-player cap. */
	if (g_arena[match].Shape == ARENASHAPE_BOSS)
		g_arena[match].SlotCount = (int)bound(2, Arena_ReadyCount(match), ARENA_MAXSLOTS);
	if (g_arena[match].Promo == ARENAPROMO_ROTATE && g_arena[match].QueueCount > 0) {
		entity nextBoss = g_arena[match].Queue[0];
		for (int q = 1; q < g_arena[match].QueueCount; q++) {
			entity candidate = g_arena[match].Queue[q];
			if (userinfo.GetInteger(candidate, "*arena_turn") < userinfo.GetInteger(nextBoss, "*arena_turn"))
				nextBoss = candidate;
		}
		Arena_QueueRemove(match, nextBoss);
		Arena_QueuePushFront(match, nextBoss);
	}

	for (slot = 0i; slot < ARENA_MAXSLOTS; slot++) {
		g_arena[match].Competitor[slot] = __NULL__;
		g_arena[match].Points[slot] = 0i;
	}

	assigned = 0i;
	for (slot = 0i; slot < g_arena[match].SlotCount; slot++) {
		pl = Arena_QueuePopFront(match);
		while (pl && (pl.team == TEAM_SPECTATOR || Arena_PlayerState(match, pl) == ARENASTATE_SPECTATOR)) {
			pl = Arena_QueuePopFront(match);
		}
		if (!pl) {
			break;
		}
		Arena_AssignSlot(match, pl, slot);
		assigned++;
	}

	if (assigned < g_arena[match].SlotCount) {
		for (slot = assigned - 1i; slot >= 0i; slot--) {
			pl = g_arena[match].Competitor[slot];
			g_arena[match].Competitor[slot] = __NULL__;
			if (pl) {
				Arena_SetPlayerState(match, pl, ARENASTATE_READY);
				Arena_QueuePushFront(match, pl);
			}
		}
		if (g_arena[match].State != ARENA_WARMUP) {
			Arena_Transition(match, ARENA_WARMUP, ARENAREASON_INVALID_ROSTER);
		}
		return;
	}

	g_arena[match].Round = 1;
	g_arena[match].MatchHasGoneLive = false;
	g_arena[match].Result = ARENARESULT_NONE;
	g_arena[match].WinnerSlot = 0;
	g_arena[match].RoundResult = ARENARESULT_NONE;
	g_arena[match].RoundWinnerSlot = 0;
	g_arena[match].Tiebreaker = false;
	g_arena[match].SuddenNoTimer = false;
	if (g_arenaHook_MatchReady) g_arenaHook_MatchReady(match);

	if (g_arena[match].SetFirstTo > 0i) {
		/* a new set between whoever was seated */
		g_arena[match].SetGame = 1i;
		g_arena[match].SetWins[1] = 0i;
		g_arena[match].SetWins[2] = 0i;
		g_arena[match].SetRunbacks = 0i;
		g_arena[match].SetResult = SETRESULT_NONE;
		g_arena[match].SetWinnerSide = 0i;
		g_arena[match].SetCounterSide = 0i;
		g_arena[match].SetLog = "";
		g_arena[match].SetLeft = "";
		for (slot = 0i; slot < ARENA_MAXSLOTS; slot++) {
			g_arena[match].SetLock[slot] = 0i;
			g_arena[match].SetVote[slot] = SETVOTE_NONE;
			g_arena[match].SetGamesWon[slot] = 0i;
			g_arena[match].SetSeat[slot] = g_arena[match].Competitor[slot];
		}
		Arena_Transition(match, ARENA_SELECT, ARENAREASON_NORMAL);
		return;
	}

	Arena_Transition(match, ARENA_COUNTDOWN, ARENAREASON_NORMAL);
}

/* =========================================================================
 * Set play (fighting-game style sets; see arena.h). Included by arena.qc,
 * so it shares the director's static helpers. Every function takes the
 * match it runs in, like the rest of the director.
 * ========================================================================= */

/* next game of a set, or the first game of a rematch: same competitors */
static void
Arena_BeginGame(int match)
{
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		g_arena[match].Points[i] = 0i;
	}
	g_arena[match].Round = 1;
	g_arena[match].MatchHasGoneLive = false;
	g_arena[match].Result = ARENARESULT_NONE;
	g_arena[match].WinnerSlot = 0;
	g_arena[match].RoundResult = ARENARESULT_NONE;
	g_arena[match].RoundWinnerSlot = 0;
	g_arena[match].Tiebreaker = false;
	g_arena[match].SuddenNoTimer = false;
	Arena_Transition(match, ARENA_SELECT, ARENAREASON_NORMAL);
}

static string
Arena_RandomHero(void)
{
	int total = teams.TotalClasses(1);
	if (total <= 0i) {
		return ("");
	}
	return (teams.ClassForIndex(1, (int)floor(random() * total) % total));
}

static void
Arena_TickSelect(int match)
{
	bool allLocked = true;
	int i;
	entity c;

	for (i = 0i; i < g_arena[match].SlotCount; i++) {
		c = g_arena[match].Competitor[i];
		/* bots keep the hero arena_bots.qc gave them (or get one) and lock at once */
		if (c && clienttype(c) == CLIENTTYPE_BOT && g_arena[match].SetLock[i] == 0i) {
			if (STRING_SET(userinfo.GetString(c, "*hero")) == false) {
				Hero_TrySelectEx(c, Arena_RandomHero(), false);
			}
			g_arena[match].SetLock[i] = 1i;
			Arena_BroadcastState(match);
		}
		if (g_arena[match].SetLock[i] == 0i) {
			allLocked = false;
		}
	}

	/* everyone locked: show both picks for a moment, then fight */
	if (allLocked && g_arena[match].Deadline > time + autocvar_arena_revealTime) {
		g_arena[match].Deadline = time + autocvar_arena_revealTime;
		Arena_BroadcastState(match);
	}

	if (time < g_arena[match].Deadline) {
		return;
	}

	for (i = 0i; i < g_arena[match].SlotCount; i++) {
		c = g_arena[match].Competitor[i];
		if (!c) {
			continue;
		}
		if (STRING_SET(userinfo.GetString(c, "*hero")) == false) {
			Hero_TrySelectEx(c, Arena_RandomHero(), false);
		}
		g_arena[match].SetLock[i] = 1i;
	}

	Arena_Transition(match, ARENA_COUNTDOWN, ARENAREASON_NORMAL);
}

bool
Arena_HeroLocked(int match, entity pl)
{
	int slot;

	if (g_arena[match].SetFirstTo <= 0i) {
		return (false);
	}
	slot = Arena_SlotForPlayer(match, pl);
	if (slot < 0i) {
		return (false);
	}
	/* heroes change only during SELECT, and only while unlocked */
	if (g_arena[match].State != ARENA_SELECT) {
		return (true);
	}
	return (g_arena[match].SetLock[slot] != 0i);
}

static void
Arena_LockHero(int match, entity pl)
{
	int slot = Arena_SlotForPlayer(match, pl);

	if (g_arena[match].State != ARENA_SELECT || slot < 0i) {
		return;
	}
	if (STRING_SET(userinfo.GetString(pl, "*hero")) == false) {
		centerprint(pl, "Pick a hero first");
		return;
	}
	g_arena[match].SetLock[slot] = 1i;
	Arena_BroadcastState(match);
}

static bool
Arena_SideBehind(int match, int side)
{
	int mine = g_arena[match].SetWins[side];
	int theirs = g_arena[match].SetWins[3i - side];
	int myPts = 0i;
	int theirPts = 0i;

	if (mine != theirs) {
		return (mine < theirs);
	}
	for (int i = 0i; i < g_arena[match].SlotCount; i++) {
		if (Arena_SideForSlot(match, i) == side) {
			myPts = max(myPts, g_arena[match].Points[i]);
		} else {
			theirPts = max(theirPts, g_arena[match].Points[i]);
		}
	}
	return (myPts < theirPts);
}

static void
Arena_SetForfeit(int match, int departSlot)
{
	int side;
	entity leaver;
	string leaverName;

	if (departSlot < 0i) {
		/* not a seated competitor after all: the roster is broken */
		Arena_SetClose(match, "void");
		return;
	}

	side = Arena_SideForSlot(match, departSlot);
	leaver = g_arena[match].SetSeat[departSlot];
	leaverName = leaver ? leaver.netname : "?";
	g_arena[match].SetResult = SETRESULT_FORFEIT;
	g_arena[match].SetWinnerSide = 3i - side;
	g_arena[match].SetLeft = strzone(sprintf("%s %s", leaverName,
		Arena_SideBehind(match, side) ? "behind" : "even"));
	g_arena[match].SetVote[departSlot] = SETVOTE_LEAVE;
	Arena_SetReport(match);
	Arena_CenterprintAll(match, sprintf("%s ^7LEFT THE SET", leaverName));
	Arena_Transition(match, ARENA_SET_END, ARENAREASON_PARTICIPANT_LEFT);
}

/* tells the engine about a finished set (Bulwark Live fighter records);
   an engine without these commands ignores them */
static void
Arena_SetReport(int match)
{
	int outcome;
	int side;
	entity c;

	for (int i = 0i; i < g_arena[match].SlotCount; i++) {
		c = g_arena[match].SetSeat[i];
		if (!c) {
			continue;
		}
		side = Arena_SideForSlot(match, i);
		if (g_arena[match].SetResult == SETRESULT_FORFEIT && g_arena[match].SetVote[i] == SETVOTE_LEAVE) {
			outcome = 2i;	/* left; the engine knows whether it was a quit or a drop */
		} else if (side == g_arena[match].SetWinnerSide) {
			outcome = 0i;
		} else {
			outcome = 1i;
		}
		localcmd(sprintf("live_set_seat %i %i %i %i %i %s\n", (int)num_for_edict(c), side, outcome,
			(outcome == 2i && Arena_SideBehind(match, side)) ? 1i : 0i, g_arena[match].SetGamesWon[i],
			userinfo.GetString(c, "*hero")));
	}
	localcmd(sprintf("live_set_report %i %i %i\n", (g_arena[match].SetResult == SETRESULT_FORFEIT) ? 1i : 0i,
		g_arena[match].SetFirstTo, (g_arena[match].SetRunbacks > 0i) ? 1i : 0i));
}

static void
Arena_SetClose(int match, string why)
{
	entity c;

	g_arena[match].SetSerial++;
	g_arena[match].SetClosed = why;
	g_arena[match].SetGame = 0i;
	g_arena[match].SetResult = SETRESULT_NONE;
	g_arena[match].SetCounterSide = 0i;

	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		c = g_arena[match].Competitor[i];
		g_arena[match].Competitor[i] = __NULL__;
		g_arena[match].Points[i] = 0i;
		g_arena[match].SetLock[i] = 0i;
		g_arena[match].SetVote[i] = SETVOTE_NONE;
		g_arena[match].SetSeat[i] = __NULL__;
		if (c) {
			/* never auto-join them again: they are on their way out */
			userinfo.SetString(c, "*arena_setdone", "1");
			Arena_SetPlayerState(match, c, ARENASTATE_NOTREADY);
		}
	}
	Arena_CenterprintAll(match, (why == "time" || why == "rematch declined") ? "SET OVER" :
		(why == "lobby") ? "TO THE LOBBY" : "");
	Arena_Transition(match, ARENA_WARMUP, ARENAREASON_SET_CLOSED);
}

static void
Arena_SetVote(int match, entity pl, int vote)
{
	int slot = Arena_SlotForPlayer(match, pl);

	if (g_arena[match].State != ARENA_SET_END || slot < 0i) {
		return;
	}
	if (g_arena[match].SetResult == SETRESULT_FORFEIT && vote != SETVOTE_LEAVE) {
		return;	/* nobody to rematch */
	}
	g_arena[match].SetVote[slot] = vote;
	/* whoever asks for the lobby first leads it */
	if (vote == SETVOTE_LOBBY && g_arena[match].SetLobbyLead == 0i) {
		g_arena[match].SetLobbyLead = slot + 1i;
		g_arena[match].SetLobbyLeadEnt = pl;
	}
	Arena_BroadcastState(match);
}

static void
Arena_TickSetEnd(int match)
{
	bool everyone = true;
	bool anyLeave = false;
	int i;
	entity c;

	if (g_arena[match].SetResult == SETRESULT_FORFEIT) {
		if (time >= g_arena[match].Deadline) {
			Arena_SetClose(match, "left");
		}
		return;
	}

	for (i = 0i; i < g_arena[match].SlotCount; i++) {
		c = g_arena[match].Competitor[i];
		/* a bot always takes the runback */
		if (c && clienttype(c) == CLIENTTYPE_BOT && g_arena[match].SetVote[i] == SETVOTE_NONE) {
			g_arena[match].SetVote[i] = SETVOTE_REMATCH;
		}
		if (!c || g_arena[match].SetVote[i] == SETVOTE_LEAVE) {
			anyLeave = true;
		} else if (g_arena[match].SetVote[i] == SETVOTE_NONE) {
			everyone = false;
		}
	}

	if (anyLeave) {
		Arena_SetClose(match, "rematch declined");
		return;
	}

	/* everyone goes on, and someone asked for the lobby: all go there
	   (it can start the same duel again, so a rematch voter loses nothing) */
	if (everyone) {
		for (i = 0i; i < g_arena[match].SlotCount; i++) {
			if (g_arena[match].SetVote[i] == SETVOTE_LOBBY) {
				Arena_SetClose(match, "lobby");
				return;
			}
		}
	}

	if (everyone) {
		/* runback: same competitors, a fresh set */
		g_arena[match].SetRunbacks++;
		g_arena[match].SetGame = 1i;
		g_arena[match].SetWins[1] = 0i;
		g_arena[match].SetWins[2] = 0i;
		g_arena[match].SetResult = SETRESULT_NONE;
		g_arena[match].SetWinnerSide = 0i;
		g_arena[match].SetCounterSide = 0i;
		g_arena[match].SetLog = "";
		g_arena[match].SetLeft = "";
		for (i = 0i; i < ARENA_MAXSLOTS; i++) {
			g_arena[match].SetLock[i] = (g_arena[match].SetVote[i] == SETVOTE_REMATCH) ? 1i : 0i;
			g_arena[match].SetGamesWon[i] = 0i;
		}
		Arena_CenterprintAll(match, "REMATCH!");
		Arena_BeginGame(match);
		return;
	}

	if (time >= g_arena[match].Deadline) {
		Arena_SetClose(match, "time");
	}
}

/* MATCH_END is over: the next game of the set, the set's end, or a void */
static void
Arena_SetNextGame(int match)
{
	int loser = 0i;

	if (g_arena[match].Result == ARENARESULT_VOID) {
		Arena_SetClose(match, "void");
		return;
	}
	if (g_arena[match].SetResult != SETRESULT_NONE) {
		Arena_Transition(match, ARENA_SET_END, ARENAREASON_MATCH_COMPLETE);
		return;
	}
	if (g_arena[match].Result == ARENARESULT_WIN && g_arena[match].WinnerSlot > 0i) {
		loser = 3i - Arena_SideForSlot(match, g_arena[match].WinnerSlot - 1i);
	}
	g_arena[match].SetGame++;
	g_arena[match].SetCounterSide = loser;
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		g_arena[match].SetLock[i] = (loser == 0i || Arena_SideForSlot(match, i) == loser) ? 0i : 1i;
	}
	Arena_BeginGame(match);
}

static void
Arena_Promote(int match)
{
	int winnerSlot = g_arena[match].WinnerSlot;
	int result = g_arena[match].Result;
	entity winner;
	entity c;
	int i;

	if (result == ARENARESULT_VOID || result == ARENARESULT_NONE) {
		for (i = g_arena[match].SlotCount - 1i; i >= 0i; i--) {
			c = g_arena[match].Competitor[i];
			g_arena[match].Competitor[i] = __NULL__;
			g_arena[match].Points[i] = 0i;
			if (!c) {
				continue;
			}
			Arena_SetPlayerState(match, c, ARENASTATE_READY);
			Arena_QueuePushFront(match, c);
		}
		for (i = g_arena[match].SlotCount; i < ARENA_MAXSLOTS; i++) {
			g_arena[match].Competitor[i] = __NULL__;
			g_arena[match].Points[i] = 0i;
		}
	} else {
		winner = __NULL__;
		if (g_arena[match].Promo == ARENAPROMO_WINNERSTAYS && result == ARENARESULT_WIN && winnerSlot > 0i) {
			winner = g_arena[match].Competitor[winnerSlot - 1i];
		}
		for (i = 0i; i < ARENA_MAXSLOTS; i++) {
			c = g_arena[match].Competitor[i];
			g_arena[match].Competitor[i] = __NULL__;
			g_arena[match].Points[i] = 0i;
			if (!c) {
				continue;
			}
			Arena_SetPlayerState(match, c, ARENASTATE_READY);
			if (winner && Arena_SlotsShareScore(match, i, winnerSlot - 1)) {
				Arena_QueuePushFront(match, c);
			} else {
				Arena_QueueAppend(match, c);
			}
		}
	}

	g_arena[match].Result = ARENARESULT_NONE;
	g_arena[match].WinnerSlot = 0;
	g_arena[match].MatchHasGoneLive = false;
	g_arena[match].Round = 0;
	g_arena[match].Tiebreaker = false;

	if (Arena_ReadyCount(match) >= g_arena[match].MinReady) {
		Arena_BeginMatch(match);
	} else {
		Arena_Transition(match, ARENA_WARMUP, ARENAREASON_MATCH_COMPLETE);
	}
}

/* =========================================================================
 * Per-state ticks — only decide when to leave
 * ========================================================================= */
static void
Arena_TickWarmup(int match)
{
	/* set play is matchmade: everyone who came in is there to play, except
	   those whose set just closed (they are on their way out) */
	if (g_arena[match].SetFirstTo > 0i) {
		for (entity p = world; (p = next.Player(p));) {
			if (Arena_PlayerMatch(p) != match || Arena_PlayerState(match, p) != ARENASTATE_NOTREADY) {
				continue;
			}
			if (p.team == TEAM_SPECTATOR || STRING_SET(userinfo.GetString(p, "*arena_setdone"))) {
				continue;
			}
			Arena_ChangeParticipation(match, p, ARENASTATE_READY, ARENAREASON_NORMAL);
		}
		/* a set is for the players: bots alone don't start one, and the
		   players are seated ahead of bots. A lobby's server seats its bots
		   before the host's client is in, and the bot quota then drops one of
		   them for the player: a set between those two would forfeit before
		   the player ever saw it */
		bool human = false;
		for (int q = g_arena[match].QueueCount - 1i; q >= 0i; q--) {
			entity h = g_arena[match].Queue[q];
			if (h && clienttype(h) != CLIENTTYPE_BOT) {
				human = true;
			}
		}
		if (human == false) {
			return;
		}
		/* and the server's player list has settled: the bot quota drops a
		   bot a moment after a player joins, and that bot may be the one a
		   set would seat */
		int inMatch = 0i;
		for (entity m = world; (m = next.Player(m));) {
			if (Arena_PlayerMatch(m) == match) {
				inMatch++;
			}
		}
		if (inMatch != g_arena[match].SetSettleCount) {
			g_arena[match].SetSettleCount = inMatch;
			g_arena[match].SetSettleAt = time + 1.5;
			return;
		}
		if (time < g_arena[match].SetSettleAt) {
			return;
		}
		/* stable: bots move behind the players, each side keeps its order */
		int nq = g_arena[match].QueueCount;
		entity sorted[ARENA_MAXQUEUE];
		int n = 0i;
		for (int a = 0i; a < nq; a++) {
			if (g_arena[match].Queue[a] && clienttype(g_arena[match].Queue[a]) != CLIENTTYPE_BOT) {
				sorted[n] = g_arena[match].Queue[a];
				n++;
			}
		}
		for (int b = 0i; b < nq; b++) {
			if (!g_arena[match].Queue[b] || clienttype(g_arena[match].Queue[b]) == CLIENTTYPE_BOT) {
				sorted[n] = g_arena[match].Queue[b];
				n++;
			}
		}
		for (int c = 0i; c < nq; c++) {
			g_arena[match].Queue[c] = sorted[c];
		}
	}

	if (Arena_ReadyCount(match) >= g_arena[match].MinReady) {
		Arena_BeginMatch(match);
	}
}

static void
Arena_TickCountdown(int match)
{
	float step;
	int ticksLeft;

	if (Arena_CompetitorCount(match) < g_arena[match].SlotCount) {
		if (g_arena[match].MatchHasGoneLive == false) {
			Arena_CancelPendingMatchup(match, ARENAREASON_INVALID_ROSTER);
		} else {
			Arena_VoidMatch(match, ARENAREASON_INVALID_ROSTER);
		}
		return;
	}

	if (g_arena[match].Shape == ARENASHAPE_BOSS && time < g_arena[match].StateTime + 3.0f) return;

	step = Arena_CountdownStep(match);
	if (step < 0.05f) {
		step = 0.05f;
	}
	ticksLeft = (int)ceil((g_arena[match].Deadline - time) / step);
	if (ticksLeft != g_arena[match].CountdownLast && ticksLeft > 0i) {
		g_arena[match].CountdownLast = ticksLeft;
		/* Publish each tick immediately, including the faster inter-round count. */
		Arena_Publish(match, "arena_countdown", itos(ticksLeft));
		if (g_arena[match].MatchHasGoneLive) {
			Arena_PlaySound(match, "common/countdown-mini.ogg");
		} else {
			Arena_PlaySound(match, "common/countdown.ogg");
		}
	}

	if (time >= g_arena[match].Deadline) {
		if (g_arena[match].Tiebreaker) {
			Arena_Transition(match, ARENA_SUDDEN_DEATH, ARENAREASON_NORMAL);
		} else {
			Arena_Transition(match, ARENA_LIVE, ARENAREASON_NORMAL);
		}
	}
}

static void
Arena_TickLive(int match)
{
	int result;

	if (time < g_arena[match].LiveSince + 0.25f) {
		return;
	}

	result = Arena_EvaluateRound(match);
	if (result != 0i) {
		Arena_ResolveRound(match, result);
		return;
	}

	if (g_arena[match].SuddenNoTimer == false && time >= g_arena[match].RoundDeadline) {
		/* a mode may decide the round on time instead of going to sudden
		   death; 0 from the hook (off, or a tie) keeps sudden death */
		if (g_arenaHook_TimeUp) {
			result = g_arenaHook_TimeUp(match);
			if (result != 0i) {
				Arena_ResolveRound(match, result);
				return;
			}
		}
		Arena_Transition(match, ARENA_SUDDEN_DEATH, ARENAREASON_TIME_EXPIRED);
	}
}

static void
Arena_TickSuddenDeath(int match)
{
	int result;

	if (time < g_arena[match].StateTime + 0.1f) {
		return;
	}

	if (g_arenaHook_SuddenDeathTick) {
		g_arenaHook_SuddenDeathTick(match);
	}

	result = Arena_EvaluateRound(match);
	if (result != 0i) {
		Arena_ResolveRound(match, result);
	}
}

static void
Arena_TickRoundEnd(int match)
{
	int leader;

	if (time < g_arena[match].Deadline) {
		return;
	}

	int winLimit = Arena_RoundWinLimit();

	/* set play: a game is first to a majority of its rounds */
	if (g_arena[match].SetFirstTo > 0i && winLimit <= 0i && g_arena[match].Tiebreaker == false) {
		leader = Arena_LeaderSlot(match);
		/* QC's && does not short-circuit: a level score (leader 0) must not
		   reach Points[leader - 1] in the same condition */
		if (leader > 0i) {
			if (g_arena[match].Points[leader - 1i] * 2i > g_arena[match].RoundLimit) {
				Arena_ResolveMatch(match, ARENARESULT_WIN, leader, ARENAREASON_MATCH_COMPLETE);
				return;
			}
		}
	}

	if (winLimit > 0i) {
		int top = 0i;
		for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
			if (g_arena[match].Competitor[i] && g_arena[match].Points[i] > top) {
				top = g_arena[match].Points[i];
			}
		}
		if (top >= winLimit) {
			leader = Arena_LeaderSlot(match);
			if (leader > 0i) {
				Arena_ResolveMatch(match, ARENARESULT_WIN, leader, ARENAREASON_MATCH_COMPLETE);
				return;
			}
			/* level at or past the limit: sudden-death tiebreaker */
			g_arena[match].Round++;
			g_arena[match].Tiebreaker = true;
			Arena_Transition(match, ARENA_COUNTDOWN, ARENAREASON_NORMAL);
			return;
		}
		g_arena[match].Round++;
		g_arena[match].Tiebreaker = false;
		Arena_Transition(match, ARENA_COUNTDOWN, ARENAREASON_NORMAL);
		return;
	}

	if (g_arena[match].SingleRound) {
		Arena_ResolveMatch(match, g_arena[match].RoundResult, g_arena[match].RoundWinnerSlot, ARENAREASON_MATCH_COMPLETE);
		return;
	}

	if (g_arena[match].Round >= g_arena[match].RoundLimit) {
		leader = Arena_LeaderSlot(match);
		if (leader > 0i) {
			Arena_ResolveMatch(match, ARENARESULT_WIN, leader, ARENAREASON_MATCH_COMPLETE);
			return;
		}
		g_arena[match].Round++;
		g_arena[match].Tiebreaker = true;
		Arena_Transition(match, ARENA_COUNTDOWN, ARENAREASON_NORMAL);
		return;
	}

	g_arena[match].Round++;
	g_arena[match].Tiebreaker = false;
	Arena_Transition(match, ARENA_COUNTDOWN, ARENAREASON_NORMAL);
}

static void
Arena_TickMatchEnd(int match)
{
	if (time < g_arena[match].Deadline) {
		return;
	}
	if (g_arena[match].SetFirstTo > 0i && g_arena[match].SetGame > 0i) {
		Arena_SetNextGame(match);
		return;
	}
	if (STRING_SET(g_arenaChampion)) {
		Arena_SessionBegin(sprintf("%s ^7WINS THE SESSION", g_arenaChampion));
		return;
	}
	Arena_Promote(match);
}

/* =========================================================================
 * Server time limit
 * ========================================================================= */
static void
Arena_SessionPrintAll(string msg)
{
	for (entity p = world; (p = next.Player(p));) {
		centerprint(p, msg);
	}
}

/* Show the client scoreboard/intermission camera (same packet the stock
   ncRuleDelegate::IntermissionCycle sends). */
static void
Arena_SessionSendIntermission(void)
{
	entity spot = find(world, ::classname, "info_intermission");

	WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
	WriteByte(MSG_MULTICAST, EV_INTERMISSION);
	if (spot) {
		vector ang = spot.angles;
		if (STRING_SET(spot.target)) {
			entity targ = find(world, ::targetname, spot.target);
			if (targ) {
				ang = vectoangles(targ.origin - spot.origin);
			}
		}
		WriteByte(MSG_MULTICAST, 1);
		WriteFloat(MSG_MULTICAST, ang[0]);
		WriteFloat(MSG_MULTICAST, ang[1]);
		WriteFloat(MSG_MULTICAST, ang[2]);
		WriteCoord(MSG_MULTICAST, spot.origin[0]);
		WriteCoord(MSG_MULTICAST, spot.origin[1]);
		WriteCoord(MSG_MULTICAST, spot.origin[2]);
		for (entity p = world; (p = next.Player(p));) {
			setorigin(p, spot.origin);
		}
	} else {
		WriteByte(MSG_MULTICAST, 0);
	}
	msg_entity = world;
	multicast([0,0,0], MULTICAST_ALL_R);
}

void
Arena_SessionBegin(string headline)
{
	if (g_arenaSessionEndAt > 0.0f) {
		return;
	}
	g_arenaSessionEndAt = time + max(1.0f, autocvar_arena_timelimitScoreTime);

	/* final scores: publish every match once more before freezing */
	for (int m = 0i; m < g_arenaMatchCount; m++) {
		Arena_BroadcastState(m);
	}

	for (entity p = world; (p = next.Player(p));) {
		ents.ChangeToClass(p, "spectator");
	}
	Arena_SessionSendIntermission();
	Arena_SessionPrintAll(headline);
	bprint(PRINT_HIGH, strcat(headline, "^7. Restarting the match...\n"));
}

static void
Arena_SessionRestart(void)
{
	string map = game.GetMap();

	/* Lobby maps are loaded as maps/<name>.ftew; keep the same file. */
	if (strstrofs(map, ".") < 0) {
		float fh = fopen(strcat("maps/", map, ".ftew"), FILE_READ);
		if (fh >= 0) {
			fclose(fh);
			map = strcat(map, ".ftew");
		}
	}
	/* never fire twice while the changelevel is pending */
	g_arenaSessionEndAt = 999999999.0f;
	localcmd(sprintf("changelevel %s\n", map));
}

bool
Arena_SessionOver(void)
{
	float limit;
	float left;
	int minutesLeft;

	if (g_arenaSessionEndAt > 0.0f) {
		if (g_arenaSessionChecked != time) {
			g_arenaSessionChecked = time;
			if (time >= g_arenaSessionEndAt) {
				Arena_SessionRestart();
			}
		}
		return (true);
	}

	if (g_arenaSessionChecked == time) {
		return (false);
	}
	g_arenaSessionChecked = time;

	limit = cvar("timelimit");
	if (limit <= 0.0f) {
		g_arenaSessionWarned = 0i;
		return (false);
	}

	left = (limit * 60.0f) - time;
	if (left <= 0.0f) {
		Arena_SessionBegin("TIME LIMIT REACHED");
		return (true);
	}

	/* one-shot chat warnings as 5 and 1 minutes remain */
	minutesLeft = (int)ceil(left / 60.0f);
	if ((minutesLeft == 5i || minutesLeft == 1i) && g_arenaSessionWarned != minutesLeft
		&& left > (float)(minutesLeft * 60i) - 1.0f) {
		g_arenaSessionWarned = minutesLeft;
		bprint(PRINT_HIGH, sprintf("%i minute%s remaining.\n", minutesLeft, minutesLeft == 1i ? "" : "s"));
	}
	return (false);
}

void
Arena_FrameStart(int match)
{
	if (Arena_SessionOver()) {
		return;
	}

	switch (g_arena[match].State) {
	case ARENA_WARMUP:
		Arena_TickWarmup(match);
		break;
	case ARENA_COUNTDOWN:
		Arena_TickCountdown(match);
		break;
	case ARENA_LIVE:
		Arena_TickLive(match);
		break;
	case ARENA_SUDDEN_DEATH:
		Arena_TickSuddenDeath(match);
		break;
	case ARENA_ROUND_END:
		Arena_TickRoundEnd(match);
		break;
	case ARENA_MATCH_END:
		Arena_TickMatchEnd(match);
		break;
	case ARENA_SELECT:
		Arena_TickSelect(match);
		break;
	case ARENA_SET_END:
		Arena_TickSetEnd(match);
		break;
	}

	Arena_BroadcastThrottled(match);
}

/* =========================================================================
 * Queue UX wrappers
 * ========================================================================= */
void
Arena_SetReady(int match, entity pl)
{
	int previousMatch = match;
	if (g_parallelPlay) match = ArenaSession_Reserve(pl);
	Arena_ChangeParticipation(match, pl, ARENASTATE_READY, ARENAREASON_NORMAL);
	if (g_parallelPlay && previousMatch != match) {
		if (g_arena[match].State == ARENA_WARMUP)
			game.TeleportToSpawnClass(pl, "info_player_deathmatch");
		else
			Arena_SpawnWaitingView(match, pl);
	}
	if (Arena_PlayerState(match, pl) == ARENASTATE_READY) {
		if (g_parallelPlay && match == 0)
			centerprint(pl, "All arenas are occupied. You are queued for the next available arena.");
		else
			centerprint(pl, "You are READY");
	}
}

void
Arena_SetNotReady(int match, entity pl)
{
	Arena_ChangeParticipation(match, pl, ARENASTATE_NOTREADY, ARENAREASON_NOT_READY);
	if (Arena_PlayerState(match, pl) == ARENASTATE_NOTREADY) {
		centerprint(pl, "You are NOT READY");
	}
}

void
Arena_SetSpectator(int match, entity pl)
{
	Arena_ChangeParticipation(match, pl, ARENASTATE_SPECTATOR, ARENAREASON_SPECTATE);
}

/* =========================================================================
 * Mode -> director callback dispatchers
 * ========================================================================= */
void
Arena_OnPlayerConnect(int match, entity pl)
{
	userinfo.SetInteger(pl, "*arena_mwins", 0i);
	Arena_SetPlayerState(match, pl, ARENASTATE_NOTREADY);
}

void
Arena_OnPlayerSpawn(int match, entity pl)
{
	if (Arena_PlayerState(match, pl) == ARENASTATE_SPECTATOR) {
		Arena_MakePureSpectator(match, pl);
		return;
	}

	if (g_arena[match].State == ARENA_WARMUP) {
		if (Arena_PlayerState(match, pl) == ARENASTATE_READY) {
			if (STRING_SET(userinfo.GetString(pl, "*hero"))) {
				Arena_SpawnFreeplay(match, pl);
			} else {
				Arena_SpawnWaitingView(match, pl);
			}
		} else if (g_arena[match].AutoJoin && Arena_PlayerState(match, pl) == ARENASTATE_NOTREADY
			&& STRING_SET(userinfo.GetString(pl, "*arena_setdone")) == false) {
			Arena_SetReady(match, pl);
			if (STRING_SET(userinfo.GetString(pl, "*hero"))) {
				Arena_SpawnFreeplay(match, pl);
			} else {
				Arena_SpawnWaitingView(match, pl);
			}
		} else {
			Arena_SpawnWaitingView(match, pl);
		}
	} else {
		Arena_SpawnWaitingView(match, pl);
	}
}

bool
Arena_OnPlayerRequestRespawn(int match, entity pl)
{
	if (g_arenaSessionEndAt > 0.0f) {
		return (false);
	}
	if (g_arena[match].State == ARENA_WARMUP && Arena_PlayerState(match, pl) != ARENASTATE_SPECTATOR) {
		Arena_SpawnFreeplay(match, pl);
		return (true);
	}
	return (false);
}

void
Arena_OnPlayerKilled(int match, entity victim, entity attacker)
{
	if (g_arenaHook_PlayerDeath) {
		g_arenaHook_PlayerDeath(match, victim, attacker);
	}

	if (Arena_IsCompetitor(match, victim)) {
		if (g_arena[match].State == ARENA_LIVE || g_arena[match].State == ARENA_SUDDEN_DEATH) {
			Arena_DemoteToFakeSpec(match, victim);
		}
	}

	/* Push the zero-HP state immediately instead of waiting for the periodic
	 * arena refresh. */
	Arena_BroadcastState(match);
}

void
Arena_OnPlayerPain(int match, entity victim)
{
	if (g_arenaHook_PlayerPain) {
		g_arenaHook_PlayerPain(match, victim);
	}

	/* Damage has already been applied before this callback.  Publish the new
	 * slot health now so the WebCore scoreboard follows every hit. */
	Arena_BroadcastState(match);
}

void
Arena_OnPlayerDisconnect(int match, entity pl)
{
	Arena_ChangeParticipation(match, pl, ARENASTATE_NOTREADY, ARENAREASON_DISCONNECT);
}

bool
Arena_OnClientCommand(int match, entity pl, string command)
{
	if (g_arenaSessionEndAt > 0.0f && (argv(0) == "ready" || argv(0) == "notready")) {
		return (true);
	}
	switch (argv(0)) {
	case "ready":
		Arena_SetReady(match, pl);
		return (true);
	case "notready":
		Arena_SetNotReady(match, pl);
		return (true);
	case "lockhero":
		Arena_LockHero(match, pl);
		return (true);
	case "set_rematch":
		Arena_SetVote(match, pl, SETVOTE_REMATCH);
		return (true);
	case "set_rematch_hero":
		Arena_SetVote(match, pl, SETVOTE_REMATCH_HERO);
		return (true);
	case "set_leave":
		Arena_SetVote(match, pl, SETVOTE_LEAVE);
		return (true);
	case "set_lobby":
		Arena_SetVote(match, pl, SETVOTE_LOBBY);
		return (true);
	case "set_lobbycode":
		/* the lobby's leader says where it is, for the others to join */
		if (pl == g_arena[match].SetLobbyLeadEnt && pl && argv(1) != "" && strlen(argv(1)) <= 8) {
			g_arena[match].SetLobbyCode = strzone(argv(1));
			Arena_BroadcastState(match);
		}
		return (true);
	default:
		return (false);
	}
	return (false);
}

void Arena_PlaySound(int match, string sample)
{
    for (entity pl = world; (pl = nextent(pl));) {
        if (is.Client(pl) && Arena_PlayerMatch(pl) == match) ex_localsound(pl, sample);
    }
}
