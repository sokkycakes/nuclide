/* Shared arena entry, hero selection and queue commands. */
void
CodeCallback_PlayerConnect(entity playerEntity)
{
	int match = Arena_PlayerMatch(playerEntity);
	userinfo.SetString(playerEntity, "*duel_joining", "");
	userinfo.SetInteger(playerEntity, "*arena_id", 0);
	if (g_parallelPlay) parallel.Assign(playerEntity, 0);
	userinfo.SetString(playerEntity, "*hero", "");
	userinfo.SetInteger(playerEntity, "*arena_turn", 0);
	Arena_OnPlayerConnect(match, playerEntity);
}

void
CodeCallback_PlayerDisconnect(entity playerEntity)
{
	int match = Arena_PlayerMatch(playerEntity);
	Arena_OnPlayerDisconnect(match, playerEntity);
}

void
CodeCallback_PlayerSpawn(entity playerEntity)
{
	int match = Arena_PlayerMatch(playerEntity);
	Arena_OnPlayerSpawn(match, playerEntity);

	/* bots have no class selector; the director picks for them */
	if (is.Bot(playerEntity)) {
		ArenaBots_OnPlayerSpawn(playerEntity);
		return;
	}

	if (STRING_SET(userinfo.GetString(playerEntity, "*duel_joining"))
		&& STRING_SET(userinfo.GetString(playerEntity, "*hero")) == false) {
		stuffcmd(playerEntity, "showClassSelectionMenu\n");
	}
}

bool
CodeCallback_PlayerRequestRespawn(entity playerEntity)
{
	int match = Arena_PlayerMatch(playerEntity);
	if (STRING_SET(userinfo.GetString(playerEntity, "*hero")) == false) {
		return (false);
	}
	return (Arena_OnPlayerRequestRespawn(match, playerEntity));
}

bool
CodeCallback_CallRequestTeam(entity playerEntity, int teamNum)
{
	int match = Arena_PlayerMatch(playerEntity);
	if (Arena_SessionOver()) {
		return (true);
	}
	if (teamNum == TEAM_SPECTATOR) {
		Arena_SetSpectator(match, playerEntity);
		return (true);
	}

	if (teams.Valid(teamNum) == false) {
		return (false);
	}

	if (Arena_IsCompetitor(match, playerEntity)) {
		return (true);
	}

	if (g_arena[match].Shape == ARENASHAPE_BOSS) teamNum = Arena_WaitingTeam(match);
	ents.Input(playerEntity, "SetTeam", itos(teamNum), playerEntity);

	userinfo.SetString(playerEntity, "*duel_joining", "1");
	userinfo.SetString(playerEntity, "*hero", "");
	Arena_SetNotReady(match, playerEntity);
	match = ArenaSession_EnterFreeplay(playerEntity);

	Arena_SpawnWaitingView(match, playerEntity);

	if (STRING_SET(userinfo.GetString(playerEntity, "*hero")) == false) {
		stuffcmd(playerEntity, "showClassSelectionMenu\n");
	}

	return (true);
}

bool
CodeCallback_ClientCommand(entity playerEntity, string command)
{
	int match = Arena_PlayerMatch(playerEntity);
	/* Selecting a hero may record a future pick during a match, but only
	 * warmup entry can spawn outside the director's round setup. */
	bool canSpawnHero = Arena_GetState(match) == ARENA_WARMUP && !Arena_SessionOver();
	tokenize(command);

	/* botlib's "join <class>": ArenaBots already handles hero selection */
	if (is.Bot(playerEntity) && argv(0) == "join") {
		return (true);
	}

	switch (argv(0)) {
	case "changehero": {
		/* set play: heroes are picked in SELECT and stay locked after */
		if (Arena_HeroLocked(match, playerEntity)) {
			return (true);
		}
		if (teams.Valid((int)playerEntity.team) == false) {
			ents.Input(playerEntity, "SetTeam", itos(Arena_WaitingTeam(match)), playerEntity);
		}
		Hero_TrySelectEx(playerEntity, Hero_NormalizeID(argv(1)),
			canSpawnHero && (g_heroSwapPolicy == HEROSWAP_ATSPAWN || !Arena_IsCompetitor(match, playerEntity)));
		return (true);
	}
	case "selecthero": {
			int arenaState = Arena_GetPlayerState(match, playerEntity);
			bool joining = STRING_SET(userinfo.GetString(playerEntity, "*duel_joining"));

			if (joining == false && arenaState < ARENASTATE_READY) {
				return (true);
			}

			/* set play: heroes are picked in SELECT and stay locked after */
			if (Arena_HeroLocked(match, playerEntity)) {
				return (true);
			}

			string heroID = Hero_NormalizeID(argv(1));

			if (teams.Valid((int)playerEntity.team) == false) {
				ents.Input(playerEntity, "SetTeam", itos(Arena_WaitingTeam(match)), playerEntity);
			}

			/* Joining picks spawn through the arena exactly once; queued and
			 * competing players keep the normal hero-swap path and their slot.
			 * Close only after the server accepts the selected hero. */
			if (Hero_TrySelectEx(playerEntity, heroID, canSpawnHero && joining == false
				&& (g_heroSwapPolicy == HEROSWAP_ATSPAWN || !Arena_IsCompetitor(match, playerEntity)))) {
				userinfo.SetString(playerEntity, "*duel_joining", "");
				if (joining) {
					Arena_EnsureFreeplay(match, playerEntity);
				}
				stuffcmd(playerEntity, "hideArenaSelectionMenu\n");
			}
			return (true);
		}
	case "groove_type":
		/* set play: the Groove Type is picked with the hero and locks with
		 * it; otherwise the game progs take it (cmd_cl.qc) */
		if (Arena_HeroLocked(match, playerEntity)) {
			return (true);
		}
		return (false);
	case "arena_enter":
		if (Arena_GetPlayerState(match, playerEntity) == ARENASTATE_NOTREADY) {
			Arena_EnsureFreeplay(match, playerEntity);
		}
		return (true);
	case "spectate":
		if (is.Player(playerEntity)) {
			userinfo.SetString(playerEntity, "*duel_joining", "");
			Arena_SetSpectator(match, playerEntity);
			return (true);
		}
		return (false);
	case "play":
		userinfo.SetString(playerEntity, "*duel_joining", "1");
		userinfo.SetString(playerEntity, "*hero", "");
		Arena_SetNotReady(match, playerEntity);
		match = ArenaSession_EnterFreeplay(playerEntity);
		Arena_SpawnWaitingView(match, playerEntity);
		stuffcmd(playerEntity, "showClassSelectionMenu\n");
		return (true);
	case "choosehero":
		if (Arena_GetPlayerState(match, playerEntity) == ARENASTATE_SPECTATOR
			|| playerEntity.team == TEAM_SPECTATOR) {
			return (true);
		}
		if (Arena_IsCompetitor(match, playerEntity)
			|| Arena_GetPlayerState(match, playerEntity) == ARENASTATE_READY) {
			stuffcmd(playerEntity, "showClassSelectionMenu\n");
			return (true);
		}
		userinfo.SetString(playerEntity, "*duel_joining", "1");
		stuffcmd(playerEntity, "showClassSelectionMenu\n");
		return (true);
	default:
		break;
	}

	return (Arena_OnClientCommand(match, playerEntity, command));
}
