/* Arena bot glue.
 *
 * Bots never see the WebCore class selector, so the arena director has to
 * walk them through the join flow itself: team, hero pick, ready-up and the
 * warmup freeplay spawn. The fighting brain lives in the framework
 * (src/botlib/StilettoBot.qc); this file only handles participation.
 *
 * Cvars:
 *   bot_hero      hero id the bots play ("vagrant", "hero_collier", "random")
 *   bot_heroPool  space separated pool used when bot_hero is "random"
 *   bot_autoReady 1 = bots ready up on their own during warmup (default)
 */

var string autocvar_bot_hero = "vagrant";
var string autocvar_bot_heroPool = "collier vagrant archstiletto juliet";
var bool autocvar_bot_autoReady = true;

var float g_arenaBotsNextTick;
var float g_arenaBotsNextReport;

string
ArenaBots_PickHero(void)
{
	string pick = autocvar_bot_hero;

	if (pick == "random" || !STRING_SET(pick)) {
		int count = tokenize(autocvar_bot_heroPool);
		int shown = 0i;

		/* pick among the pool's heroes that are not hidden (g_heroHidden) */
		for (int i = 0i; i < count; i++) {
			if (Hero_IsHidden(argv(i)) == false) {
				shown++;
			}
		}

		pick = "";
		if (shown > 0i) {
			int want = (int)floor(random(0, shown));
			for (int j = 0i; j < count; j++) {
				if (Hero_IsHidden(argv(j))) {
					continue;
				}
				if (want == 0i) {
					pick = argv(j);
					break;
				}
				want--;
			}
		}
	}

	/* a hidden (or empty) pick falls back to a shown hero */
	if (!STRING_SET(pick) || Hero_IsHidden(pick)) {
		pick = Hero_IsHidden("vagrant") ? "collier" : "vagrant";
	}

	return (Hero_NormalizeID(pick));
}

/* Make sure a bot has a team and a hero pick recorded. Returns true when it
   is ready to be spawned as a hero. */
bool
ArenaBots_EnsureHero(int match, entity pl)
{
	if (teams.Valid((int)pl.team) == false || pl.team == TEAM_SPECTATOR) {
		ents.Input(pl, "SetTeam", itos(Arena_WaitingTeam(match)), pl);
	}

	if (STRING_SET(userinfo.GetString(pl, "*hero"))) {
		return (true);
	}

	userinfo.SetString(pl, "*duel_joining", "");

	/* record the pick only; the director decides when it spawns */
	return (Hero_TrySelectEx(pl, ArenaBots_PickHero(), false));
}

void
ArenaBots_Tick(entity pl)
{
	int match = Arena_PlayerMatch(pl);
	int state = Arena_GetPlayerState(match, pl);

	if (state == ARENASTATE_SPECTATOR || state == ARENASTATE_COMPETITOR) {
		return;
	}

	if (ArenaBots_EnsureHero(match, pl) == false) {
		return;
	}

	/* queue up in any state: mid-match readies wait for the next matchup,
	   exactly like a human pressing READY from the waiting view */
	if (state == ARENASTATE_NOTREADY && autocvar_bot_autoReady) {
		Arena_SetReady(match, pl);
		if (cvar("bot_stiletto_debug")) {
			print(sprintf("arena-bots: %s readied as %s (queue state %i)\n", pl.netname,
				userinfo.GetString(pl, "*hero"), Arena_GetPlayerState(match, pl)));
		}
	}

	/* warmup freeplay body so the bot fights during warmup as well
	   (Arena_EnsureFreeplay is a no-op outside WARMUP) */
	Arena_EnsureFreeplay(match, pl);
}

/* Call from the mode's CodeCallback_FrameStart. */
void
ArenaBots_Frame(void)
{
	if (time < g_arenaBotsNextTick) {
		return;
	}
	g_arenaBotsNextTick = time + 0.5f;

	if (Arena_SessionOver()) {
		return;
	}

	if (cvar("bot_stiletto_debug") && time >= g_arenaBotsNextReport) {
		g_arenaBotsNextReport = time + 5.0f;
		print(sprintf("arena-bots: match 0 state %i, %i ready, %i competitors\n",
			Arena_GetState(0), Arena_ReadyCount(0), Arena_CompetitorCount(0)));
	}

	for (entity pl = world; (pl = next.Player(pl));) {
		if (is.Bot(pl) == false) {
			continue;
		}
		ArenaBots_Tick(pl);
	}
}

/* Call from CodeCallback_PlayerSpawn for bots; fast-tracks the first join. */
void
ArenaBots_OnPlayerSpawn(entity pl)
{
	int match = Arena_PlayerMatch(pl);
	ArenaBots_EnsureHero(match, pl);
	/* the periodic tick handles ready + freeplay once the shell settled */
	g_arenaBotsNextTick = 0.0f;
}
