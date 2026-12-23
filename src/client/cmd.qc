/*
 * Copyright (c) 2016-2024 Vera Visions LLC.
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

float(vector org, float radius, vector lightcolours, optional float style, optional string cubemapname, optional float pflags) dynamiclight_spawnstatic2 = #0:dynamiclight_spawnstatic;

void Commandmenu_Open(void);
void Commandmenu_Close(void);

static void
CMD_listheroes(void)
{
	int teamNum = 1;
	int total;
	int i;

	if (pSeat && pSeat->m_ePlayer) {
		int wishTeam = userinfo.GetInteger(pSeat->m_ePlayer, "*team");

		if (wishTeam > 0i && teams.TotalClasses(wishTeam) > 0i) {
			teamNum = wishTeam;
		}
	}

	total = teams.TotalClasses(teamNum);
	print("Available heroes:\n");
	for (i = 0; i < total; i++) {
		print(sprintf("  %s\n", teams.ClassForIndex(teamNum, i)));
	}
	print("Usage: changehero <name>   e.g. changehero juliet\n");
}

static void
CMD_selecthero(void)
{
	string heroArg = argv(1);

	if (!STRING_SET(heroArg)) {
		print("Usage: changehero <hero>   e.g. changehero juliet\n");
		print("       listheroes\n");
		return;
	}

	localcmd(sprintf("cmd %s %s\n", argv(0), heroArg));
	VGUI_HideClassSelectionMenu();
}

static void
CMD_testLight(void)
{
	float p;
	string cubeTexture = argv(1);

	if (STRING_SET(cubeTexture)) {
		p = dynamiclight_spawnstatic2(g_view.GetCameraOrigin(), 512, [1,1,1], 0, cubeTexture);
		dynamiclight_set(p, LFIELD_ANGLES, g_view.GetCameraAngle());
		dynamiclight_set(p, LFIELD_FLAGS, LFLAG_NORMALMODE | LFLAG_REALTIMEMODE | LFLAG_SHADOWMAP);
		dynamiclight_set(p, LFIELD_STYLE, 64);
	} else {
		p = dynamiclight_spawnstatic2(g_view.GetCameraOrigin(), 512, [1,1,1], 0);
		dynamiclight_set(p, LFIELD_STYLE, 2);
	}


}

static void
CMD_testSpotLight(void)
{
	float p;
	string cubeTexture = argv(1);

	if (STRING_SET(cubeTexture)) {
		point_spotlight spot = spawn(point_spotlight);
		spot.SetOrigin(g_view.GetCameraOrigin());
		spot.SetAngles(g_view.GetCameraAngle());
		spot.m_iState = 1;
		spot.SetBeamLength(500.0f);
		spot.SetBeamWidth(256.0f);
		spot.SetRenderColor([255,255,255]);
		spot.SetGlowMaterial("textures/sfx/spot_flare");
		spot.SetBeamMaterial("textures/sfx/spot_cone");
		spot.drawmask = MASK_ENGINE;
		spot.m_nuclideFlags |= VFL_VIDREMOVE;
		spot.SetLightStyle(64);

		env_glow glow = spawn(env_glow);
		glow.SetOrigin(g_view.GetCameraOrigin());
		glow.SetAngles(g_view.GetCameraAngle());
		glow.m_strMaterial = "textures/sfx/flare1";
		glow.drawmask = MASK_ENGINE;
		glow.SetRenderMode(RM_GLOW);
		glow.ReloadVideoResources();
		glow.m_nuclideFlags |= VFL_VIDREMOVE;
	} else {
		p = dynamiclight_spawnstatic2(g_view.GetCameraOrigin(), 512, [1,1,1], 0);
		dynamiclight_set(p, LFIELD_STYLE, 2);
	}


}

static void
CMD_testPointLight(void)
{
	makevectors(g_view.GetCameraAngle());
	traceline(g_view.GetCameraOrigin(), g_view.GetCameraOrigin() + (v_forward * 4096.0f), MOVE_NORMAL, pSeat->m_ePlayer);
	dynamiclight_spawnstatic2(trace_endpos + (v_forward * -16.0f), 1024, [1,1,1]);
}

static void
CMD_dev_modeltest(void)
{
	string modelName = argv(1);

	if (STRING_SET(modelName)) {
		entity mt = spawn();
		mt.drawmask = MASK_ENGINE;
		setmodel(mt, argv(1));
		setsize(mt, [0,0,0], [0,0,0]);
		setorigin(mt, g_view.GetCameraOrigin());
		mt.angles = g_view.GetCameraAngle();
		mt.angles[0] = mt.angles[2] = 0;
	}
}

static void
CMD_Reverb(void)
{
	string presetName = argv(1);

	if (!STRING_SET(presetName) || presetName == "help") {
		print("usage: reverb <preset|off|list>\n");
		print("Temporarily overrides map reverb. Requires OpenAL and s_al_use_reverb 1.\n");
		return;
	}

	if (presetName == "list") {
		print("EFX presets: abandoned alley arena auditorium bathroom carpetedhallway cave chapel city citystreets concerthall default dizzy drugged dustyroom forest hallway hangar library livingroom mountains museum paddedcell parkinglot plain psychotic quarry room sewerpipe smallwaterroom stonecorridor stoneroom subway underpass underwater\n");
		return;
	}

	if (presetName == "off" || presetName == "map") {
		EFX_ClearConsolePreset();
		print("Reverb override disabled; s_reverb_global (or map soundscape) restored.\n");
		return;
	}

	if (EFX_SetConsolePreset(presetName)) {
		printf("Reverb override: %S\n", presetName);
	} else {
		printf("Unknown reverb preset: %S (try 'reverb list')\n", presetName);
	}
}

static void
CMD_SetThirdPerson(float enabled)
{
	cvar_set("pm_thirdPerson", enabled ? "1" : "0");
	localcmd(sprintf("seta pm_thirdPerson %i\n", enabled != 0 ? 1i : 0i));
	print(enabled ? "Thirdperson enabled.\n" : "Thirdperson disabled.\n");
}

static void
CMD_thirdperson(void)
{
	float enabled;

	if (STRING_SET(argv(1))) {
		enabled = stof(argv(1)) != 0;
	} else {
		enabled = cvar("pm_thirdPerson") == 0;
	}
	CMD_SetThirdPerson(enabled);
}

static void
CMD_firstperson(void)
{
	CMD_SetThirdPerson(0);
}

static void
CMD_dev_sunpos(void)
{
	vector sunpos, sunang;
	vector lepos, leang;

	makevectors(g_view.GetCameraAngle());
	sunpos = v_forward * -1;
	sunang = vectoangles(sunpos);

	makevectors(g_view.GetCameraAngle());
	lepos = v_forward * -1;
	leang = vectoangles(lepos);
	leang[1] -= 180;
	leang[0] *= -1;

	localcmd(sprintf("r_shadows_throwdirection %v\n", sunpos));
	print(sprintf("env_sun: pitch: %d; angle: %d\n", -sunang[0], sunang[1]));
	print(sprintf("light_environment: sunangle: %d; pitch: %d\n", leang[1], leang[0]));
}

static void
CMD_dev_measure(void)
{
	static vector measurepos;

	if (lengthSquared(measurepos) > 0.0f) {
		measurepos = g_view.GetCameraOrigin();
		CSQC_Parse_CenterPrint(sprintf( "First marker set at\n%v", measurepos));
	} else {
		CSQC_Parse_CenterPrint(sprintf("Distance: %d\n", vlen(measurepos - g_view.GetCameraOrigin())));
		measurepos = [0,0,0];
	}
}

static void
CMD_vote(void)
{
	if (argv(1) == "yes") {
		sendevent("VoteY", "");
	} else if (argv(1) == "no") {
		sendevent("VoteN", "");
	}
}

static void
CMD_getpos(void)
{
	printf("setpos %v;setang -%v\n", g_view.GetCameraOrigin(), g_view.GetCameraAngle());
}

static void
CMD_setang(void)
{
    g_view.SetCameraAngle(stov(argv(1)));
    g_view.SetClientAngle(stov(argv(1)));
}

static void
CMD_titles_test(void)
{
	GameMessage_Setup(argv(1), 0);
}

static void
CMD_way_menu(void)
{
	Way_Autoload();
	Textmenu_Call("WAY_MENU");
}

static void
CMD_view_geomtest(void)
{
	printf("geomset %s %s\n", argv(1), argv(2));
	//Weapons_SetGeomset(sprintf("geomset %s %s\n", argv(1), argv(2)));
}

static void
CMD_player_geomtest(void)
{
	setcustomskin(pSeat->m_ePlayer, "", sprintf("geomset %s %s\n", argv(1), argv(2)));
}

void
CMD_Cleardecals(void)
{
	for (entity e = world; (e = find(e, ::classname, "tempdecal"));) {
		ncDecal dcl = (ncDecal)e;
		dcl.m_strShader = "";
	}
}

/* Wishlist: list size and potential vmem usage */
static void
CMD_ListModels(void)
{
	string tmp;
	int i = 0i;
	int actual_count = 0i;

	for (i = -4096; i < 4096; i++) {
		tmp = modelnameforindex(i);

		if (strlen(tmp) > 1) {
			printf("%i %s\n", i, tmp);
			actual_count++;
		}
	}

	printf("\t%i total models loaded\n", actual_count);
}

/* Wishlist: list size and samplerate/bitdepth */
static void
CMD_ListSounds(void)
{
	string tmp;
	int i = 0i;
	int actual_count = 0i;
	float length;
	float total_length = 0.0f;

	for (i = 0; i < 4096; i++) {
		tmp = soundnameforindex(i);
		length = soundlength(tmp);

		if (strlen(tmp) > 1) {
			printf("%i %s (%f seconds)\n", i, tmp, length);
			actual_count++;
			total_length += length;
		}
	}
	printf("\t%i total samples loaded\n", actual_count);
	printf("\t%f seconds worth of samples\n", total_length);
}

static void
CMD_ListParticles(void)
{
	string tmp;
	int i = 0i;
	int actual_count = 0i;

	for (i = -4096; i < 4096; i++) {
		tmp = particleeffectquery(i, 0);

		if (strlen(tmp) > 1) {
			printf("%i %s\n", i, tmp);
			actual_count++;
		}
	}
	printf("\t%i total particles loaded\n", actual_count);
}

static void
CMD_ListTitles(void)
{
	int i = 0i;

	for (i = 0; i < g_titles_count; i++) {
		printf("%s, (x: %d, y: %d)\n", 
			g_titles[i].m_strName, g_titles[i].m_flPosX, g_titles[i].m_flPosY);
		printf("\teffect: %i, fade-in: %f, fade-out: %f\n", 
			g_titles[i].m_iEffect, g_titles[i].m_flFadeIn, g_titles[i].m_flFadeOut);
		printf("\thold-time: %f, fx-time: %f\n", 
			g_titles[i].m_flHoldTime, g_titles[i].m_flFXTime);
		printf("\tcolor 1: %v, color 2: %v\n", 
			g_titles[i].m_vecColor1, g_titles[i].m_vecColor2);
	}
	printf("\t%i total titles loaded\n", g_titles_count);
}

static void
CMD_ListModelFramegroups(void)
{
	string modelName = argv(1);
	float modelIndex = getmodelindex(modelName);
	string temp = "";

	printf("// model: %S\n", modelName);

	print("typedef enum {\n");
	for (int i = 0; i < modelframecount(modelIndex); i++) {
		temp = frametoname(modelIndex, i);
		printf("\t%s = %i,\n", strtoupper(temp), i);
	}
	print("} framegroups_e;\n");
}

void
ncWeapon_SelectWeapon(ncWeapon nextWeapon)
{
	if (!nextWeapon) {
		pSeat->m_iHUDWeaponSelected = 0i;
		return;
	}

	/* this gets passed in ncPlayer::ClientInputFrame() to the server */
	pSeat->m_iHUDWeaponSelected = nextWeapon.GetSharedID();
	pSeat->m_flHUDWeaponSelectTime = time + 0.5f;
}

/* every mixed-case command Cmd_Parse knows, for Util_CommandName */
#define CMD_MIXEDCASE_NAMES "kickBot showClassSelectionMenu showHeroSelectionMenu showTeamSelectionMenu showMOTD showModelSpawner showPlayerList showObservers showSpecInset showServerInfo showEditor showSunEditor killAllBots killClass killMovables listAmmo listBotProfiles listClientEntityDef listClientSoundDef listEntityData listEntityDef listEntitiesByClass listEntitySpawnData listFramegroups listInventory listMapTweaks listModels listParticles listServerEntityDef listServerSoundDef listEntitiesByTarget listSounds listTargets listTitles ragdollCreate traceMaterial addBot kickAllBots resetAllBotsGoals respawnEntities spawnDef teleportToClass nodeAdd nodeDel nodeFlags nodeLink nodeRadius nodeOffset nodeUnlink clearDecals testLight testPointLight giveInventoryItem removeInventoryItem removeAllInventoryItems joinTeam addChatLine reloadClientLocale listUserInfo"

bool
Cmd_Parse(string sCMD)
{
	ncClient localPlayer = (ncClient)pSeat->m_ePlayer;
	if (isdemo() == 2) {
		/* Wheel binds normally dispatch weapon methods on the local player.
		 * Replays have none; choose a recorded player through native tracking. */
		if (argv(0) == "weapnext" || argv(0) == "weapprev") {
			int direction = argv(0) == "weapnext" ? 1 : -1;
			int slots = (int)serverkeyfloat("sv_playerslots");
			int current = (int)player_localentnum - 1;
			if (slots <= 0) slots = 32;
			for (int step = 1; step <= slots; step++) {
				int slot = current + direction * step;
				while (slot < 0) slot += slots;
				while (slot >= slots) slot -= slots;
				if (STRING_SET(getplayerkeyvalue(slot, "name"))
					&& !getplayerkeyfloat(slot, "*spectator")) {
					localcmd(sprintf("track %g\n", getplayerkeyfloat(slot, "userid")));
					break;
				}
			}
			return true;
		}
		if (argv(0) == "weaplast" || argv(0) == "selecthero" || argv(0) == "changehero")
			return true;
		/* Let FTE handle movement/attack/jump for its spectator camera. */
		if ((substring(argv(0), 0, 1) == "+" || substring(argv(0), 0, 1) == "-")
			&& argv(0) != "+showscores" && argv(0) != "-showscores")
			return false;
	}
	/* typed in any case ("addbot") the engine still calls us; match the
	   registered spelling (see Util_CommandName) */
	switch (Util_CommandName(argv(0), CMD_MIXEDCASE_NAMES)) {

	case "slot1":
		Textmenu_Input(0);
		break;
	case "slot2":
		Textmenu_Input(1);
		break;
	case "slot3":
		Textmenu_Input(2);
		break;
	case "slot4":
		Textmenu_Input(3);
		break;
	case "slot5":
		Textmenu_Input(4);
		break;
	case "slot6":
		Textmenu_Input(5);
		break;
	case "slot7":
		Textmenu_Input(6);
		break;
	case "slot8":
		Textmenu_Input(7);
		break;
	case "slot9":
		Textmenu_Input(8);
		break;
	case "slot10":
		Textmenu_Input(9);
		break;

	case "listFramegroups":
		CMD_ListModelFramegroups();
		break;
	case "listTitles":
		CMD_ListTitles();
		break;
	case "listModels":
		CMD_ListModels();
		break;
	case "listSounds":
		CMD_ListSounds();
		break;
	case "listParticles":
		CMD_ListParticles();
		break;
	case "listClientSoundDef":
		SoundDef_DebugList();
		break;
	case "listServerSoundDef":
		localcmd("sv listSoundDef\n");
		break;
	case "clearDecals":
		CMD_Cleardecals();
		break;
	case "testLight":
		CMD_testLight();
		break;
	case "testPointLight":
		CMD_testPointLight();
		break;
	case "dev_modeltest":
		CMD_dev_modeltest();
		break;
	case "reverb":
		CMD_Reverb();
		break;
	case "thirdperson":
		CMD_thirdperson();
		break;
	case "firstperson":
		CMD_firstperson();
		break;
	case "dev_sunpos":
		CMD_dev_sunpos();
		break;
	case "dev_measure":
		CMD_dev_measure();
		break;
	case "vote":
		CMD_vote();
		break;
	case "getpos":
		CMD_getpos();
		break;
	case "setang":
		CMD_setang();
		break;
	case "callvote":
		sendevent("CallVote", "s", substring(sCMD, 9, strlen(sCMD)-9));
		break;
	case "+zoomin":
		pSeat->m_iZoomed = true;
		break;
	case "-zoomin":
		pSeat->m_iZoomed = false;
		break;
	case "buildcubemaps":
		CMap_Build();
		break;
	case "titles_test":
		CMD_titles_test();
		break;
	case "+attack2":
		pSeat->m_iInputAttack2 = true;
		break;
	case "-attack2":
		pSeat->m_iInputAttack2 = false;
		break;
	case "+stiletto_grapple":
		/* Legacy alias: same held bit + reliable cmd as +hero_tool. */
		pSeat->m_iInputHeroTool = true;
		pSeat->m_iInputStilettoGrapple = true;
		localcmd("cmd nuclide_abi_grapple 1\n");
		break;
	case "-stiletto_grapple":
		pSeat->m_iInputHeroTool = false;
		pSeat->m_iInputStilettoGrapple = false;
		localcmd("cmd nuclide_abi_grapple 0\n");
		break;
	case "+hero_tool":
		pSeat->m_iInputHeroTool = true;
		/* Reliable press: button 11 packing is also live for prediction/hold
		 * state; cmd keeps server fire working during the migration. */
		localcmd("cmd nuclide_abi_grapple 1\n");
		break;
	case "-hero_tool":
		pSeat->m_iInputHeroTool = false;
		localcmd("cmd nuclide_abi_grapple 0\n");
		break;
	case "+hero_melee":
		pSeat->m_iInputHeroMelee = true;
		localcmd("cmd hero_melee 1\n");
		break;
	case "-hero_melee":
		pSeat->m_iInputHeroMelee = false;
		localcmd("cmd hero_melee 0\n");
		break;
	case "+hero_guard":
		pSeat->m_iInputHeroGuard = true;
		pSeat->m_flHeroGuardRefresh = cltime + 0.4;
		/* No guard during a movement ability or a stun; don't store Juliet's charge. */
		if (pSeat->m_ePlayer
		    && ((ncPlayer)pSeat->m_ePlayer).m_julietDashRecovery <= 0.0f
		    && !HeroActions_GuardLocked(pSeat->m_ePlayer)) {
			Juliet_ChargeStore(pSeat->m_ePlayer);
			localcmd("cmd hero_guard 1\n");
		}
		break;
	case "-hero_guard":
		pSeat->m_iInputHeroGuard = false;
		pSeat->m_flHeroGuardRefresh = 0;
		localcmd("cmd hero_guard 0\n");
		break;
	case "+groove":
		pSeat->m_iInputGroove = true;
		break;
	case "-groove":
		pSeat->m_iInputGroove = false;
		break;
	case "hero_action":
		/* Phase 7: validated server slot. Client forwards context for now. */
		if (pSeat->m_iInputGroove) {
			localcmd(sprintf("cmd hero_action %s groove\n", argv(1)));
		} else {
			localcmd(sprintf("cmd hero_action %s normal\n", argv(1)));
		}
		break;
	case "weapon_mode":
		localcmd("cmd weapon_mode\n");
		break;
	case "+stiletto_boot":
		pSeat->m_iInputStilettoBoot = true;
		break;
	case "-stiletto_boot":
		pSeat->m_iInputStilettoBoot = false;
		break;
	case "+stiletto_dash":
		pSeat->m_iInputStilettoDash = true;
		break;
	case "-stiletto_dash":
		pSeat->m_iInputStilettoDash = false;
		break;
	case "+reload":
		pSeat->m_iInputReload = true;
		break;
	case "-reload":
		pSeat->m_iInputReload = false;
		break;
	case "+activate":
	case "+use":
		pSeat->m_iInputUse = true;
		break;
	case "-activate":
	case "-use":
		pSeat->m_iInputUse = false;
		break;
	case "+duck":
		if (autocvar_pm_crouchToggle == true)
			pSeat->m_iInputDuck = 1 - pSeat->m_iInputDuck;
		else
			pSeat->m_iInputDuck = TRUE;

		pSeat->m_bSpecInput = true;
		break;
	case "-duck":
		if (autocvar_pm_crouchToggle == false)
			pSeat->m_iInputDuck = FALSE;

		pSeat->m_bSpecInput = false;
		break;
	case "+sprint":
		pSeat->m_iSprinting = true;
		break;
	case "-sprint":
		pSeat->m_iSprinting = false;
		break;
	case "gocrouch":
		pSeat->m_dForceStance = STANCE_CROUCH;
		break;
	case "+gostand":
		if (pSeat->m_dForceStance != STANCE_DEFAULT) {
			pSeat->m_dForceStance = STANCE_DEFAULT;
		} else {
			pSeat->m_iInputJump = true;
		}
		break;
	case "-gostand":
		pSeat->m_iInputJump = false;
		break;
	case "weapnext":
		ncWeapon_SelectWeapon(localPlayer.GetNextWeapon());
		break;
	case "weapprev":
		ncWeapon_SelectWeapon(localPlayer.GetPreviousWeapon());
		break;
	case "weaplast":
		ncWeapon_SelectWeapon(localPlayer.GetLastWeapon());
		break;
	case "+showscores":
		pSeat->m_iScoresVisible = TRUE;
		break;
	case "-showscores":
		pSeat->m_iScoresVisible = FALSE;
		break;
	case "way_menu":
		CMD_way_menu();
		break;
	case "addChatLine":
		CSQC_Parse_Print(argv(1), PRINT_CHAT);
		break;
	case "view_geomtest":
		CMD_view_geomtest();
		break;
	case "player_geomtest":
		CMD_player_geomtest();
		break;
	case "motd":
		print(MOTD_GetTextBody());
		break;

	/* XR binds, engine binds them currently */
	case "+attack_left":
		pSeat->m_bMoveForward = true;
		break;
	case "-attack_left":
		pSeat->m_bMoveForward = false;
		break;
	case "+menu_left":
		break;
	case "-menu_left":
		break;
	case "+attack_right":
		pSeat->m_iInputAttack = true;
		break;
	case "-attack_right":
		pSeat->m_iInputAttack = false;
		break;

	case "+menu_right":
		pSeat->m_iInputReload = true;
		break;
	case "-menu_right":
		pSeat->m_iInputReload = false;
		break;

	/* client aliases for server commands */
	case "addBot":
	case "kickBot":
	case "kickAllBots":
	case "killAllBots":
	case "resetAllBotsGoals":
	case "killClass":
	case "killMovables":
	case "trigger":
	case "input":
	case "listBotProfiles":
	case "listMapTweaks":
	case "listTargets":
	case "teleport":
	case "teleportToClass":
	case "respawnEntities":
	case "spawnDef":
	case "nodeAdd":
	case "nodeDel":
	case "nodeFlags":
	case "nodeLink":
	case "nodeRadius":
	case "nodeOffset":
	case "nodeUnlink":
	case "traceMaterial":
	case "listEntitySpawnData":
	case "listEntitiesByClass":
	case "listEntityData":
	case "listEntitiesByTarget":
	case "addon":
		localcmd(sprintf("sv %s\n", sCMD));
		break;
	/* client aliases for client commands */
	case "setpos":
	case "arena":
	case "listInventory":
	case "giveInventoryItem":
	case "removeInventoryItem":
	case "removeAllInventoryItems":
	case "listAmmo":
	case "joinTeam":
		localcmd(sprintf("cmd %s\n", sCMD));
		break;

	case "stiletto_pred_replay":
		if (localPlayer && is.Player(localPlayer)) {
			Stiletto_PredReplayCheck(localPlayer);
		} else {
			localcmd("cmd stiletto_pred_replay\n");
		}
		break;

	case "listClientEntityDef":
		EntityDef_DebugList();
		break;
	case "listEntityDef":
	case "listServerEntityDef":
		localcmd("sv listEntityDef\n");
		break;

	case "bobup":
		break;
	case "bobdn":
		break;

	case "+commandmenu":
		Commandmenu_Open();
		break;
	case "-commandmenu":
		Commandmenu_Close();
		break;
	case "ragdollCreate":
		ncRagdoll_Create(argv(1));
		break;

	case "listheroes":
		CMD_listheroes();
		break;
	case "selecthero":
	case "changehero":
		CMD_selecthero();
		break;

	/* can be overriden as well */
	case "showClassSelectionMenu":
	case "showHeroSelectionMenu": {
		if (isdemo())
			break;
		string webcoreSelector = strtolower(argv(0)) == "showheroselectionmenu" ? "hero" : "class";
		/* the MOTD comes first; this runs again once it closes */
		if (VGUI_MOTD_DeferPicker(sprintf("%s %s", argv(0), argv(1)))) {
			break;
		}
		VGUI_HideMOTD();
		if (argv(1) != "vgui" && WebCoreArenaUI_OpenSelector(webcoreSelector)) {
			break;
		}

		int wishTeam = userinfo.GetInteger(pSeat->m_ePlayer, "*team");

		/* duel queue players may lack a team until promoted; roster is shared */
		if (wishTeam <= 0i && teams.TotalClasses(1) > 0i) {
			wishTeam = 1i;
		}

		VGUI_ShowClassSelectionMenu(wishTeam);
		break;
	}
	case "showTeamSelectionMenu":
		if (isdemo())
			break;
		if (VGUI_MOTD_DeferPicker(sprintf("%s %s", argv(0), argv(1)))) {
			break;
		}
		VGUI_HideMOTD();
		if (argv(1) != "vgui" && WebCoreArenaUI_OpenSelector("team")) {
			break;
		}
		VGUI_ShowTeamSelectionMenu();
		break;
	/* the pause page's Change Team (data/web/pause-menu) runs this; nothing
	 * defined it, so the button did nothing on either engine. Team and
	 * arena modes get their join/team page, the rest the hero pick. */
	case "menu_changeteam":
		localcmd("webcore_closemenu\n");
		if (STRING_SET(serverkey("arena_state")) || teams.TeamCount() > 0i) {
			localcmd("showTeamSelectionMenu\n");
		} else {
			localcmd("showClassSelectionMenu\n");
		}
		break;
	/* the pause page's Host Menu and Call a Vote (vgui_hostmenu.qc) */
	case "menu_hostmenu":
		localcmd("webcore_closemenu\n");
		VGUI_HostMenu();
		break;
	case "menu_callvote":
		localcmd("webcore_closemenu\n");
		VGUI_CallVote();
		break;
	case "showMOTD":
		if (isdemo())
			break;
		VGUI_ShowMOTD();
		break;
	case "hideArenaSelectionMenu":
		WebCoreArenaUI_Close();
		break;
	case "showModelSpawner":
		VGUI_ModelSpawner();
		break;
	case "showPlayerList":
		VGUI_PlayerList();
		break;
	case "showObservers":
		VGUI_Observers();
		break;
	case "showSpecInset":
		/* toggle the spectator first-person inset (PiP); cvar-backed so
		   View_DrawSpectatorInset() (entry.qc) can read it via autocvar */
		if (STRING_SET(argv(1))) {
			cvar_set("cg_specInset", (stof(argv(1)) != 0) ? "1" : "0");
		} else {
			cvar_set("cg_specInset", (cvar("cg_specInset") != 0) ? "0" : "1");
		}
		break;
	case "showServerInfo":
		VGUI_ShowServerInfo();
		break;
	case "reloadClientLocale":
		Locale_Reload();
		break;
	case "showEditor":
		VGUI_ShowEditor();
		break;
	case "showSunEditor":
		VGUI_ShowSunEditor();
		break;
	case "listUserInfo":
		g_userInfo.DebugPrint();
		break;
	default:
		return HUD_ConsoleCommand(sCMD);
	}
	return (true);
}

void
Cmd_Init(void)
{
	InitStart();
	registercommand("listheroes");
	registercommand("selecthero");
	registercommand("changehero");
	registercommand("showClassSelectionMenu");
	registercommand("showHeroSelectionMenu");
	registercommand("showTeamSelectionMenu");
	registercommand("showMOTD");
	registercommand("menu_changeteam");
	registercommand("menu_hostmenu");
	registercommand("menu_callvote");
	registercommand("hideArenaSelectionMenu");
	registercommand("showModelSpawner");
	registercommand("showPlayerList");
	registercommand("showObservers");
	registercommand("showSpecInset");
	registercommand("showServerInfo");
	registercommand("showEditor");
	registercommand("showSunEditor");

	/* developer/debug commands */
	registercommand("killAllBots");
	registercommand("killClass");
	registercommand("killMovables");
	registercommand("listAmmo");
	registercommand("listBotProfiles");
	registercommand("listClientEntityDef");
	registercommand("listClientSoundDef");
	registercommand("listEntityData");
	registercommand("listEntityDef");
	registercommand("listEntitiesByClass");
	registercommand("listEntitySpawnData");
	registercommand("listFramegroups");
	registercommand("listInventory");
	registercommand("listMapTweaks");
	registercommand("listModels");
	registercommand("listParticles");
	registercommand("listServerEntityDef");
	registercommand("listServerSoundDef");
	registercommand("listEntitiesByTarget");
	registercommand("listSounds");
	registercommand("listTargets");
	registercommand("listTitles");
	registercommand("ragdollCreate");
	registercommand("traceMaterial");

	/* server commands */
	registercommand("addBot");
	registercommand("kickBot");
	registercommand("kickAllBots");
	registercommand("addon");
	registercommand("input");
	registercommand("resetAllBotsGoals");
	registercommand("respawnEntities");
	registercommand("spawnDef");
	registercommand("teleport");
	registercommand("teleportToClass");
	registercommand("trigger");

	/* nav editing */
	registercommand("nodeAdd");
	registercommand("nodeDel");
	registercommand("nodeFlags");
	registercommand("nodeLink");
	registercommand("nodeRadius");
	registercommand("nodeOffset");
	registercommand("nodeUnlink");

	registercommand("clearDecals");
	registercommand("testLight");
	registercommand("testPointLight");
	registercommand("getpos");
	registercommand("setpos");
	registercommand("stiletto_pred_replay");
	registercommand("arena");
	registercommand("setang");
	registercommand("dev_sentence");
	registercommand("titles_test");
	registercommand("buildcubemaps");
	registercommand("dev_sunpos");
	registercommand("dev_measure");
	registercommand("view_geomtest");
	registercommand("player_geomtest");
	registercommand("way_menu");
	registercommand("dev_explode");
	registercommand("dev_modeltest");
	registercommand("reverb");
	registercommand("thirdperson");
	registercommand("firstperson");

	/* basic actions */
	registercommand("+attack");
	registercommand("-attack");
	registercommand("+attack2");
	registercommand("-attack2");
	registercommand("+stiletto_grapple");
	registercommand("-stiletto_grapple");
	registercommand("+hero_tool");
	registercommand("-hero_tool");
	registercommand("+hero_melee");
	registercommand("-hero_melee");
	registercommand("+hero_guard");
	registercommand("-hero_guard");
	registercommand("+groove");
	registercommand("-groove");
	registercommand("hero_action");
	registercommand("weapon_mode");
	registercommand("+stiletto_boot");
	registercommand("-stiletto_boot");
	registercommand("+stiletto_dash");
	registercommand("-stiletto_dash");
	registercommand("+reload");
	registercommand("-reload");
	registercommand("+activate");
	registercommand("-activate");
	registercommand("+use");
	registercommand("-use");
	registercommand("+duck");
	registercommand("-duck");
	registercommand("gocrouch");
	registercommand("+gostand");
	registercommand("-gostand");
	registercommand("+sprint");
	registercommand("-sprint");
	registercommand("weapnext");
	registercommand("weapprev");

	registercommand("giveInventoryItem");
	registercommand("removeInventoryItem");
	registercommand("removeAllInventoryItems");

	/* voting */
	registercommand("vote");
	registercommand("callvote");

	/* teamplay */
	registercommand("joinTeam");

	/* motd */
	registercommand("motd");

	/* hud weapon selection system */
	registercommand("slot1");
	registercommand("slot2");
	registercommand("slot3");
	registercommand("slot4");
	registercommand("slot5");
	registercommand("slot6");
	registercommand("slot7");
	registercommand("slot8");
	registercommand("slot9");
	registercommand("slot10");

	/* commandmenu */
	registercommand("+commandmenu");
	registercommand("-commandmenu");

	/* scoreboard */
	registercommand("+showscores");
	registercommand("-showscores");

	/* meant to be hidden */
	registercommand("addChatLine");

	/* Requested by Slacer */
	registercommand("+zoomin");
	registercommand("-zoomin");

	/* XR binds, temporady until the engine standardizes things */
	registercommand("+attack_left");
	registercommand("-attack_left");
	registercommand("+attack_right");
	registercommand("-attack_right");
	registercommand("+menu_left");
	registercommand("-menu_left");
	registercommand("+menu_right");
	registercommand("-menu_right");
	registercommand("reloadClientLocale");

	registercommand("listUserInfo");

	InitEnd();
}
