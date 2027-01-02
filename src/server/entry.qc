/*
 * Copyright (c) 2016-2022 Vera Visions LLC.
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

static int g_mapSpawnEntityCount;
var bool g_mapEntitiesLoaded = false;
var bool g_menuBackgroundMapMode = false;
.bool gotData;

/** Called once every single tic on the server. */
void
StartFrame(void)
{
	/* For entity parenting to work, we need to go through and run on every
	 * this method on every ncEntity class */
	for (entity a = world; (a = findfloat(a, ::identity, 1));) {
		ncEntity ent = (ncEntity)a;
		ent.ParentUpdate();
	}

	if (g_ruleCProgs) {
		externset(g_ruleCProgs, frametime, "frametime");
	}

	if (g_mapCProgs) {
		externset(g_mapCProgs, frametime, "frametime");
	}

	if (g_grMode)
		if (g_grMode.FrameStart && time > 1)
			g_grMode.FrameStart();
	if (g_mapCProgs && g_grMap && time > 1)
		g_grMap.FrameStart();

	/* Once per server tick, independent of client input frequency. */
	for (entity gaugePlayer = world; (gaugePlayer = next.Player(gaugePlayer));) {
		HeroDoubleLaser_UpdateCast(gaugePlayer);
		HeroActions_UpdateGauge(gaugePlayer, frametime);
		ArchInstall_ServerFrame(gaugePlayer);
	}
	GrooveSlowmo_ServerFrame();
	Vote_Frame();
}

/** Called when the client-slot is being prepared for a player.
The client may not fully spawn into the world (yet), as they're still
loading or receiving packets.

The `self` global is the connecting client in question.
*/
void
ClientConnect(void)
{
	/* this will hide/remove the player from other clients */
	ncPlayer pl = (ncPlayer)self;

	if (g_menuBackgroundMapMode == false) {
		if (ncAuthManager::Connect(pl) == false) {
			return;
		}
	}

	/* not necessary to do this again */
	if (pl.declclass != "ncPlayer") {
		spawnfunc_ncPlayer();
	}

	pl.SetSolid(SOLID_NOT);
	pl.SetMovetype(MOVETYPE_NONE);
	pl.SetModelindex(0);
	pl.SetTeam(0);
	pl.Disappear();
	pl.classname = "";
	pl.flags = 0;
	pl.deaths = 0;
	pl.frags = 0;
	pl.score = 0;
	pl.gotData = false;
	pl.team = TEAM_CONNECTING;
	pl.flags |= FL_CLIENT;
	pl._isPlayer = true;

	userinfo.SetString(pl, "*team", "0");
	/* Stiletto Guard Break count (stiletto_combat.qc): fresh on every map. */
	userinfo.SetString(pl, "*gbreaks", "");
	/* ArchStiletto grab stacks and hold flag (arch_charge.qc) */
	userinfo.SetString(pl, "*archgrabs", "");
	userinfo.SetString(pl, "*archhold", "");

	ncStats::Connect(pl);

	g_grMode.PlayerConnect((ncPlayer)self);
	if (g_mapCProgs && g_grMap)
		g_grMap.PlayerConnect((ncPlayer)self);

	for (ncAddonDelegate addonEnum = __NULL__; (addonEnum = AddonManager_NextAddon(addonEnum));) {
		addonEnum.PlayerConnect((ncPlayer)self);
	}

	if (physics_supported() == TRUE) {
		serverinfo.SetBool("physics", true);
	} else {
		serverinfo.SetBool("physics", false);
	}
}

/* QW player edicts 1..maxclients are not ED_Clear'd on drop. next.Player
 * walks _isPlayer, so leave that false and wipe the visible name or the
 * slot stays occupied after timeout/crash. */
static void
Client_VacateSlot(void)
{
	ncPlayer pl = (ncPlayer)self;

	if (g_grMode) {
		g_grMode.PlayerDisconnect(pl);
	}
	if (g_mapCProgs && g_grMap)
		g_grMap.PlayerDisconnect(pl);

	for (ncAddonDelegate addonEnum = __NULL__; (addonEnum = AddonManager_NextAddon(addonEnum));) {
		addonEnum.PlayerDisconnect(pl);
	}

	ncStats::Disconnect(pl);
	pl.SetSolid(SOLID_NOT);
	pl.SetMovetype(MOVETYPE_NONE);
	pl.SetModelindex(0);
	pl.SetHealth(0);
	pl.MakeInvulnerable();
	pl.SetTeam(0);
	pl.Disappear();
	pl.classname = "";
	pl.flags = 0;
	pl.deaths = 0;
	pl.frags = 0;
	pl.score = 0;
	pl.netname = "";
	pl._isPlayer = false;
	userinfo.SetString(pl, "*team", "0");

	ncAuthManager::Disconnect(pl);
}

/** Called when a player leaves the server. At the end of the function the
client slot referred to by the `self` global will be cleared.
This means the fields will still be accessible inside of this function.
*/
void
ClientDisconnect(void)
{
	Client_VacateSlot();
}

/** Called by the `kill` console command.
The `self` global is the client issuing the command.
*/
void
ClientKill(void)
{
	if (g_menuBackgroundMapMode == true) {
		return;
	}

	if (g_grMode) {
		g_grMode.PlayerKill((ncPlayer)self);
	}
}

/** This is run every frame on every spectator.
The `self` global refers to one of any given amount of spectator.
*/
void
SpectatorThink(void)
{
	if (self.classname == "spectator") {
		ncSpectator spec = (ncSpectator)self;
		spec.PreFrame();
		spec.PostFrame();
		return;
	}
}

/** Called when a ncSpectator joins the server.
The `self` global is the connecting ncSpectator in question.
*/
void
SpectatorConnect(void)
{
	/* Engine observers arrive as raw client edicts. There is no spectator
	 * entityDef, so changeClass("spectator") leaves them uninitialized. */
	spawnfunc_ncSpectator();
	ncSpectator spec = (ncSpectator)self;
	spec.classname = "spectator";
	spec.solid = SOLID_NOT;
	spec.movetype = MOVETYPE_NOCLIP;
	spec.pvsflags = PVSF_IGNOREPVS;
	spec.SendFlags = -1;
	setsize(spec, [0,0,0], [0,0,0]);
}

/** Called when a ncSpectator leaves the server.
The `self` global is the leaving ncSpectator in question.
Attributes cleared when this function is done executing.
*/
void
SpectatorDisconnect(void)
{
	Client_VacateSlot();
}

/** Called when a player enters the game, having fully connected and loaded into
the session.
The `self` global is the player in question.
The 'parmX' globals are also populated with any data carried over from
past levels for the player in question.
*/
void
PutClientInServer(void)
{
	ncPlayer ourPlayer = (ncPlayer)self;

	/* we're officially in-game now. */
	ourPlayer.team = TEAM_UNASSIGNED;


	if (g_menuBackgroundMapMode == true) {
		/* the game and its triggers start when the player is ready to see it */
		self.health = 100;
		self.classname = "player";
		return;
	}

	if (ncAuthManager::AllowRespawn(ourPlayer) == false) {
		return;
	}

	ncStats::Enter(ourPlayer);

	/* A team mode may have painted this player in a team colour on an
	   earlier map: give them their own colours back before the new mode
	   decides. The keys are the ones a game's rules write with
	   Colors_SetTeam (_teamcolor, the colour it set; _topcolor and
	   _bottomcolor, the player's own). A colour the player picked since
	   no longer matches _teamcolor and is kept. */
	if (STRING_SET(infokey(ourPlayer, "_teamcolor"))) {
		string teamColor = infokey(ourPlayer, "_teamcolor");

		if (infokey(ourPlayer, "topcolor") == teamColor)
			forceinfokey(ourPlayer, "topcolor", infokey(ourPlayer, "_topcolor"));
		if (infokey(ourPlayer, "bottomcolor") == teamColor)
			forceinfokey(ourPlayer, "bottomcolor", infokey(ourPlayer, "_bottomcolor"));

		forceinfokey(ourPlayer, "_teamcolor", "");
	}

	if (g_grMode) {
		g_grMode.PlayerSpawn(ourPlayer);
	}

	/* handle transitions */
	ncSessionManager::HandleLevelTransition();
	if (g_mapCProgs && g_grMap)
		g_grMap.PlayerSpawn(ourPlayer);

	/* handle plugins */
	for (ncAddonDelegate addonEnum = __NULL__; (addonEnum = AddonManager_NextAddon(addonEnum));) {
		addonEnum.PlayerSpawn(ourPlayer);
	}

	if (g_grMode.IsMultiplayer() == true && ourPlayer.deaths <= 0) {
		bprint(PRINT_HIGH, sprintf("%s^d entered the game.\n", ourPlayer.netname));
	}

	/* activate all game_playerspawn entities */
	for (entity a = world; (a = find(a, ::targetname, "game_playerspawn"));) {
		ncEntity t = (ncEntity)a;

		if (t.Trigger) {
			t.Trigger(ourPlayer, TRIG_TOGGLE);
		}
	}

	if (g_grMode.InIntermission() == true) {
		g_grMode.IntermissionToPlayer(ourPlayer);
	}

	/* A bot carried over a map change is put back in by the engine
	   (ClientConnect, then PutClientInServer), not by
	   Bot_InsertIntoGame, so nothing picks it a team: in a team mode it
	   would stay a spectator on team 0 for good. Have it pick one on its
	   next input frame, the same way a newly added bot does. (Not right here:
	   on some engines this runs before the new map's rules have set up
	   their teams.) */
	if (is.Bot(ourPlayer) && g_botInserting == false) {
		ourPlayer.botNeedsTeam = true;
	}
}

/** Run before game physics have taken place.
The `self` global refers to a single client, as this function is called
times the amount of players in a given game.
*/
void
PlayerPreThink(void)
{
	ncPlayer ourPlayer = (ncPlayer)self;
	bool isBot = is.Bot(ourPlayer);

	if (g_mapEntitiesLoaded) {
		return;
	}

	if (!STRING_SET(ourPlayer.classname) && isBot) {
		Bot_InsertIntoGame(ourPlayer);
		return;
	}

	if (is.Player(ourPlayer)) {
		return;
	}

	if (ourPlayer.classname == "spectator") {
		//ncSpectator spec = (ncSpectator)self;
		//spec.PreFrame();
		return;
	}

	if (is.Bot(ourPlayer)) {
		((ncBot)ourPlayer).BotPreFrame();
	}


	if (g_grMode) {
		g_grMode.PlayerPreFrame((ncPlayer) ourPlayer);
	}
}

/** Run after game physics have taken place.
The `self` global refers to a single client, as this function is called
times the amount of players in a given game.
*/
void
PlayerPostThink(void)
{
	ncPlayer ourPlayer = (ncPlayer)self;
	bool isBot = is.Bot(ourPlayer);

	if (g_mapEntitiesLoaded) {
		return;
	}

	if (!STRING_SET(ourPlayer.classname) && isBot) {
		Bot_InsertIntoGame(ourPlayer);
		return;
	}

	if (ourPlayer.classname == "spectator") {
		SpectatorThink();
		return;
	}

	if (!is.Player(ourPlayer)) {
		return;
	}

	if (is.Bot(ourPlayer)) {
		((ncBot)ourPlayer).BotPostFrame();
	}

	if (g_grMode) {
		g_grMode.PlayerPostFrame(ourPlayer);
		ourPlayer.EvaluateEntity();
		userinfo.SetString(ourPlayer, "*score", ftos(ourPlayer.score));
	}
}

/** Called when we spawn in a new map (both single and multiplayer) with no level
change ever having taken place.
The `self` global does not refer to anything.
*/
void
SetNewParms(void)
{
	InitPrint("Setting New Level Parameters");

	if (g_grMode) {
		g_grMode.LevelNewParms();
	}
}

/** Called whenever a single-player level change is about to happen, carrying
over data from one level to the next. This is not called with the 'map' command.

The `self` global refers to a client that's partaking in the level-change.
Make sure we're saving important fields/attributes in the 'parmX' globals
allocated for every client.
*/
void
SetChangeParms(void)
{
	ncPlayer ourPlayer = (ncPlayer)self;

	InitPrint("Setting Level-Change Parameters");

	if (g_grMode) {
		g_grMode.LevelChangeParms(ourPlayer);
	}
}

/** Run whenever an input packet by a client has been received.

The `self` global is the entity having sent the input packet,
with the input_X globals being set to the appropriate data.
*/
void
SV_RunClientCommand(void)
{
	ncClient cl = (ncClient)self;

	if (g_mapEntitiesLoaded == false) {
		return;
	}

	/* the map and its rules are up: a bot carried over from the last
	   map may still need a team */
	if (is.Bot(cl)) {
		Bot_CheckTeam((ncPlayer)cl);
	}

	/* After a match IntermissionStart parks every player as a spectator,
	 * whose input never reaches ncPlayer::ProcessInput, so "fire or jump
	 * to continue" was never heard and the match never left intermission.
	 * Hear it here, for every client. */
	if (g_grMode && g_grMode.InIntermission() == true) {
		g_grMode.IntermissionEnd();
	}

	/* real free-fly spectators are not is.Player() — route input here */
	if (cl.classname == "spectator") {
		ncSpectator spec = (ncSpectator)cl;

		cl.v_angle = input_angles;
		if (cl.SharedInputFrame)
			cl.SharedInputFrame();
		if (cl.ServerInputFrame)
			cl.ServerInputFrame();
		spec.EvaluateEntity();
		return;
	}

	if (!is.Player(cl)) {
		return;
	}

	trigger_auto_trigger();

	if (g_menuBackgroundMapMode == true) {
		return;
	}

	CheatersLament((ncPlayer)cl, input_angles, input_buttons, input_timelength);
	cl.v_angle = input_angles;

	/* FIXME: before a splitscreen player disconnects, it often sends
	   one last SV_RunClientCommand which causes an error if we don't
	   check these two methods here */
	if (cl.SharedInputFrame)
		cl.SharedInputFrame();
	if (cl.ServerInputFrame)
		cl.ServerInputFrame();

	if (cl.gotData == false) {
		BreakModel_SendClientData(cl);
		cl.gotData = true;
	}

	cl.impulse = 0;
}

/** Any 'cmd' from the client get sent here and handled.
Unlike ConsoleCommmand() if you want to let the server engine
take over, you need to pass the string 'cmd' over via clientcommand().

Notable examples of client cmd's involve the chat system.
*/
void
SV_ParseClientCommand(string cmd)
{
	int argc;
	ncClient theClient = (ncClient)self;

	if (g_menuBackgroundMapMode == true) {
		return;
	}

	/* A client can send 'cmd' while it is still connecting, before
	   ClientConnect has made its edict an ncPlayer. The game and its rules
	   would then call class methods that do not exist yet (NULL function,
	   which aborts a stock FTE server). Leave such commands to the engine. */
	if (!theClient.Input || !theClient.SharedInputFrame) {
		clientcommand(self, cmd);
		return;
	}

	for (ncAddonDelegate addonEnum = __NULL__; (addonEnum = AddonManager_NextAddon(addonEnum));) {
		addonEnum.ClientCommand(theClient, cmd);
	}

	/* give the game-mode a chance to override us */
	if (g_grMode) {
		if (g_grMode.ClientCommand(theClient, cmd) == true) {
			return;
		}
	}

	argc = (int)tokenize(cmd);

	Cmd_ParseClientCommand(theClient, cmd, argc);
}

/** Called when the QC module gets loaded.
No entities exist yet and we are unable to allocate any in here.
So avoid calling spawn() related functions here. */
void
init(float prevprogs)
{
	InitPrint("Initializing Server Game");
	ncLog("Built: %s %s", __DATE__, __TIME__);
	ncLog("QCC: %s", __QCCVER__);

	_server_main();
	_shared_main();

	Skill_Init();
	Constants_Init();
	MapTweaks_Init();
	MapC_Init();

	ncStats::Init();

	/* engine-native HUD bridge: expose clip / reload / grapple-charges to the
	 * C-side HUD (cl_native_hud.c NHUD_STAT_*). Mirrored per-frame in
	 * ncPlayer::EvaluateEntity. */
	clientstat(STAT_USER + 0, EV_INTEGER, hudStatClip);
	clientstat(STAT_USER + 1, EV_FLOAT, hudStatReload);
	clientstat(STAT_USER + 2, EV_INTEGER, hudStatCharges);
	clientstat(STAT_USER + 3, EV_FLOAT, hudStatMaxHealth);
	clientstat(STAT_USER + 4, EV_FLOAT, hudStatAbilityCooldown);

	/* DO NOT EVER CHANGE THESE. */
	cvars.SetString("r_meshpitch", "1");

	/* ENGINE, PLS FIX */
	input_cursor_entitynumber = 0;
	g_mapEntitiesLoaded = false;
}

/** Called inside initents() to make sure the entities have their Respawn()
method called at the beginning of them having spawned.
*/
void
init_respawn(void)
{
	int spawnCounter = 0i;

	ncMapDelegate::InitialRespawn();

	if (g_grMode) {
		g_grMode.InitPostEnts();
	}

	/* of all the map entities that we wanted to spawn, how many are left? */
	for (entity a = world; (a = findfloat(a, ::_mapspawned, true));) {
		ncEntity ent = (ncEntity)a;
		//ent.Respawn();
		spawnCounter++;
	}

	g_mapEntitiesLoaded = true;

	/* clients can PutClientInServer before map spawnpoints finish Respawn();
	   re-place anyone still parked at world origin */
	Spawn_RepositionPlayersAtOrigin();

	ncLog("...%i entities spawned (%i inhibited)", g_mapSpawnEntityCount, g_mapSpawnEntityCount - spawnCounter);
	Nodes_Init();
	ncStats::StartGame();

	remove(self);
}

void
SV_Shutdown(void)
{
	ncStats::Shutdown();
}

entity g_respawntimer;

/* system/api.qc, compiled after this file */
void SHPF_serverinfo_SetList(string listPrefix, string listValue);

/** Called by the engine when we're ready to spawn entities.
Before this, we are not able to spawn, touch or allocate any entity slots.
*/
void
initents(void)
{
	ncRuleDelegate currentRule;
	ncMapDelegate currentMap;

	/* make g_gametype a real cvar, so "g_gametype duel" typed at the
	 * console sets it instead of being an unknown command */
	registercvar("g_gametype", "");

	forceinfokey(world, "teams", "");
	forceinfokey(world, "teamplay", "");
	forceinfokey(world, "coop", "");
	/* Serverinfo outlives the map. Mode state left set follows the player
	 * into the next mode: dm_lobby's lobby_state drew the lobby overlay,
	 * and the arena's arena_state made every later hero prompt open the
	 * Duel arena page, over a deathmatch, taking the input. The mode that
	 * owns them sets them again when it starts. */
	forceinfokey(world, "lobby_state", "");
	{
		int arenaKeyCount = tokenize("arena_state arena_round arena_ready "
			"arena_score1 arena_score2 arena_winner arena_result arena_heroes "
			"arena_deadline arena_lock arena_ents arena_vote arena_set "
			"arena_set_serial arena_set_closed arena_set_left arena_set_log "
			"arena_mode arena_sideents1 arena_sideents2 arena_sidehp1 arena_sidehp2");

		for (int i = 0i; i < arenaKeyCount; i++) {
			forceinfokey(world, argv(i), "");
		}

		SHPF_serverinfo_SetList("arena_heroes_", "");
	}

	/* The same goes for the per-player star keys a mode owns: clients
	 * (seat bots included) stay connected across the map change and
	 * keep their userinfo, so *arena_state 3 or *lobby_state 1 from the
	 * last duel or lobby showed up in every later mode, and a leftover
	 * *stiletto_boss kept the boss rules on in a mode without a boss.
	 * The owning mode sets them again when the player joins it. */
	{
		int playerKeyCount = tokenize("*arena_state *lobby_state "
			"*duel_joining *stiletto_boss");
		int clientSlots = cvars.GetInteger("maxclients");

		for (int clientNum = 1i; clientNum <= clientSlots; clientNum++) {
			entity clientEntity = edict_num((float)clientNum);

			if (clienttype(clientEntity) == CLIENTTYPE_DISCONNECTED) {
				continue;
			}

			for (int keyNum = 0i; keyNum < playerKeyCount; keyNum++) {
				forceinfokey(clientEntity, argv(keyNum), "");
			}
		}
	}

	/* clean up... */
	for (int teamID = 1; teamID < 1000; teamID++) {
		forceinfokey(world, sprintf("team_%i", teamID), "");
		forceinfokey(world, sprintf("teamscore_%i", teamID), "");
		forceinfokey(world, sprintf("teamcolor_%i", teamID), "");
		forceinfokey(world, sprintf("teamclosed_%i", teamID), "");
		forceinfokey(world, sprintf("teamspawn_%i", teamID), "");
		forceinfokey(world, sprintf("teamclass_%i", teamID), "");
		SHPF_serverinfo_SetList(sprintf("teamclass_%i_", teamID), "");
	}

	forceinfokey(world, sprintf("teamspawn_%d", TEAM_CONNECTING), "");
	forceinfokey(world, sprintf("teamspawn_%d", TEAM_UNASSIGNED), "info_player_start");
	forceinfokey(world, sprintf("teamspawn_%d", TEAM_SPECTATOR), "info_spectator_start");

	g_ents_initialized = false;
	EntityDef_Init();
	Ammo_Init();
	SoundDef_Init();
	PropData_Init();
	SurfData_Init();
	DecalGroups_Init();
	Materials_Init();
	MOTD_Init();
	PMove_Init();
	g_ents_initialized = true;

	BodyQue_Init();

	/* EntityDef_Precaches no-ops while this flag is true. Drop it so
	 * player.def snd_* / model keys actually land in the precache tables. */
	g_ents_initialized = false;
	precache.Entity("player");
	/* the hiss of a spray (Spraylogo.qc CSEv_Spraylogo plays it) */
	SoundDef_Precache("SprayCan.Paint");
	g_ents_initialized = true;

	RuleC_Init();
	currentRule.LinkProgs();
	currentMap.LinkProgs();

	Game_Worldspawn();
	Decals_Init();
	Sentences_Init();
	Activities_Init();

	/* TODO: Make sure every entity calls Respawn inside the constructor, then
	 * remove this */
	g_respawntimer = spawn();
	g_respawntimer.think = init_respawn;
	g_respawntimer.nextthink = time + 0.25f;

	/* menu background lock */
	if (cvars.GetBool("sv_background") == true) {
		/* trade them in. */
		serverinfo.SetBool("background", true);
		/* map_background runs the backdrop with g_gametype singleplayer
		 * and coop 1. Hand those back, or the next map started from the
		 * console inherits singleplayer rules (no hero pick, and death
		 * waits on a quicksave that isn't there). */
		localcmd("sv_background 0\nset g_gametype \"\"\nset coop 0\n");
		g_menuBackgroundMapMode = true;
	} else {
		serverinfo.SetBool("background", false);
		g_menuBackgroundMapMode = false;
	}

	/* the maxclients serverinfo key? yeah, that one lies to the client. so
	 * let's add our own that we can actually trust. */
	serverinfo.SetInteger("sv_playerslots", cvars.GetInteger("sv_playerslots"));

	currentRule = currentRule.ActiveInstance();
	currentMap = currentMap.ActiveInstance();

	g_ents_initialized = false;
	currentRule.Precache();
	currentMap.Precache();
	g_ents_initialized = true;

	Mapcycle_Init();
	Vote_Init();
	ChangeTarget_Activate();

	BotLib_Init();

	/* engine hacks for dedicated servers */
	cvars.SetFloat("s_nominaldistance", 1536.0f);

	/* other engine hacks */
	cvars.SetBool("sv_nqplayerphysics", false);
}

/** Any command executed on the server (either tty, rcon or `sv`) gets
sent here first.

When returning FALSE the server will interpret the command.
Returning TRUE will mark the command as 'resolved' and the engine
will not attempt handling it.

The client-side equivalent is `CSQC_ConsoleCommand` (src/client/entry.qc)
*/
float
ConsoleCmd(string cmd)
{
	ncPlayer pl;

	/* some sv commands can only be executed by a player in-world */
	if (!self) {
		other = world;

		while ((other = nextent(other))) {
			if (clienttype(other) == CLIENTTYPE_REAL) {
				self = other;
				break;
			}
		}
	}

	pl = (ncPlayer)self;

	/* give the game-mode a chance to override us */
	if (g_grMode) {
		if (g_grMode.ConsoleCommand(pl, cmd) == TRUE) {
			return (1);
		}
	}

	/* time to handle commands that apply to all games */
	tokenize(cmd);
	return Cmd_ParseServerCommand();
}

/** Returns TRUE if the server can pause the server when the 'pause' command
is being executed.
*/
float
SV_ShouldPause(float newstatus)
{
	if (g_menuBackgroundMapMode == true) {
		return (0);
	}

	if (cvars.GetBool("pausable") == true) {
		return (1);
	}

	if (cvars.GetFloat("sv_playerslots") > 1) {
		return (0);
	}

	return (newstatus);
}

/** Called by the engine when we're loading a savegame file.

This deals with the de and re-allocation of all map entities from
the passed file handle.
*/
void
SV_PerformLoad(float fh, float entcount, float playerslots)
{
	ncSessionManager::RestoreStateFromHandle(fh, entcount, playerslots);
}

/** Called when we are saving our game. We only get passed a file handle
to work with and dump entity data as well as some global info directly
into it.
*/
void
SV_PerformSave(float fh, float entcount, float playerslots)
{
	ncSessionManager::SaveStateToHandle(fh, entcount, playerslots);
}

/** Called by the engine to check with us if a spawn function exists.

The `self` global refers to an already allocated entity, which we have
to remove in case we won't initialize it.
*/
void
CheckSpawn(void() spawnfunc)
{
	ncEntity ent = (ncEntity)self;
	string desiredClass = ent.classname;
	static string lastClass;
	bool skipLoad = false; /* entity data will be loaded elsewhere */

	/* cancel out early */
	if (ent == world) {
		GrooveSlowmo_Init();
		worldspawn();
		return;
	}

	/* Quake compat: spawnflag filter compatibility */
	if (cvars.GetBool("g_spawnflagFilter") == true) {
		bool discardEntity = false;

		if (serverinfo.GetString("mode") == "deathmatch") {
			if (ent.spawnflags & 2048) {
				discardEntity = true;
			}
		} else if (serverinfo.GetString("mode") == "singleplayer") {
			if (ent.spawnflags & 256 && cvars.GetInteger("skill") == 0i) {
				discardEntity = true;
			} else if (ent.spawnflags & 512 && cvars.GetInteger("skill") == 1i) {
				discardEntity = true;
			} else if (ent.spawnflags & 1024 && cvars.GetInteger("skill") == 2i) {
				discardEntity = true;
			}
		}

		if (discardEntity == true) {
			ncLog("...discarded %s (%d) due to spawnflag rules", ent.classname, num_for_edict(ent));
			remove(ent);
			return;
		}
	}

	/* give it a copy of its spawndata. */
	ent.m_rawSpawnData = __fullspawndata;
	ent.spawnclass = desiredClass; /* EntityDef_ will override this later, needed for saves */

	/* no longer needed, immediately discard. */
	__fullspawndata = "";
	g_ents_initialized = false;

	/* we have to diverge here in order to support in-code class entities,
	   decl entities and overrides of both.

	   this switch also controls the priority:

	   1. maptweaks, can override anything.
	   2. entitydef, can even override built-in class names
	      2.0 entitydef, defined in a map (maps/foobar.def)
		  2.1 entitydef, defined within decls/def/X.def
	   3. in-code classes */
	if (MapTweak_EntitySpawn(ent) == true) {
		skipLoad = true;
	} else if (EntityDef_SwitchClass(ent, desiredClass) != __NULL__) {
		skipLoad = true;
	} else if (spawnfunc) {
		spawnfunc();
		ent.classname = desiredClass;
	} else {
		ent.identity = 0;
	}
	g_ents_initialized = true;

	/* check if this entity was meant to spawn on the client-side only */
	if (ent.identity) {
		if (ent.CanSpawn(false) == false) {
			ent.Destroy();
		}
	} else {
		/* don't need to spam repetitive messages */
		if (lastClass != desiredClass) {
			ncError("Unimplemented entity class %S.", desiredClass);
		}

		lastClass = desiredClass;
		remove(ent);
		return;
	}

	ent._mapspawned = true;
	ent._loading = true;

	if (skipLoad == false) {
		/* this entity is good, attempt to spawn it. */
		if (STRING_SET(ent.m_rawSpawnData)) {
			for (int i = 1; i < (tokenize(ent.m_rawSpawnData) - 1); i += 2) {
				ent.SpawnKey(argv(i), argv(i+1));
			}
		}

		if (STRING_SET(ent.m_gameModeFilter)) {
			if (ent.m_gameModeFilter != g_ruleCName) {
				ent._loading = false;

				if (ent.identity) {
					ent.ScheduleThink(ent.Destroy, 0.0f);
				} else {
					remove(ent);
				}
				return;
			}
		}

		ent._loading = false;
		g_ents_initialized = false;
		ent.Spawn();
		g_ents_initialized = true;
	}

	/* count and mark as map spawned */
	g_mapSpawnEntityCount++;
}
