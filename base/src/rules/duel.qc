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

/* Duel: the v1 arena proving mode.
   1v1, winner-stays, best-of-N single-elimination rounds with sudden death
   and an anti-stall reaper. Queue / state-machine / promotion live in the
   shared arena director (arena.qc). This module configures the director and
   implements Duel-only sudden-death policy through Arena hooks. */

var int autocvar_duel_roundLimit = 3;
var float autocvar_duel_setFirstTo = 2;	/* every duel is a first-to-N set (arena_setFirstTo > 0 wins); 0 = winner stays */
var float autocvar_duel_roundTime = 0.0f;	/* seconds per round before sudden death; 0 = arena_roundTime */
var bool autocvar_g_parallelPlay = false;
var float autocvar_duel_reaperSpeed = 100.0f;	/* below this speed = "stalled" */
var float autocvar_duel_reaperTime = 3.0f;		/* stalled grace before elimination */
var float autocvar_duel_roundCountdown = 3.0f;		/* inter-round start number (3, 2, 1) */
var float autocvar_duel_roundCountdownStep = 0.5f;	/* seconds per number */
/* What happens when the round timer runs out:
   0 = sudden death (default)
   1 = whoever dealt more damage this round wins it (healed damage counts)
   2 = whoever landed more hits this round wins it
   Blocked and parried hits count for neither. A tie goes to sudden death. */
var int autocvar_duel_timeUpRule = 0;

var string g_duelTimeUpNote[ARENA_MAXMATCHES];
var float g_duelReaperSince[ARENA_MAXMATCHES][ARENA_MAXSLOTS];
var int g_duelSuddenHit[ARENA_MAXMATCHES][ARENA_MAXSLOTS];

/* --- mode round hooks (see arena.h for the contract) --- */

int
Duel_TimeUp(int match)
{
	string key;
	string what;
	int score[ARENA_MAXSLOTS];
	entity c;

	switch (autocvar_duel_timeUpRule) {
	case 1i:
		key = "*rdmg";
		what = "damage";
		break;
	case 2i:
		key = "*rhits";
		what = "hits";
		break;
	default:
		return (0i);
	}

	/* ncPlayer::Damage keeps the tallies; Arena_SetupRound clears them */
	for (int i = 0i; i < 2i; i++) {
		c = Arena_CompetitorAt(match, i);
		score[i] = c ? userinfo.GetInteger(c, key) : 0i;
	}

	if (score[0] == score[1]) {
		Arena_CenterprintAll(match, sprintf("TIME UP\n%s tied at %i", what, score[0]));
		return (0i);
	}

	int winner = (score[0] > score[1]) ? 0i : 1i;
	int loser = 1i - winner;
	c = Arena_CompetitorAt(match, winner);
	g_duelTimeUpNote[match] = sprintf("%s ^7wins the round\nTIME UP: %s %i to %i",
		c ? c.netname : "?", what, score[winner], score[loser]);
	print(sprintf("Duel: time up, %s wins on %s %i to %i\n",
		c ? c.netname : "?", what, score[winner], score[loser]));
	return (winner + 1i);
}

/* runs right after the director's "wins the round" centerprint */
void
Duel_RoundEnd(int match)
{
	if (STRING_SET(g_duelTimeUpNote[match])) {
		Arena_CenterprintAll(match, g_duelTimeUpNote[match]);
		g_duelTimeUpNote[match] = "";
	}
}

void
Duel_SuddenDeath(int match)
{
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		g_duelReaperSince[match][i] = 0.0f;
		g_duelSuddenHit[match][i] = 0i;
	}
}

void
Duel_SuddenDeathTick(int match)
{
	/* one-hit kills: a competitor flagged by the pain path this round dies
	   on the next safe tick — avoids re-entrancy inside the damage call */
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		entity c = Arena_CompetitorAt(match, i);
		if (!c || !is.Alive(c)) {
			continue;
		}
		if (g_duelSuddenHit[match][i]) {
			ents.Input(c, "Damage", "1000", world);
		}
	}

	/* reaper: force-kill a competitor whose speed stays below the threshold
	   for reaperTime; the timer resets the moment they move */
	for (int i = 0i; i < ARENA_MAXSLOTS; i++) {
		entity c = Arena_CompetitorAt(match, i);
		if (!c || !is.Alive(c)) {
			g_duelReaperSince[match][i] = 0.0f;
			continue;
		}

		/* held in ArchStiletto's grab: neither player can move */
		if (userinfo.GetString(c, "*archhold") == "1") {
			g_duelReaperSince[match][i] = 0.0f;
			continue;
		}

		if (vlen(c.velocity) < autocvar_duel_reaperSpeed) {
			if (g_duelReaperSince[match][i] == 0.0f) {
				g_duelReaperSince[match][i] = time;
			} else if ((time - g_duelReaperSince[match][i]) >= autocvar_duel_reaperTime) {
				centerprint(c, "REAPED");
				ents.Input(c, "Damage", "1000", world);
				g_duelReaperSince[match][i] = 0.0f;
			}
		} else {
			g_duelReaperSince[match][i] = 0.0f;
		}
	}
}

void
Duel_PlayerPain(int match, entity victim)
{
	int slot;

	if (Arena_GetState(match) != ARENA_SUDDEN_DEATH) {
		return;
	}
	if (!Arena_IsCompetitor(match, victim) || !is.Alive(victim)) {
		return;
	}

	slot = Arena_SlotForPlayer(match, victim);
	if (slot != -1i) {
		g_duelSuddenHit[match][slot] = 1i;
	}
}

void
CodeCallback_Precaches(void)
{
	int match = 0;
	Util_SharedPrecaches();
	precache_sound("common/countdown.ogg");
	precache_sound("common/countdown-end.ogg");
	precache_sound("common/countdown-mini.ogg");
	precache_sound("common/countdown-end-mini.ogg");
}

void
CodeCallback_StartGameType(void)
{
	int match = 0;
	game.SetSpawnPoint("info_intermission");

	/* both duelist slots are marked closed so the client team picker hides
	   them; players enter the queue via auto-join, not a manual team pick.
	   TEAM_1/TEAM_2 are still used internally for spawnpoints + colors. */
	teams.SetUp(1, "Duelist 1", [155, 205, 255], false);
	teams.SetUp(2, "Duelist 2", [255, 64, 64], false);
	teams.SetSpawnPoint(1, "info_player_deathmatch");
	teams.SetSpawnPoint(2, "info_player_deathmatch");

	/* shared hero roster for both duel slots (team pick is suppressed) */
	Hero_RegisterRoster(1);
	Hero_RegisterRoster(2);
	Hero_SetPolicy(HEROSWAP_ATSPAWN, HEROCOMP_DUPLICATES);

	Util_RemoveAllMonsters();
	Util_SetItemRespawnTimers();

    g_parallelPlay = autocvar_g_parallelPlay && parallel.Init();
    if (autocvar_g_parallelPlay && !g_parallelPlay) cvars.SetString("g_parallelPlay", "0");
    g_arenaMatchCount = g_parallelPlay ? ARENA_MAXMATCHES : 1;
    serverinfo.SetString("arena_mode", "DUEL");
    serverinfo.SetInteger("parallel_play", g_parallelPlay ? 1 : 0);
    for (match = 0; match < g_arenaMatchCount; match++) {
        Arena_Configure(match, ARENASHAPE_1V1, ARENAPROMO_WINNERSTAYS, autocvar_duel_roundLimit);
        /* sets need Bulwark's set view, which reads serverinfo: not under Parallel Play */
        if (!g_parallelPlay && Arena_SetPlay(match) == false)
            Arena_SetSets(match, (int)autocvar_duel_setFirstTo);
        Arena_SetRoundCountdown(match, autocvar_duel_roundCountdown, autocvar_duel_roundCountdownStep);
        Arena_SetAutoJoin(match, false);
        Arena_SetRoundTimeCvar(match, "duel_roundTime");
    }
    match = 0;
	/* no message box over a set (or a training map, g_nomotd): the
	   match flow's own screens are up */
	if (Arena_SetPlay(match) == false && cvar("g_nomotd") == 0) {
		motd.LoadDefault();
	}
	Arena_SetHooks(match, __NULL__, __NULL__, __NULL__, Duel_RoundEnd,
		Duel_SuddenDeath, Duel_SuddenDeathTick, Duel_PlayerPain);
	Arena_SetTimeUpHook(Duel_TimeUp);
}

void
CodeCallback_PlayerKilled(entity playerTarget, entity inflictor, entity attacker, string weapon)
{
	int match = Arena_PlayerMatch(playerTarget);
	combat.Obituary(playerTarget.netname, attacker.netname, weapon, "");
	playerTarget.deaths++;
	Arena_OnPlayerKilled(match, playerTarget, attacker);
}

void
CodeCallback_PlayerDamage(entity playerTarget, entity attacker, entity damageDecl)
{
	int match = Arena_PlayerMatch(playerTarget);
	Arena_OnPlayerPain(match, playerTarget);
}

void
CodeCallback_FrameStart(void)
{
	int match = 0;
	ArenaSession_Frame();
	ArenaBots_Frame();
}


#include "arena_heroes.qc"
