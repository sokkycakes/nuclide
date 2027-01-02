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

/* The replicated CSQC player entity with entity number num, or
 * __NULL__ while it is not networked to us. findfloat's match is a
 * __variant: an int argument is compared bit for bit against the float
 * entnum and never matches, so pass a float. */
static ncPlayer
WebCoreArena_PlayerEnt(float num)
{
	if (num < 1) {
		return (__NULL__);
	}
	entity candidate = findfloat(world, ::entnum, num);
	if (candidate && candidate._isPlayer) {
		return ((ncPlayer)candidate);
	}
	return (__NULL__);
}

/* The player a header side shows. The server lists each side's competitors
 * as entity numbers (arena_sideents<side>, lead first). A team side, in
 * Freeze Tag 2v2 or the Archstiletto challengers, shows our own player when
 * we fight on it, otherwise its lead. The side labels there are team names,
 * so the old name lookup found nobody. */
static ncPlayer
WebCoreArena_SidePlayer(int side)
{
	string list = ArenaViewInfo_String(sprintf("arena_sideents%i", side));
	int count = (int)tokenize(list);
	float lead = 0;

	for (int i = 0i; i < count; i++) {
		float num = stof(argv(i));
		if (num < 1) {
			continue;
		}
		if (num == player_localnum + 1) {
			lead = num;
			break;
		}
		if (lead < 1) {
			lead = num;
		}
	}
	return WebCoreArena_PlayerEnt(lead);
}

static string
WebCoreArena_PlayerJSON(string playerName, ncPlayer pl, float hp, float hpMax)
{
	/* The scoreboard mini gauge is specifically the EX groove, independent of
	 * whatever resource the hero's main HUD is currently presenting. */
	float gaugeValue = 0;
	float gaugeMax = 100;

	if (pl) {
		gaugeValue = pl.m_ex;
		gaugeMax = max(1, pl.m_exMax);
	}
	hpMax = max(1, max(hpMax, hp));

	string result = strcat("{\"name\":", WebCoreArena_JSONString(playerName),
		",\"gaugeType\":", itos(HERO_GROOVE_EX), ",\"gaugeValue\":", ftos(gaugeValue));
	result = strcat(result, ",\"gaugeMax\":", ftos(gaugeMax),
		",\"health\":", ftos(max(0, hp)), ",\"healthMax\":", ftos(hpMax), "}");
	return (result);
}

static string
WebCoreArena_HudPlayerJSON(int side)
{
	/* HP is published by the server from the arena competitor slot.  Do not
	 * derive it from a CSQC player entity: remote entities can be hidden or
	 * stale even while their scoreboard slot remains valid. */
	return WebCoreArena_PlayerJSON(ArenaViewInfo_String(sprintf("arena_name%i", side)),
		WebCoreArena_SidePlayer(side),
		ArenaViewInfo_Integer(sprintf("arena_health%i", side)),
		ArenaViewInfo_Integer(sprintf("arena_healthmax%i", side)));
}

/* Every competitor on a header side, lead first, for the 2v2 header:
 * [{player},{player}]. Names come from the player slot; HP from the
 * server's arena_sidehp list, in the same order as arena_sideents. */
static string
WebCoreArena_HudTeamJSON(int side)
{
	string ents = ArenaViewInfo_String(sprintf("arena_sideents%i", side));
	string hps = ArenaViewInfo_String(sprintf("arena_sidehp%i", side));
	int count = (int)tokenize(ents);
	float nums[4];
	int n = 0i;

	for (int i = 0i; i < count && n < 4i; i++) {
		nums[n] = stof(argv(i));
		n++;
	}
	float hp[4];
	float hpMax[4];
	int hpCount = (int)tokenize(hps);
	for (int i = 0i; i < n; i++) {
		hp[i] = 0;
		hpMax[i] = 1;
		if (i < hpCount) {
			string pair = argv(i);
			float slash = strstrofs(pair, "/");
			if (slash > 0) {
				hp[i] = stof(substring(pair, 0, slash));
				hpMax[i] = stof(substring(pair, slash + 1, -1));
			}
		}
	}

	string result = "[";
	for (int i = 0i; i < n; i++) {
		float num = nums[i];
		string name = (num >= 1) ? getplayerkeyvalue((float)(num - 1), "name") : "";
		result = strcat(result, (i > 0i) ? "," : "",
			WebCoreArena_PlayerJSON(name, WebCoreArena_PlayerEnt(num), hp[i], hpMax[i]));
	}
	return strcat(result, "]");
}

/* Outside the arena modes the header shows the top two frag leaders (the
 * same pick as base/src/hud/hud.qc), so their EX comes from those slots.
 * There is no arena competitor slot here, so HP is the replicated player's
 * own: the max is our own stat (STAT_USER + 3) or the hero decl's. */
var float g_webcoreArenaSlotHp[32];
var float g_webcoreArenaSlotHpMax[32];

static string
WebCoreArena_FragLeaderJSON(int rank)
{
	int best1 = -1i;
	int best2 = -1i;
	int frags1 = 0i;
	int frags2 = 0i;

	for (int i = 0i; i < 32i; i++) {
		if (STRING_SET(getplayerkeyvalue(i, "name")) == false) {
			continue;
		}
		int frags = (int)getplayerkeyfloat(i, "frags");
		if (best1 < 0i || frags > frags1) {
			best2 = best1;
			frags2 = frags1;
			best1 = i;
			frags1 = frags;
		} else if (best2 < 0i || frags > frags2) {
			best2 = i;
			frags2 = frags;
		}
	}

	int slot = (rank == 1i) ? best1 : best2;
	if (slot < 0i) {
		return WebCoreArena_PlayerJSON("", __NULL__, 0, 1);
	}
	ncPlayer pl = WebCoreArena_PlayerEnt((float)(slot + 1i));
	if (pl) {
		float hpMax = pl.health;
		if ((float)slot == player_localnum) {
			hpMax = getstatf(STAT_USER + 3);
		} else if (STRING_SET(pl.declclass)) {
			/* max_health isn't networked; the hero decl sets it at spawn */
			hpMax = stof(EntityDef_GetKeyValue(pl.declclass, "max_health"));
		}
		g_webcoreArenaSlotHp[slot] = pl.health;
		g_webcoreArenaSlotHpMax[slot] = max(1, hpMax);
	} else if (g_webcoreArenaSlotHpMax[slot] <= 0) {
		/* never seen: the HUD's own default, a full mark */
		g_webcoreArenaSlotHp[slot] = g_webcoreArenaSlotHpMax[slot] = 4;
	}
	/* a player who isn't networked to us keeps the HP we last saw, rather
	 * than reading as dead */
	float hp = g_webcoreArenaSlotHp[slot];
	return WebCoreArena_PlayerJSON(getplayerkeyvalue(slot, "name"), pl, hp, g_webcoreArenaSlotHpMax[slot]);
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
		/* Deathmatch and the other non-arena modes still draw the header. */
		snapshot = strcat("{\"active\":false,\"hudPlayers\":[",
			WebCoreArena_FragLeaderJSON(1i), ",", WebCoreArena_FragLeaderJSON(2i), "]");
		/* the header picks its layout by mode; outside the arena modes it
		 * shows only the clock, and only when the mode has a time limit */
		snapshot = strcat(snapshot, ",\"mode\":", WebCoreArena_JSONString(serverinfo.GetString("mode")),
			",\"hasTimer\":", (serverinfo.GetFloat("timelimit") > 0) ? "true" : "false");
		snapshot = strcat(WebCoreArena_AppendHud(strcat(snapshot, ",\"local\":{\"state\":0")), "}}");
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
	/* Plain ifs on purpose: fteqcc compiled
	 * `needsHero = g_webcoreArenaChoosingHero || (joining && ...)` as a
	 * store of the left side alone, with the OR computed into a temp and
	 * dropped, so JOIN QUEUE never asked for a hero. */
	needsHero = false;
	if (g_webcoreArenaChoosingHero)
		needsHero = true;
	if (joining && STRING_SET(localHero) == false)
		needsHero = true;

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
		WebCoreArena_HudPlayerJSON(1i), ",", WebCoreArena_HudPlayerJSON(2i), "]");
	/* the 2v2 header (Freeze Tag) shows every competitor of each side */
	snapshot = strcat(snapshot, ",\"hudTeams\":[",
		WebCoreArena_HudTeamJSON(1i), ",", WebCoreArena_HudTeamJSON(2i), "]");
	snapshot = strcat(snapshot, ",\"hasTimer\":true");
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
