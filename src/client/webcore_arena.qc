/*
 * Optional WebCore arena selector adapter.
 *
 * This is intentionally client-only: it mirrors the arena director's already
 * replicated serverinfo/userinfo into cvars consumed by the WebCore plugin.
 * Game actions remain normal server commands and are still validated by the
 * Duel/Arena rules code.
 */

var bool autocvar_cl_webcore_arena_ui = false;
var string g_webcoreArenaSnapshot;
var bool g_webcoreArenaSelectorOpen;
var bool g_webcoreArenaChoosingHero;
var int g_webcoreArenaLastLocalState;

static string
WebCoreArena_JSONString(string raw)
{
	/* Values from server/user info are untrusted JSON text. */
	raw = strreplace("\\", "\\\\", raw);
	raw = strreplace("\"", "\\\"", raw);
	raw = strreplace("\n", "", raw);
	raw = strreplace("\r", "", raw);
	return (strcat("\"", raw, "\""));
}

bool
WebCoreArenaUI_IsAvailable(void)
{
	/* A fullscreen menu cannot represent more than one local player. */
	return (!isdemo() && autocvar_cl_webcore_arena_ui && numclientseats == 1.0f
		&& STRING_SET(ArenaInfo_String("arena_state")));
}

static string
WebCoreArena_HeroesJSON(string heroIDs)
{
	string result = "[";
	int total = tokenizebyseparator(heroIDs, " ");
	int visibleCount = 0;

	for (int i = 0i; i < total; i++) {
		/* EntityDef_GetKeyValue uses the global tokenizer. Restore the roster
		 * before each iteration so metadata lookup cannot corrupt later IDs. */
		tokenizebyseparator(heroIDs, " ");
		string heroID = argv(i);
		if (Hero_IsVisibleInSelection(heroID) == false) {
			continue;
		}

		if (visibleCount > 0i) {
			result = strcat(result, ",");
		}
		string previewModel = EntityDef_GetKeyValue(heroID, "model");
		string previewIdle = EntityDef_GetKeyValue(heroID, "act_idle");
		result = strcat(result, "{\"id\":", WebCoreArena_JSONString(heroID),
			",\"name\":", WebCoreArena_JSONString(heroID));
		result = strcat(result, ",\"model\":", WebCoreArena_JSONString(previewModel),
			",\"idle\":", WebCoreArena_JSONString(previewIdle), "}");
		visibleCount++;
	}

	return (strcat(result, "]"));
}

void
WebCoreArenaUI_Close(void)
{
	g_webcoreArenaChoosingHero = false;
	if (g_webcoreArenaSelectorOpen) {
		localcmd("webcore_closemenu\n");
		g_webcoreArenaSelectorOpen = false;
	}
}

/* Mark snapshot inactive without closing an already-open menu.
 * Transient seat/player gaps must not wipe the page mid-load. */
static void
WebCoreArenaUI_SetInactive(void)
{
	if (g_webcoreArenaSnapshot != "{\"active\":false}") {
		g_webcoreArenaSnapshot = "{\"active\":false}";
		cvar_set("webcore_arena_snapshot", g_webcoreArenaSnapshot);
		cvar_set("webcore_arena_hero_ids", "");
	}
}

void
WebCoreArenaUI_Clear(void)
{
	WebCoreArenaUI_Close();
	WebCoreArenaUI_SetInactive();
}

string ArenaInfo_String(string key)
{
    if (serverinfo.GetInteger("parallel_play") != 0) {
        return getplayerkeyvalue(player_localnum, strcat("*pp_", key));
    }
    return serverinfo.GetString(key);
}
int ArenaInfo_Integer(string key) { return (int)stof(ArenaInfo_String(key)); }

/* HUD/music follow the observed match. Menu actions still use ArenaInfo and
 * the local seat's participation, including while a remote entity is hidden. */
string ArenaViewInfo_String(string key)
{
    if (serverinfo.GetInteger("parallel_play")) {
        ncSpectator spec = (ncSpectator)findfloat(world, ::entnum, player_localnum + 1);
        if (spec && (spec.classname == "spectator" || spec._isPlayer)
            && (spec.IsRealSpectator() || spec.IsFakeSpectator())
            && spec.m_spectatingEntity > 0) {
            return getplayerkeyvalue(spec.m_spectatingEntity - 1, strcat("*pp_", key));
        }
    }
    return ArenaInfo_String(key);
}
int ArenaViewInfo_Integer(string key) { return (int)stof(ArenaViewInfo_String(key)); }

/* Resolve a scoreboard name back to its replicated CSQC player entity so the
 * WebCore HUD can show the same live EX and HP state as the game. */
static ncPlayer
WebCoreArena_FindPlayer(string playerName)
{
	if (STRING_SET(playerName) == false) {
		return (__NULL__);
	}

	for (int i = 0i; i < 32i; i++) {
		if (getplayerkeyvalue(i, "name") != playerName) {
			continue;
		}
		/* findfloat's match is a __variant: an int argument is compared
		 * bit for bit against the float entnum and never matches. */
		entity candidate = findfloat(world, ::entnum, (float)(i + 1i));
		if (candidate && candidate._isPlayer) {
			return ((ncPlayer)candidate);
		}
	}

	return (__NULL__);
}

static string
WebCoreArena_HudPlayerJSON(int side, string playerName)
{
	ncPlayer pl = WebCoreArena_FindPlayer(playerName);
	/* The scoreboard mini gauge is specifically the EX groove, independent of
	 * whatever resource the hero's main HUD is currently presenting. */
	float gaugeValue = 0;
	float gaugeMax = 100;
	/* HP is published by the server from the arena competitor slot.  Do not
	 * derive it from a CSQC player entity: remote entities can be hidden or
	 * stale even while their scoreboard slot remains valid. */
	float hp = max(0, ArenaViewInfo_Integer(sprintf("arena_health%i", side)));
	float hpMax = max(1, ArenaViewInfo_Integer(sprintf("arena_healthmax%i", side)));

	if (pl) {
		gaugeValue = pl.m_ex;
		gaugeMax = max(1, pl.m_exMax);
	}
	hpMax = max(hpMax, hp);

	string result = strcat("{\"name\":", WebCoreArena_JSONString(playerName),
		",\"gaugeType\":", itos(HERO_GROOVE_EX), ",\"gaugeValue\":", ftos(gaugeValue));
	result = strcat(result, ",\"gaugeMax\":", ftos(gaugeMax),
		",\"health\":", ftos(hp), ",\"healthMax\":", ftos(hpMax), "}");
	return (result);
}

static string
WebCoreArena_AppendHud(string snapshot)
{
	/* The menu hero is a queued choice. HUD layout must follow the replicated
	 * spawned class, including the forced Archstiletto boss class. Omit this
	 * field during entity gaps so partial snapshots preserve the current HUD. */
	ncPlayer hudPlayer = (ncPlayer)findfloat(world, ::entnum, player_localnum + 1);
	if (hudPlayer && hudPlayer._isPlayer && STRING_SET(hudPlayer.declclass)) {
		snapshot = strcat(snapshot, ",\"spawnedHero\":", WebCoreArena_JSONString(hudPlayer.declclass));
		snapshot = strcat(snapshot, ",\"abilityCooldown\":", ftos(max(0, getstatf(STAT_USER + 4))));
		/* Native pushes can arrive outside the gethud query window. */
		if (hudPlayer.declclass == "hero_juliet") {
			snapshot = strcat(snapshot, ",\"shotPercent\":", itos(Juliet_ChargePercent(hudPlayer.m_julietChargeLevel)),
				",\"abilityStored\":", ftos(hudPlayer.m_julietStoredCharge));
		}
	}
	return snapshot;
}

static void
WebCoreArenaUI_PublishNow(void)
{
	string arenaState;
	string localHero;
	string localPhase;
	string snapshot;
	string heroIDs;
	string modeID;
	string modeName;
	int localArenaState;
	bool joining;
	bool needsHero;

	if (numclientseats != 1.0f) {
		/* Don't close a menu that is mid-open on a one-frame availability blip. */
		WebCoreArenaUI_SetInactive();
		return;
	}

	arenaState = ArenaInfo_String("arena_state");
	if (!STRING_SET(arenaState)) {
		/* The personal HUD also runs in practice and Hub sparring. */
		if (g_webcoreArenaSelectorOpen)
			return;
		g_webcoreArenaChoosingHero = false;
		snapshot = strcat(WebCoreArena_AppendHud("{\"active\":false,\"local\":{\"state\":0"), "}}");
		if (snapshot != g_webcoreArenaSnapshot) {
			g_webcoreArenaSnapshot = snapshot;
			cvar_set("webcore_arena_snapshot", snapshot);
			cvar_set("webcore_arena_hero_ids", "");
		}
		return;
	}
	/* Userinfo survives visibility gaps while moving between arenas. The viewed
	 * entity may be a chase target; menu actions always belong to our own seat. */
	localHero = getplayerkeyvalue(player_localnum, "*hero");
	localArenaState = (int)getplayerkeyfloat(player_localnum, "*arena_state");
	joining = STRING_SET(getplayerkeyvalue(player_localnum, "*duel_joining"));
	needsHero = g_webcoreArenaChoosingHero || (joining && STRING_SET(localHero) == false);

	/* Only competitors surrender menu input to the countdown/live match.
	 * Spectators and waiting players can join while another pair is fighting. */
	if (arenaState != "WARMUP" && localArenaState == 3) {
		WebCoreArenaUI_Close();
		needsHero = false;
	}

	/* Spectate / leave-queue: drop the selector once so the player gets
	 * gameplay input back. Re-opening as a spectator (JOIN QUEUE) is fine —
	 * we only close on the transition into SPECTATOR (ARENASTATE_SPECTATOR=2). */
	if (g_webcoreArenaSelectorOpen
		&& localArenaState == 2
		&& g_webcoreArenaLastLocalState != 2) {
		WebCoreArenaUI_Close();
	}
	g_webcoreArenaLastLocalState = localArenaState;

	localPhase = ArenaInfo_String("arena_round");
	heroIDs = serverinfo.GetList("arena_heroes_");

	if (!STRING_SET(heroIDs)) {
		/* Parallel Play or a server still running older progs */
		heroIDs = ArenaInfo_String("arena_heroes");
	}

	/* which arena mode this is: the rules id (duel, freezetag,
	 * archstiletto) and the name the server gives it (arena_mode, from
	 * rules), falling back to the id in capitals */
	modeID = serverinfo.GetString("g_gametype");
	if (STRING_SET(modeID) == false) {
		modeID = serverinfo.GetString("mode");
	}
	modeName = serverinfo.GetString("arena_mode");
	if (STRING_SET(modeName) == false) {
		modeName = strtoupper(modeID);
	}

	snapshot = "{\"active\":true";
	snapshot = strcat(snapshot, ",\"mode\":", WebCoreArena_JSONString(modeID));
	snapshot = strcat(snapshot, ",\"modeName\":", WebCoreArena_JSONString(modeName));
	snapshot = strcat(snapshot, ",\"phase\":", WebCoreArena_JSONString(arenaState));
	/* Like the scoreboard, the countdown follows a spectator's observed arena. */
	snapshot = strcat(snapshot, ",\"countdown\":", itos(ArenaViewInfo_String("arena_state") == "COUNTDOWN"
		? max(0i, ArenaViewInfo_Integer("arena_countdown")) : 0i));
	float countdownStep = stof(ArenaViewInfo_String("arena_countdown_step"));
	if (countdownStep <= 0) countdownStep = 1.0f;
	snapshot = strcat(snapshot, ",\"countdownStep\":", ftos(max(0.05f, countdownStep)));
	snapshot = strcat(snapshot, ",\"round\":", WebCoreArena_JSONString(localPhase));
	/* getarena is the installed plugin's supported JSON bridge. Arbitrary
	 * cvar queries are not exposed to the WebCore page. */
	if (serverinfo.GetString("mode") == "archstiletto") {
		snapshot = strcat(snapshot, ",\"boss\":{\"health\":", ftos(ArenaInfo_Integer("arch_health")),
			",\"maxHealth\":", ftos(max(1, ArenaInfo_Integer("arch_health_max"))),
			",\"challengersAlive\":", ftos(ArenaInfo_Integer("arch_alive")));
		/* strcat accepts at most eight arguments; keep the JSON complete. */
		snapshot = strcat(snapshot, ",\"timeRemaining\":", ftos(ArenaInfo_Integer("arch_remaining")));
        snapshot = strcat(snapshot, ",\"captureOpen\":", ftos(ArenaInfo_Integer("arch_capture_open")),
            ",\"captureProgress\":", ftos(ArenaInfo_Integer("arch_capture_progress")),
            ",\"captureSide\":", ftos(ArenaInfo_Integer("arch_capture_side")));
        snapshot = strcat(snapshot, ",\"captureContested\":", ftos(ArenaInfo_Integer("arch_capture_contested")));
		/* Boss Installs (arch_install.qc): active kind (0 none, 1 Rage, 2 Vanish),
		 * the countdown pick (0 Rage, 1 Vanish), seconds left and the Rage meter. */
		snapshot = strcat(snapshot, ",\"install\":", ftos(ArenaInfo_Integer("arch_install")),
			",\"installMode\":", ftos(ArenaInfo_Integer("arch_install_mode")),
			",\"installTime\":", ftos(ArenaInfo_Integer("arch_install_time")));
		snapshot = strcat(snapshot, ",\"rage\":", ftos(ArenaInfo_Integer("arch_rage")),
			",\"rageMax\":", ftos(max(1, ArenaInfo_Integer("arch_rage_max"))), "}");
	}
	/* FTE initializes the CSQC mapname from serverinfo "map" or the world
	 * model. The "mapname" serverinfo key can be empty on remote clients. */
	snapshot = strcat(snapshot, ",\"map\":", WebCoreArena_JSONString(mapname));
	snapshot = strcat(snapshot, ",\"readyCount\":", ftos(ArenaInfo_Integer("arena_ready")));
	snapshot = strcat(snapshot, ",\"players\":[", WebCoreArena_JSONString(ArenaInfo_String("arena_p1")), ",",
		WebCoreArena_JSONString(ArenaInfo_String("arena_p2")), "]");
	/* Keep the menu's legacy string list above, and add live HUD-only status for
	 * the two visible duel slots. */
	snapshot = strcat(snapshot, ",\"hudPlayers\":[",
		WebCoreArena_HudPlayerJSON(1i, ArenaViewInfo_String("arena_name1")), ",",
		WebCoreArena_HudPlayerJSON(2i, ArenaViewInfo_String("arena_name2")), "]");
	snapshot = strcat(snapshot, ",\"local\":{\"state\":", ftos(localArenaState),
		",\"hero\":", WebCoreArena_JSONString(localHero));
	snapshot = WebCoreArena_AppendHud(snapshot);
	snapshot = strcat(snapshot, ",\"frozen\":", getplayerkeyfloat(player_localnum, "*ft_frozen") ? "true" : "false");
	snapshot = strcat(snapshot, ",\"thawPercent\":", ftos(getplayerkeyfloat(player_localnum, "*ft_thaw")));
	snapshot = strcat(snapshot, ",\"needsHero\":", needsHero ? "true" : "false",
		",\"joining\":", joining ? "true" : "false", "}");
	snapshot = strcat(snapshot, ",\"heroes\":", WebCoreArena_HeroesJSON(heroIDs), "}");

	if (snapshot != g_webcoreArenaSnapshot) {
		g_webcoreArenaSnapshot = snapshot;
		cvar_set("webcore_arena_snapshot", snapshot);
		cvar_set("webcore_arena_hero_ids", heroIDs);
	}
}

/* Rebuilding the snapshot JSON (plus the hero metadata lookups) on every
 * rendered frame allocated thousands of QC temp strings per second, which
 * drove the engine's temp-string garbage collector into main-thread stalls.
 * Menu state only changes at server-frame pace, so 20 Hz is plenty. */
var float g_webcoreArenaNextPublish;

void
WebCoreArenaUI_Publish(void)
{
	if (time < g_webcoreArenaNextPublish && time > g_webcoreArenaNextPublish - 1.0f) {
		return;
	}
	g_webcoreArenaNextPublish = time + 0.05f;
	WebCoreArenaUI_PublishNow();
}

bool
WebCoreArenaUI_OpenSelector(string selector)
{
	if (WebCoreArenaUI_IsAvailable() == false) {
		return (false);
	}

	/* Mark open before Publish so a transient SetInactive cannot race Close. */
	g_webcoreArenaSelectorOpen = true;
	g_webcoreArenaChoosingHero = (selector == "hero" || selector == "class");
	WebCoreArenaUI_PublishNow();
	/* The engine replays the original selector with "vgui" if media open fails. */
	localcmd(sprintf("menu_webcore arena %s\n", selector));
	return (true);
}
