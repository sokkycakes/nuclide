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

void EFX_UpdateListener(ncView);
void Client_SendLocalKeys(bool forced);

const string g_rtEnvSphereMaterial = "rtenvsphere";

void
init(float prevprogs)
{
	_client_main();
	_shared_main();
}

string CSQC_GenerateMaterial(string shadername)
{
	Materials_OnLoad(shadername);
	return (__NULL__);
// 	return (shadername);
// 	ncError("%S", shadername);
}

/** Updates our seat pointers.
Call this when you need to verify we're
getting the current player's info and not someone elses on the same
machine (splitscreen).
*/
void
CSQC_UpdateSeat(void)
{
	int s = (float)getproperty(VF_ACTIVESEAT);
	pSeat = &g_seats[s];
	pSeatLocal = &g_seatslocal[s];
	g_view = g_viewSeats[s];
}

/** Entry function that is required by the engine.
Called once when the csprogs.dat file is loaded upon loading our client.
Also called when map changes happen.
*/
void
CSQC_Init(float apilevel, string enginename, float engineversion)
{
	InitPrint("Initializing Client Game");

	ncLogAlways("Game Logic Info: Date=%s Time=%s Compiler=%S", __DATE__, __TIME__, __QCCVER__);
	ncLogAlways("Game Runtime Info: API=%d Engine=%S Version=%d", apilevel, enginename, engineversion);

	for (int i = 0i; i < 4i; i++) {
		g_viewSeats[i] = spawn(ncView);
		g_viewSeats[i].SetSeatID(i);
	}

	pSeat = &g_seats[0];
	pSeatLocal = &g_seatslocal[0];
	g_view = g_viewSeats[0];

	g_numplayerslots = (int)serverkeyfloat("sv_playerslots");

	Cmd_Init();

	Constants_Init();
	SoundDef_Init();
	SurfData_Init();
	PropData_Init();
	DecalGroups_Init();

	/* VGUI */
	Locale_Init();
	VGUI_Init();

	/* Game specific inits */
	ClientGame_Init(apilevel, enginename, engineversion);
	Titles_Init();
	Sentences_Init();
	Decals_Init();
	Way_Init();
	Materials_Init();
	Commandmenu_Init();
	Activities_Init();

	/* let the menu know we're a multi or a singleplayer game */
	if (serverinfo.GetInteger("sv_playerslots") == 1i) {
		ncLog("Running a singleplayer game.");
		cvars.SetBool("_menu_singleplayer", true);
	} else {
		ncLog("Running a multiplayer game.");
		cvars.SetBool("_menu_singleplayer", false);
	}

	g_cheats = (serverkey("*cheats") == "ON") ? true : false;

	EntityDef_Init();
	Ammo_Init();
	WorldSpawn_Init();

	g_overview = ncRadar::InitForCurrentMap();

	HUD_Init();

	/* the player's spray (_cl_playerspray) and model choice (cg_heroModel)
	   as user info; CSQC_UpdateView re-sends them when the
	   cvars change mid-session */
	Client_SendLocalKeys(true);

	/* because the engine will do really bad hacks to our models otherwise. e.g. R6284 */
	cvar_set("r_fullbrightSkins", "0");

	/* ENGINE, PLS FIX */
	input_cursor_entitynumber = 0;

	/* soundDef caches */
	for (int i = -4096; i < 4096; i++) {
		string tmp = modelnameforindex(i);

		if (substring(tmp, 0, 3) == "*S:") {
			SoundDef_Precache(substring(tmp, 3, -1));
		}
	}

	/* end msg, next messages belong to engine NOT us. */
	ncLogAlways("Client game initialized.");
}

/** Called by the engine whenever video resources need to be reloaded.
This is only called when something like 'vid_reload' happens.
We also call it once upon init. The idea is that any resources that are
meant to be loaded into video-memory need to be precached within this
function. This will ensure no missing resources later.

Sub-games need to implement their own `ClientGame_RendererRestart` function
somewhere in csprogs.dat to ensure their resources are reloaded properly.
*/
void
CSQC_RendererRestarted(string rstr)
{
	InitStart();

	/* Fonts */
	Font_Load("fonts/font16.font", FONT_16);
	Font_Load("fonts/font20.font", FONT_20);
	Font_Load("fonts/groove_number.font", FONT_GROOVENUMBER);
	Font_Load("fonts/groove_text.font", FONT_GROOVETEXT);
	Font_Load("fonts/gamemessage.font", FONT_GAMEMESSAGE);
	Font_Load("fonts/console.font", FONT_CON);
	Font_Load("fonts/centerprint.font", FONT_CENTERPRINT);
	Font_Load("fonts/spectatorhud.font", FONT_SPEC);
	Font_Load("fonts/spectatorhud_hint.font", FONT_SPEC_HINT);

	shaderforname("textures/dirge/axe_trail");
	shaderforname("textures/dirge/axe_trail_view");
	shaderforname("textures/vfx/senko_weapon/trail");
	GuardImpact_Precache();
	shaderforname("textures/vfx/senko_guard/barrier");
	MeleeImpact_Precache();
	shaderforname("textures/dirge/sparkle_atlas");

	/* Particles */
	PART_DUSTMOTE = particleeffectnum("volume.dustmote");
	PART_BURNING = particleeffectnum("burn.burning");
	precache_model("models/vfx/paige_plot_armor.iqm");
	particleeffectnum("paige_plot_armor.body");
	g_guardOutlineShader = shaderforname("textures/vfx/paige_plot_armor/guard_outline");
	g_guardTintShader = shaderforname("textures/vfx/paige_plot_armor/guard_tint");
	/* The body stands in when the material is not installed: it is not in
	 * the repository, and a missing one draws as a checkerboard. */
	g_lungeTintShader = shaderforname("textures/vfx/stiletto/lunge_charge",
		"{\npolygonOffset\n{\nmap $whiteimage\nblendFunc GL_SRC_ALPHA GL_ONE\nrgbGen entity\nalphaGen entity\n}\n}\n");

	/* 2D Pics */
	precache_pic("gfx/vgui/icntlk_sv");
	precache_pic("gfx/vgui/icntlk_pl");
	precache_pic("gfx/spechud/hp_full.png");
	precache_pic("gfx/spechud/hp_low.png");
	precache_pic("gfx/spechud/hp_dead.png");

	/* View */
	Chat_Reload();
	Scores_Init();
	View_Init();
	ClientGame_RendererRestart(rstr);
	HUD_ReloadVideoResources();
	Locale_Reload();

	/* GS-Entbase */
	Fade_Reload();
	Decal_Reload();
	Sky_Update(TRUE);
	Entities_ReloadVideoResources();
	DetailTex_Reload();

	g_shellchromeshader = shaderforname("shellchrome", sprintf("{\ndeformVertexes bulge 1.25 1.25 0\n{\nmap %s\ntcMod scroll -0.1 0.1\ntcGen environment\nblendFunc add\nrgbGen entity\n}\n}", "textures/sfx/reflection.tga"));
	g_shellchromeshader_cull = shaderforname("shellchrome2", sprintf("{\ncull back\ndeformVertexes bulge 1.5 1.5 0\n{\nmap %s\ntcMod scroll -0.1 0.1\ntcGen environment\nrgbGen entity\n}\n}", "textures/sfx/reflection.tga"));

	shaderforname(g_rtEnvSphereMaterial, sprintf("{\nsurfaceParm nolightmap\n{\nmap $rt:%s\n}\n}", g_rtEnvSphereMaterial));

	InitEnd();
}


/** Always call this instead of renderscene(); !
We want you to avoid calling renderscene() directly because it misrepresents
how much time is spent rendering otherwise. The profile will group engine calls
to a single function. So call this tiny wrapper function instead so you have
a clear overview about how much time is spent in the renderer when using `profile_csqc`
when debugging in the game's console.
*/
void
CSQC_RenderScene(void)
{
	renderscene();
}

var bool autocvar_r_glsl_rtenvsphere = false;
var int autocvar_r_glsl_rtenvsphere_size = 32;

/* renders a basic envsphere 2d texture, for your metal spheres
   that bump into peoples heads or something */
void
CSQC_RenderRTEnvSphere(vector cameraOrigin, vector cameraAngle)
{
	if (autocvar_r_glsl_rtenvsphere == false) {
		return;
	}

	clearscene();

	cvar_set("r_projection", "5");
	setviewprop(VF_RT_DESTCOLOUR, g_rtEnvSphereMaterial, (float)1, [autocvar_r_glsl_rtenvsphere_size,autocvar_r_glsl_rtenvsphere_size]);
	setviewprop(VF_SIZE, [autocvar_r_glsl_rtenvsphere_size,autocvar_r_glsl_rtenvsphere_size]);
	setviewprop(VF_DRAWENGINESBAR, (float)0);
	setviewprop(VF_ORIGIN, cameraOrigin);

	setviewprop(VF_ANGLES, vectoangles(anglesToForward(cameraAngle) * -1));
	setviewprop(VF_AFOV, 90.0f);

	/* expensive as hell */
	if (autocvar(r_skipRTEnvSphereEntities, 1))
		addentities(MASK_ENGINE);

	CSQC_RenderScene();

	/* reset */
	setviewprop(VF_RT_DESTCOLOUR, "");
	cvar_set("r_projection", "0");
}

/* game/ArchHud.qc */
void ArchHud_Draw(ncPlayer pl);

/** Called on top of every 3D rendered view. This just again ensures we box
and seperate 2D plane operations from 3D ones. This is where the HUD, Chat etc.
will be drawn. They don't necessarily have to be 2D but this is just a clear
distinction from 3D world elements and overlays.
*/
void Client_UpdateCursorMode(bool always);

void
CSQC_Update2D(float w, float h, bool focus)
{
	ncPlayer cl = (ncPlayer)pSeat->m_ePlayer;
	self = cl;

	/* Menu background maps: 3D scene only â€” no HUD/chrome (title menu owns UI). */
	if (serverkeyfloat("background") == 1) {
		return;
	}

	Client_UpdateCursorMode(false);

	/* Lobby overlay: if active, draw the pre-game lobby UI on top and
	   suppress the normal HUD. Chat and prints still show through. */
	if (LobbyOverlay_ShouldDraw()) {
		LobbyOverlay_Draw();
		Chat_Draw();
		Print_Draw();
		return;
	}

	/* Online Hub top-down avatar mode: keep the 3D lounge uncluttered (no
	   combat HUD/crosshair); inside the Sparring Pit we fall through to
	   normal first-person hero HUD. */
	if (Hub_IsActive() && !Hub_IsLocalSparring()) {
		GameText_Draw();
		Chat_Draw();
		Print_Draw();
		return;
	}

	/* When the engine-native HUD is enabled it OWNS the in-game HUD lane: it
	 * replaces the game's hud.dat HUD in first-person and stays hidden while
	 * spectating (so it never stacks on top of the spectator chrome). This
	 * makes `native_hud` a clean toggle ??? no need to also flip g_showHud. */
	bool nativeHudActive = (cvar("native_hud") != 0);

	if (Util_GetMaxPlayers() > 1 && !VGUI_Active() && (Client_InIntermission() || (!cl.IsFakeSpectator() && cl.IsDead()))) {
		HUD_DrawIntermission();
		Textmenu_Draw();
		Scores_Draw();
		Chat_Draw();
		Print_Draw();
	} else if (Util_IsFocused() == true) {
		GameText_Draw();
		PointMessage_Draw();

		if (Client_InIntermission() == true) {
			HUD_DrawIntermission();
		} else {
			if (Client_IsSpectator(cl) == false) {
				if (cl.m_activeWeapon) {
					cl.m_activeWeapon.UpdateGUI();
				}

				HeroActions_PublishHud(cl);

				/* native HUD replaces the game HUD when enabled, otherwise
				 * fall back to the Nuclide hud.dat HUD. Suppressed in peaceful
				 * top-down Hub diorama mode so it only appears in 1st-person sparring. */
				if (!HubCamera_IsThirdPerson()) {
					if (nativeHudActive) {
						hud_drawnative(cl ? cl.velocity : [0.0f, 0.0f, 0.0f]);
					} else {
						HUD_Draw();
					}
					ArchHud_Draw((ncPlayer)cl);
				}
			} else {
				/* spectating: the spectator HUD owns this mode. The native HUD
				 * stays hidden here so the two never overlap. */
				HUD_DrawSpectator();
			}
		}

		Textmenu_Draw();
		Voice_DrawHUD();
		Chat_Draw();
		Print_Draw();

		/* no prints overlapping scoreboards */
		if (Client_InIntermission() || pSeat->m_iScoresVisible == TRUE) {
			Scores_Draw();
		} else {
			VGUI_Draw();
			Print_DrawCenterprint();
		}
	}
}


/* spectator inset PiP toggle, set by the showSpecInset command (cmd.qc) */
var bool autocvar_cg_specInset = false;

/** Spectator inset Picture-in-Picture.

Renders a small first-person view of the player the local spectator is
currently watching, into a bordered rect in the bottom-right corner. Toggled
by the `showSpecInset` command (cmd.qc) via the cg_specInset cvar. This is a
lightweight manual render pass (mirroring CSQC_RenderRTEnvSphere) rather than a
second ncView.UpdateView() so we don't re-run the view target's prediction
physics. Called from CSQC_UpdateView() after the main scene render and before
the 2D HUD. */
void
View_DrawSpectatorInset(void)
{
	if (autocvar_cg_specInset == false) {
		return;
	}

	/* local client must be a spectator */
	if (Client_IsSpectator((ncPlayer)pSeat->m_ePlayer) == false) {
		return;
	}

	ncSpectator spec = (ncSpectator)pSeat->m_ePlayer;

	/* if the main view is already first-person, the inset is redundant */
	if (spec.m_spectatingMode == SPECMODE_FIRSTPERSON) {
		return;
	}

	/* need a live player target to mirror in first-person */
	entity targetEnt = findfloat(world, ::entnum, spec.m_spectatingEntity);

	if (!Spectator_HasChaseTargetEntity(spec, targetEnt)) {
		return;
	}

	ncPlayer targetPlayer = (ncPlayer)targetEnt;

	/* bottom-right inset, ~quarter size, with a small margin */
	vector insetSize = [g_vidsize[0] * 0.25f, g_vidsize[1] * 0.25f];
	vector insetPos = [g_vidsize[0] - insetSize[0] - 16, g_vidsize[1] - insetSize[1] - 16];

	/* black border behind the inset */
	drawfill(insetPos - [2, 2], insetSize + [4, 4], [0.0, 0.0, 0.0], 1.0f, DRAWFLAG_NORMAL);

	clearscene();
	setproperty(VF_DRAWENGINESBAR, (float)0);
	setproperty(VF_DRAWCROSSHAIR, (float)0);
	setproperty(VF_DRAWWORLD, (float)1);
	setproperty(VF_MIN, insetPos);
	setproperty(VF_SIZE, insetSize);
	setproperty(VF_AFOV, cvar("fov"));
	setproperty(VF_VIEWENTITY, targetPlayer.entnum);
	setproperty(VF_ORIGIN, targetPlayer.GetEyePos());
	setproperty(VF_ANGLES, targetPlayer.v_angle);
	setproperty(VF_CL_VIEWANGLES, targetPlayer.v_angle);

	addentities(MASK_ENGINE);
	CSQC_RenderScene();
}

var bool autocvar_overview_generate = false;
var bool g_duelEntryPending;
var bool autocvar_overview_test = false;
var float autocvar_overview_fov = 10.0f;
var vector autocvar_overview_origin = [0,0,4096];
var vector autocvar_overview_offset = [0,0,0];
var float autocvar_overview_zoom = 1.0f;

static string g_clientSentHeroModel;
static string g_clientSentSpray;

/** Sends the local player's spray (_cl_playerspray) and model choice
   (cg_heroModel; empty: each hero's own, not _cl_playermodel, which old
   configs still hold as alice2) as user info. With forced false it only
   sends what changed since the last send, so a value set from the
   console takes effect at once instead of at the next map. */
void
Client_SendLocalKeys(bool forced)
{
	string heroModel = cvar_string("cg_heroModel");
	string spray = cvar_string("_cl_playerspray");

	if (forced || heroModel != g_clientSentHeroModel) {
		if (g_clientSentHeroModel)
			strunzone(g_clientSentHeroModel);
		g_clientSentHeroModel = strzone(heroModel);
		localcmd(sprintf("setinfo model %S\n", heroModel));
	}

	if (forced || spray != g_clientSentSpray) {
		if (g_clientSentSpray)
			strunzone(g_clientSentSpray);
		g_clientSentSpray = strzone(spray);
		Spray_InitLocalKeys();
	}
}

/* An MVD viewer owns a virtual engine spectator, not a server-side ncPlayer.
 * Keep the engine's free-camera controls and render recorded entities without
 * running a followed player's input, prediction, or gameplay HUD callbacks. */
void
CSQC_DrawDemoSeat(int seat, float w, float h)
{
	pSeat = &g_seats[seat];
	pSeatLocal = &g_seatslocal[seat];
	g_view = g_viewSeats[seat];
	pSeat->m_ePlayer = world;
	setproperty(VF_ACTIVESEAT, (float)seat);
	clearscene(); /* also initializes the native replay/free-camera refdef */
	View_CalcViewport(seat, w, h);

	vector cameraOrigin = getproperty(VF_ORIGIN);
	vector cameraAngles = getproperty(VF_ANGLES);
	/* Custom players are not native packet entities. FTE selects the target,
	 * but its native refdef does not contain that player's recorded eye pose. */
	entity target = findfloat(world, ::entnum, player_localentnum);
	if (target != world && is.Player(target)) {
		ncPlayer recordedPlayer = (ncPlayer)target;
		cameraOrigin = recordedPlayer.GetEyePos();
		cameraAngles = recordedPlayer.v_angle;
	}

	g_view.SetCameraOrigin(cameraOrigin);
	g_view.SetCameraAngle(cameraAngles);
	setproperty(VF_MIN, g_view.m_vecPosition);
	setproperty(VF_SIZE, g_view.m_vecSize);
	setproperty(VF_AFOV, cvar("fov"));
	setproperty(VF_ORIGIN, cameraOrigin);
	setproperty(VF_ANGLES, cameraAngles);
	setproperty(VF_DRAWWORLD, (float)1);
	setproperty(VF_DRAWENGINESBAR, (float)0);
	setproperty(VF_DRAWCROSSHAIR, (float)0);
	addentities(MASK_ENGINE);
	addentities(MASK_GLOWS);
	setproperty(VF_VIEWENTITY, player_localentnum);
	SkyCamera_Setup(cameraOrigin);
	CSQC_RenderScene();
	EFX_UpdateListener(g_view);
	DSP_UpdateSoundscape(g_view);
	Chat_Draw();
	Print_Draw();
	if (pSeat->m_iScoresVisible)
		Scores_Draw();
}

/** Called every single frame by the engine's renderer to construct a frame.
This is for all clients on display. So we handle splitscreen/multiple-views
in here.
*/
void
CSQC_UpdateView(float w, float h, float focus)
{
	ncPlayer cl = __NULL__;
	int s;
	vector vecViewAngles = view_angles;

	g_focus = (bool)focus;

	/* cg_heroModel / _cl_playerspray changed from the console */
	Client_SendLocalKeys(false);

	if (w == 0 || h == 0) {
		return;
	} else {
		/* First time we can effectively call VGUI
		*  because until now we don't know the video res.
		*/
		if (!g_vidsize[0] && !g_vidsize[1]) {
			g_vidsize[0] = w;
			g_vidsize[1] = h;
			ClientGame_InitDone();
			MOTD_Init();
			string initMode = strtolower(serverinfo.GetString("mode"));
			g_duelEntryPending = !isdemo() && (initMode == "duel" || initMode == "freezetag" || initMode == "archstiletto");
			if (g_duelEntryPending) {
				VGUI_MOTD_MarkDone();
			} else if (!isdemo()) {
				VGUI_AutoMOTD();
			}
			Sky_Update(true);
		}
	}

	/* While the init above may have already happened,
	   people are able to resize windows dynamically too. */
	if (w != g_vidsize[0] || h != g_vidsize[1]) {
		g_vidsize[0] = w;
		g_vidsize[1] = h;
		VGUI_Reposition();
	}

	/* these have to be checked every frame */
	VGUI_HostMenu_Publish();
	Fog_Update();
	Sky_Update(false);
	Music_DuelWarmupUpdate(serverinfo.GetString("mode"), ArenaViewInfo_String("arena_state"));
	Music_MatchUpdate(serverinfo.GetString("mode"), ArenaViewInfo_String("arena_state"),
		ArenaViewInfo_Integer("arena_music"), ArenaViewInfo_Integer("arch_boss"));
	cvar_set("_background", serverkey("background"));

	/* ensure background maps do not get paused */
	if (serverkeyfloat("background") == 1)
		setpause(FALSE);


	/* bounds sanity check */
	if (numclientseats > g_seats.length) {
		numclientseats = g_seats.length;
	}
	/* Single-seat HUD data also travels in inactive arena snapshots. */
	if (isdemo() || numclientseats != 1.0f) {
		WebCoreArenaUI_Clear();
	} else {
		WebCoreArenaUI_Publish();
	}

	/* Duel enters its selector directly. Wait for replicated arena/player
	 * state (including per-player Parallel Play state), then open only once.
	 * Joining an already-running round must not steal gameplay input. */
	if (g_duelEntryPending && STRING_SET(ArenaInfo_String("arena_state"))) {
		if (STRING_SET(getplayerkeyvalue(player_localnum, "*arena_state"))) {
			g_duelEntryPending = false;
			if (getplayerkeyfloat(player_localnum, "*arena_state") != 3) {
				localcmd("showTeamSelectionMenu\n");
			}
		}
	}

	/* null our globals */
	for (s = g_seats.length; s-- > numclientseats;) {
		pSeat = &g_seats[s];
		pSeatLocal = &g_seatslocal[s];
		g_view = g_viewSeats[0];
		pSeat->m_ePlayer = world;
	}

	/* this is running whenever we're doing 'buildcubemaps' */
	if (isdemo() == 2) {
		for (s = 0; s < numclientseats; s++)
			CSQC_DrawDemoSeat(s, w, h);
	} else if (autocvar_overview_test == true) {
		float totalWidth = 4096.0f;
		float radFromFov = autocvar_overview_fov * (MATH_PI / 180.0f);
		float newDistance = (totalWidth / 2.0f) / tan(radFromFov / 2.0f);
		float zoomLevel = (4096 / world.size[0]);
		vector worldCenter = -autocvar_overview_offset;
		vector overviewOffset = [worldCenter[0], worldCenter[1], newDistance];

		cvar_set("overview_newoffset", vtos(worldCenter));

		setproperty(VF_DRAWENGINESBAR, (float)0);
		setproperty(VF_DRAWCROSSHAIR, (float)0);
		setproperty(VF_DRAWWORLD, (float)1);
		setproperty(VF_MIN, [0,0]);
		setproperty(VF_VIEWENTITY, player_localentnum);
		setproperty(VF_ORIGIN, overviewOffset);
		setproperty(VF_ANGLES, [90,0,0]);
		setproperty(VF_CL_VIEWANGLES, [90,0,0]);
		setproperty(VF_SIZE_X, 1024);
		setproperty(VF_SIZE_Y, 768);
		setproperty(VF_AFOV, autocvar_overview_fov * (1.0/autocvar_overview_zoom));
		CSQC_RenderScene();
	} else if (g_iCubeProcess == TRUE) {
		setproperty(VF_DRAWENGINESBAR, (float)0);
		setproperty(VF_DRAWCROSSHAIR, (float)0);
		setproperty(VF_DRAWWORLD, (float)1);
		setproperty(VF_MIN, [0,0]);
		setproperty(VF_VIEWENTITY, player_localentnum);
		setproperty(VF_ORIGIN, g_vecCubePos);
		setproperty(VF_ANGLES, vecViewAngles);
		setproperty(VF_CL_VIEWANGLES, vecViewAngles);
		setproperty(VF_SIZE_X, g_dCubeSize);
		setproperty(VF_SIZE_Y, g_dCubeSize);
		setproperty(VF_AFOV, 90.0f);
		CSQC_RenderScene();
	} else {
		/* now render each player seat */
		for (s = numclientseats; s-- > 0;) {
			pSeat = &g_seats[s];
			pSeatLocal = &g_seatslocal[s];
			g_view = g_viewSeats[s];

			/* Select the seat before resolving its input owner. FTE redirects
			 * player_localentnum to a native chase target; predicting that entity
			 * would apply this spectator's commands to a remote snapshot. */
			setproperty(VF_ACTIVESEAT, (float)s);
			pSeat->m_ePlayer = findfloat(world, ::entnum, player_localnum + 1);

            if (pSeat->m_ePlayer == world)
                continue;

            cl = (ncPlayer)pSeat->m_ePlayer;
			/* set up our single/split viewport */
			View_CalcViewport(s, w, h);

			/* our view target ourselves, if we're alive... */
			g_view.SetViewTarget((ncEntity)pSeat->m_ePlayer);

			if (Client_IsSpectator(cl))
				g_view.SetViewMode(VIEWMODE_SPECTATING);
			else if (HubCamera_IsThirdPerson())
				g_view.SetViewMode(VIEWMODE_THIRDPERSON);
			else
				g_view.SetViewMode(VIEWMODE_FPS);

			/* ugly hack to force-cache dlight shader */
			if (g_dlight_cached == false) {
				g_dlight_cached = true;
				dynamiclight_add(g_view.GetCameraOrigin(), 2048.0f, [0.1,0.1,0.1]);
			}
			
			CSQC_RenderRTEnvSphere(g_view.GetCameraOrigin(), g_view.GetCameraAngle());

			g_view.UpdateView();

			/* spectator Picture-in-Picture: extra 3D pass before the 2D HUD */
			View_DrawSpectatorInset();

			/* 2D calls happen here, after rendering is done */
			CSQC_Update2D(w, h, focus);

			if (autocvar(r_showRTEnvSphere, 0))
				draw.Pic([16,16], g_rtEnvSphereMaterial, [64, 64], [1,1,1], 1.0f, DRAWFLAG_NORMAL);

			Commandmenu_Draw();

			EFX_UpdateListener(g_view);
			DSP_UpdateSoundscape(g_view);
			clframetime = 0.0f;
			frametime = 0.0f;
		}
	}

	/* make sure we're not running these on invalid seats post frame */
	pSeat = __NULL__;
	pSeatLocal = __NULL__;

	/* g_vguiWidgetCount is current now that the 2D pass has drawn */
	Client_UpdateCursorMode(false);

	g_modelSpinAngle = time * autocvar_cg_modelSpinSpeed;
	g_modelSpinRoll = sin(time * autocvar_cg_modelSpinRollSpeed);
	g_modelSpinPitch = sin(time * autocvar_cg_modelSpinPitchSpeed);
	g_modelSpinRoll *= autocvar_cg_modelSpinRoll;
	g_modelSpinPitch *= autocvar_cg_modelSpinPitch;
	g_modelBobHeight = sin(time * autocvar_cg_modelBobHeightSpeed);
	g_modelBobHeight *= autocvar_cg_modelBobHeight;
}

/** Called every time an input event (keys pressed, mouse moved etc.) happens.
When this returns FALSE, the engine is free to interpret the input event as it
wishes. If it returns TRUE the engine is not set on ignoring it.
*/
/** Show the mouse cursor while a VGUI window or the lobby overlay is up,
and hide it again once none are. Called every frame as well as on input: a
window the server opens (the team or hero page) must have the cursor, and
the mouse grab let go, before the first key reaches it. `always` sets it
every time (input events); otherwise only when it changes. */
void
Client_UpdateCursorMode(bool always)
{
	static float lastWant = -1;
	float want = (g_vguiWidgetCount || LobbyOverlay_WantsCursor()) ? 1 : 0;

	if (always == false && want == lastWant) {
		return;
	}

	lastWant = want;
	setcursormode(want ? TRUE : FALSE, "gfx/cursor", [0,0,0], 1.0f);
}

float
CSQC_InputEvent(float fEventType, float fKey, float fCharacter, float fDeviceID)
{
	CSQC_UpdateSeat();

	switch (fEventType) {
	case IE_KEYDOWN:
		break;
	case IE_KEYUP:
		break;
	case IE_MOUSEABS:
		g_vecMousePos[0] = fKey;
		g_vecMousePos[1] = fCharacter;
		break;
	case IE_MOUSEDELTA:
		g_vecMousePos[0] += fKey;
		g_vecMousePos[1] += fCharacter;
		break;
	case IE_JOYAXIS:
		if (HubCamera_InputEvent(fEventType, fKey, fCharacter))
			return (true);
		/* let the engine apply stick axes to movement/look (joyadvaxis*);
		   returning true here zeroes every controller axis */
		return (false);
	default:
		return (true);
	}

	pSeat->m_bInterfaceFocused = false;

	for (entity e = world; (e = find(e, ::classname, "ncInteractiveSurface"));) {
		vector vecPos = pSeat->m_ePlayer.origin + pSeat->m_ePlayer.view_ofs;
		ncInteractiveSurface surf = (ncInteractiveSurface) e;

		if (surf.FocusCheck(vecPos, view_angles)) {
			pSeat->m_bInterfaceFocused = true;
			surf.Input(fEventType, fKey, fCharacter, fDeviceID);
			break;
		}
	}

	//g_vecMousePos = getmousepos();

	/* the message of the day and the host/vote window take keys and pad
	   buttons first (VGUI itself only knows the mouse); Escape closes them
	   instead of opening the pause page over them */
	if (fEventType == IE_KEYDOWN) {
		if (VGUI_MOTD_KeyDown(fKey) || VGUI_Admin_KeyDown(fKey)) {
			return (true);
		}
	}

	bool vgui_pressed;
	vgui_pressed = Commandmenu_Input(fEventType, fKey, fCharacter, fDeviceID);

	if (!vgui_pressed) {
		vgui_pressed = VGUI_Input(fEventType, fKey, fCharacter, fDeviceID);
	}

	/* the pre-game lobby overlay takes clicks and its confirm keys */
	if (!vgui_pressed) {
		vgui_pressed = LobbyOverlay_InputEvent(fEventType, fKey);
	}

	/* Online Hub avatar controls (Q/E orbit, F interact, Tab quick menu) */
	if (!vgui_pressed) {
		vgui_pressed = HubCamera_InputEvent(fEventType, fKey, fCharacter);
	}

	/* VGUI windows and the lobby overlay need a cursor; with it the
	   engine also reports absolute mouse positions (IE_MOUSEABS) */
	Client_UpdateCursorMode(true);

	/* Deadlock's spectator controls: the wheel zooms between the player's own
	 * view and the chase camera, C toggles the free camera. A controller has
	 * its bumpers and X for that. */
	if (!vgui_pressed && fEventType == IE_KEYDOWN
		&& Client_LocalUsesSpectatorControls()) {
		if (fKey == K_MWHEELUP || fKey == K_GP_RSHOULDER) {
			Spectator_Zoom(-1);
			return true;
		} else if (fKey == K_MWHEELDOWN || fKey == K_GP_LSHOULDER) {
			Spectator_Zoom(1);
			return true;
		} else if (fKey == SPEC_KEY_FREECAM || fKey == K_GP_X) {
			pSeat->m_flSpecImpulse = IMPULSE_SPEC_FREE + pSeat->m_iSpecDolly;
			return true;
		}
	}

	return (vgui_pressed);
}

/** Intercepts and controls what input globals are being sent to the server.
This is where you have the chance to suppress analog and digital movement/action values.
Prediction will also avoid them.
*/
void
CSQC_Input_Frame(void)
{
	entity me;

	/* Leave native replay camera commands intact; never predict a demo target. */
	if (isdemo() == 2)
		return;

	if (Util_IsPaused()) {
		return;
	}

	CSQC_UpdateSeat();
	me = pSeat->m_ePlayer;

	if (is.Player(me)) {
		ncPlayer pl = (ncPlayer)me;

		pl.SharedInputFrame();
		float delayInputs = HUD_ClientInputFrame(input_buttons);

		if (delayInputs > 0.0f) {
			pSeat->m_flInputBlockTime = time + delayInputs;
		}

		if (pSeat->m_weaponRef != pl.m_activeWeapon) {
			pSeat->m_weaponRef = pl.m_activeWeapon;

			if (pl.m_activeWeapon) {
				pl.m_activeWeapon.owner = pl;
				pl.m_activeWeapon._SwitchedToCallback();
			}
		}

		pl.SortWeaponChain();

		g_clientInitialized = true;
		pl.ClientInputFrame();

		if (pSeat->m_flInputBlockTime > time && !pl.IsFakeSpectator()) {
			input_buttons &= ~INPUT_PRIMARY;
			input_buttons &= ~INPUT_SECONDARY;
			input_buttons &= ~INPUT_STILETTO_DASH;
			pSeat->m_iInputAttack2 = false;
			pSeat->m_iInputStilettoDash = false;
			return;
		}
	} else if (me != world && me.classname == "spectator") {
		ncSpectator spec = (ncSpectator)me;

		spec.SharedInputFrame();
		spec.ClientInputFrame();
	}

	if (Client_LocalUsesSpectatorControls()) {
		/* Stiletto binds the right mouse button and the left trigger to
		 * the hero tool: for a spectator that is "previous player" */
		if (pSeat->m_iInputHeroTool || pSeat->m_iInputAttack2) {
			input_buttons |= INPUT_SECONDARY;
		}

		/* relay camera changes via impulse (handled server-side) */
		if (pSeat->m_flSpecImpulse) {
			input_impulse = pSeat->m_flSpecImpulse;
			pSeat->m_flSpecImpulse = 0;
		}
	}

	/* lobby overlay: check for button clicks (ready, start game) */
	LobbyOverlay_InputFrame();

	/* Online Hub camera-relative movement & sparring attack dispatch */
	HubCamera_InputFrame();
}

/** Handles every SVC_CGAMEPACKET that the engine passes onto us that the server sent.
To maintain protocol compatibility, SVC_CGAMEPACKET is the only user controlled event.
You cannot intercept networked events here.
*/
void
CSQC_Parse_Event(void)
{
	/* always 0, unless it was sent with a MULTICAST_ONE or MULTICAST_ONE_R to p2+ */
	CSQC_UpdateSeat();

	float fHeader = readbyte();

	int ret = ClientGame_EventParse(fHeader);
	if (ret == 1) {
		return;
	}

	Event_Parse(fHeader);
}

/** Console commands not protected by the engine get handled here.
If we return FALSE this means the engine needs to handle
the command itself which can result in a 'unrecognized command' message in console.

The server-side equivalent is `ConsoleCmd` (src/server/entry.qc)
*/
float
CSQC_ConsoleCommand(string sCMD)
{
	/* the engine will hide the p1 etc commands... which is fun... */
	CSQC_UpdateSeat();

	tokenize(sCMD);

	/* give us a chance to override commands */
	return (ClientGame_ConsoleCommand()) ? true : Cmd_Parse(sCMD);
}


/** Prints to console and heads up display are handled here.

There are 4 different types currently:
PRINT_LOW = low on the screen.
PRINT_MEDIUM = medium level on the screen.
PRINT_HIGH  = top level on the screen
PRINT_CHAT = chat message

Currently, everything but chat gets piped into a single printbuffer,
similar to NetQuake.

FIXME: We'd like to expose this further to modification.
*/
void
CSQC_Parse_Print(string sMessage, float fLevel)
{
	CSQC_UpdateSeat();

	/* chat goes through here */
	if (fLevel == PRINT_CHAT) {
		Chat_Parse(sMessage);
		return;
	}

	/* the rest goes into our print buffer */
	if (pSeat->m_iPrintLines < 4) {
		pSeat->m_strPrintBuffer[pSeat->m_iPrintLines + 1] = sMessage;
		pSeat->m_iPrintLines++;
	} else {
		for (int i = 0; i < 4; i++) {
			pSeat->m_strPrintBuffer[i] = pSeat->m_strPrintBuffer[i + 1];
		}
		pSeat->m_strPrintBuffer[4] = sMessage;
	}

	pSeat->m_flPrintTime = time + CHAT_TIME;

	/* log to console */
	localcmd(sprintf("echo \"%s\"\n", sMessage));
}

/** Catches every centerprint call and allows us to tinker with it.

Instead of the old flat orange centerprint buffer, route every centerprint
through the GoldSrc-style HUD message system (the same path game_text /
env_message / titles.txt use). They then share GoldSrc HudMessage behaviour:
fade-in/out, colour and screen positioning, drawn by GameText_Draw(). Channel 0
overwrites in place (HL game_text / Quake centerprint) â€” a new message restarts
timing immediately. A message whose text matches a titles.txt entry inherits
that entry's styling; a plain string falls back to the defaults in
GameMessage_Setup() (centred, lower third, 0.5s fade in/out, 2s hold).
*/
float
CSQC_Parse_CenterPrint(string sMessage)
{
	CSQC_UpdateSeat();

	GameMessage_Setup(sMessage, 0);
	return (1);
}

/** Called when an entity is being networked from the server game.
ClientGame_EntityUpdate allows the sub-games to do game specific
overrides. If that returns FALSE Nuclide will attempt to handle it here.
If neither handles it we'll get a protocol error which will disconnect the client.
*/
void
CSQC_Ent_Update(float new)
{
	float t;
	t = readbyte();

	/* client didn't override anything */
	if (ClientGame_EntityUpdate(t, new)) {
		return;
	}

	Entity_EntityUpdate(t, new);
}

/** Called by the engine when the map has fully initialized.

Within this function we can make some safe assumptions about
the world, its format and get start loading the entity lump
ourselves if need be.
*/
void
CSQC_WorldLoaded(void)
{
	InitStart();

	//DetailTex_Init();

#if 1
	string strTokenized;
	getentitytoken(0);

	while (1) {
		strTokenized = getentitytoken();
		if (strTokenized == "") {
			break;
		}
		if (strTokenized != "{") {
			ncWarning("Bad entity data");
			break;
		}
		if (!Entities_ParseLump()) {
			ncWarning("Bad entity data");
			break;
		}
	}
#endif

	g_client_world_loaded = true;

	/* wad files will most likely have loaded now */
	DecalGroups_Precache();

	InitEnd();
}

/** Called when a server tells us an active entity gets removed.

In this function 'self' refers to the entity that's scheduled for removal.
We manually call remove(); on it at the end. We get the chance to
remove the playback of sounds, skeletal objects and so on.
*/
void
CSQC_Ent_Remove(void)
{
	/* This edict can be reused by an arriving weapon after an arena switch. */
	if (self == g_pmoveVars)
		g_pmoveVars = __NULL__;

	if (self.identity) {
		ncEntity me = (ncEntity)self;
		me.removed = 1; /* mark this as cleanly removed */

		/* we don't want to call Destroy, as that's delayed by a frame...
		   so we need to call this ourselves */
		if (me.OnRemoveEntity)
			me.OnRemoveEntity();

		/* frees one slot the engine won't free for us */
		if (me.skeletonindex)
			skel_delete(me.skeletonindex);

		/* we're done, remove it once and for all */
		remove(self);
	} else {
		remove(self);
	}
}

/** The last function that the engine will ever call onto this csprogs.

You want to close file handles and possible free memory here, as
that is the last thing that will be called.
*/
void
CSQC_Shutdown(void)
{
	Music_DuelWarmupStop();
	Music_MatchStop();
	/* Render callbacks stop before this on disconnect; release any WebCore selector
	 * before its engine-owned input/menu state can outlive CSQC. */
	WebCoreArenaUI_Clear();
	InitPrint("Shutting Client Game");
	Decal_Shutdown();
	Sentences_Shutdown();
	Titles_Shutdown();
	SoundDef_Shutdown();
	PropData_Shutdown();
	ncLog("Client game shutdown.");

	/* ENGINE, PLS FIX */
	input_cursor_entitynumber = 0;
}
