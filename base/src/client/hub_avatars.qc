/* Stiletto Online Hub CSQC remote avatar renderer, overhead nameplates,
 * speech bubbles, cabinet & nearby-server world signage, sparring hit FX,
 * and [F] walk-up interaction prompts.
 *
 * Reads Bulwark's compact read-only hub_* cvars (gracefully no-ops on stock
 * FTEQW where those cvars are empty). */

#define HUB_MAX_AVATARS 64
#define HUB_INTERACT_RADIUS 115.0f

entity g_hubAvEnt[HUB_MAX_AVATARS];
var string g_hubAvModel[HUB_MAX_AVATARS];
var float  g_hubAvRelay[HUB_MAX_AVATARS];
var vector g_hubAvPos[HUB_MAX_AVATARS];
var float  g_hubAvFlags[HUB_MAX_AVATARS];
var float  g_hubAvHp[HUB_MAX_AVATARS];
var string g_hubAvTag[HUB_MAX_AVATARS];
var string g_hubAvName[HUB_MAX_AVATARS];
var string g_hubAvBubble[HUB_MAX_AVATARS];
var int    g_hubAvCount;

var string g_hubNearKind;
var string g_hubNearId;
var string g_hubNearLabel;
var float  g_hubLastSparSeq;
var float  g_hubHitFlashUntil;

static string
Hub_ResolveModel(string heroId)
{
	switch (strtolower(heroId)) {
	case "hero_vagrant":      return "models/player/joker.iqm";
	case "hero_juliet":       return "models/player/damus.iqm";
	case "hero_motionblue":   return "models/player/yuri2/yuri2.mdl";
	case "hero_angel":        return "models/player/natasha2/natasha2.mdl";
	case "hero_beaumont":     return "models/player/natasha2/natasha2.mdl";
	case "hero_collier":      return "models/player/jennifer2/jennifer2.mdl";
	case "hero_archstiletto": return "progs/enforcer.mdl";
	case "yuri2":             return "models/player/yuri2/yuri2.mdl";
	case "natasha2":          return "models/player/natasha2/natasha2.mdl";
	case "jennifer2":         return "models/player/jennifer2/jennifer2.mdl";
	default:                  return "models/player/alice2/alice2.mdl";
	}
}

void
HubAvatars_PreDraw(void)
{
	if (!Hub_IsActive()) {
		g_hubAvCount = 0i;
		return;
	}

	int count = (int)cvar("hub_avatar_count");
	if (count < 0i) count = 0i;
	if (count > HUB_MAX_AVATARS) count = HUB_MAX_AVATARS;
	g_hubAvCount = count;

	for (int i = 0i; i < count; i++) {
		string raw = cvar_string(sprintf("hub_av_%i", i));
		if (!STRING_SET(raw)) {
			g_hubAvRelay[i] = 0;
			continue;
		}
		tokenizebyseparator(raw, "|");
		float rid   = stof(argv(0));
		vector pos  = stov(argv(1));
		vector angs = stov(argv(2));
		float spd   = stof(argv(3));
		float fl    = stof(argv(4));
		float hp    = stof(argv(5));
		string hero = argv(8);
		string tag  = argv(9);
		string nm   = argv(10);
		string bub  = argv(11);

		g_hubAvRelay[i]  = rid;
		g_hubAvPos[i]    = pos;
		g_hubAvFlags[i]  = fl;
		g_hubAvHp[i]     = hp;
		g_hubAvTag[i]    = tag;
		g_hubAvName[i]   = nm;
		g_hubAvBubble[i] = bub;

		entity e = g_hubAvEnt[i];
		if (!e) {
			e = spawn();
			g_hubAvEnt[i] = e;
			g_hubAvModel[i] = "";
		}
		string mdl = Hub_ResolveModel(hero);
		if (g_hubAvModel[i] != mdl) {
			precache_model(mdl);
			setmodel(e, mdl);
			g_hubAvModel[i] = mdl;
		}
		e.origin = pos;
		e.angles = [0, angs[0], 0];
		e.frame = (spd > 15.0f) ? 3 : 0;
		e.frame1time = time;
		addentity(e);
	}

	/* Sparring hit feedback */
	float seq = cvar("hub_spar_seq");
	if (seq > g_hubLastSparSeq) {
		g_hubLastSparSeq = seq;
		g_hubHitFlashUntil = time + 0.18f;
		localsound("weapons/melee_swing");
	}
}

void
HubAvatars_TrySparAttack(vector eye, vector aimDir)
{
	localcmd(sprintf("hub_spar_attack weapon_sparring %.2f %.2f %.2f\n", aimDir[0], aimDir[1], aimDir[2]));

	/* Find closest remote sparring avatar inside aim cone */
	float bestDist = 768.0f;
	float bestId = 0;
	vector bestDir = aimDir;

	for (int i = 0i; i < g_hubAvCount; i++) {
		if (g_hubAvRelay[i] <= 0)
			continue;
		if (!(((int)g_hubAvFlags[i]) & 4i))
			continue;
		vector toTarget = (g_hubAvPos[i] + [0, 0, 24]) - eye;
		float d = vlen(toTarget);
		if (d < 8.0f || d > bestDist)
			continue;
		vector nd = normalize(toTarget);
		if (dotproduct(nd, aimDir) >= 0.94f) {
			bestDist = d;
			bestId = g_hubAvRelay[i];
			bestDir = nd;
		}
	}

	if (bestId > 0) {
		localcmd(sprintf("hub_spar_hit %.0f weapon_sparring 25 %.2f %.2f %.2f\n",
		                 bestId, bestDir[0], bestDir[1], bestDir[2]));
	}
}

static void
Hub_DrawWorldTag(vector worldPos, string line1, string line2, vector accent)
{
	vector sp = project(worldPos);
	if (sp[2] <= 0.0f)
		return;
	if (sp[0] < -120 || sp[0] > g_vidsize[0] + 120 || sp[1] < -60 || sp[1] > g_vidsize[1] + 60)
		return;

	float w1 = Font_StringWidth(line1, false, FONT_SPEC_HINT);
	float w2 = STRING_SET(line2) ? Font_StringWidth(line2, false, FONT_SPEC_HINT) : 0;
	float bw = max(w1, w2) + 14.0f;
	float bh = STRING_SET(line2) ? 34.0f : 19.0f;
	float x = sp[0] - bw * 0.5f;
	float y = sp[1] - bh;

	drawfill([x, y], [bw, bh], [0.08, 0.08, 0.10], 0.78f, 0);
	drawfill([x, y], [bw, 2], accent, 0.95f, 0);
	Font_DrawText_RGBA([x + (bw - w1) * 0.5f, y + 3], line1, [1, 1, 1], 1.0f, FONT_SPEC_HINT);
	if (STRING_SET(line2)) {
		Font_DrawText_RGBA([x + (bw - w2) * 0.5f, y + 17], line2, accent, 1.0f, FONT_SPEC_HINT);
	}
}

static void
Hub_CheckStation(vector plOrg, string kind, string sid, vector pos, string label, string sub, vector col,
                 float *bestDist)
{
	Hub_DrawWorldTag(pos + [0, 0, 88], label, sub, col);
	float d = vlen([plOrg[0] - pos[0], plOrg[1] - pos[1], 0]);
	if (d < *bestDist) {
		*bestDist = d;
		g_hubNearKind = kind;
		g_hubNearId = sid;
		g_hubNearLabel = label;
	}
}

static string
Hub_CabinetStatus(string cabId, float *outState)
{
	*outState = 0;
	int n = (int)cvar("hub_station_count");
	for (int i = 0i; i < n; i++) {
		string raw = cvar_string(sprintf("hub_st_%i", i));
		if (!STRING_SET(raw))
			continue;
		tokenizebyseparator(raw, "|");
		if (argv(0) == cabId) {
			float st = stof(argv(1));
			*outState = st;
			string s0 = argv(2);
			string s1 = argv(3);
			if (st >= 2)
				return sprintf("IN MATCH: %s vs %s", s0, s1);
			if (st == 1)
				return sprintf("1/2 WAITING (%s)", STRING_SET(s0) ? s0 : s1);
		}
	}
	return "OPEN";
}

void
HubAvatars_PostDraw(void)
{
	if (!Hub_IsActive())
		return;

	vector plOrg = pSeat->m_vecPredictedOrigin;
	float bestDist = HUB_INTERACT_RADIUS;
	g_hubNearKind = "";
	g_hubNearId = "";
	g_hubNearLabel = "";

	/* Draw remote avatar nameplates, activity badges, sparring HP & speech bubbles */
	for (int i = 0i; i < g_hubAvCount; i++) {
		if (g_hubAvRelay[i] <= 0)
			continue;
		int fl = (int)g_hubAvFlags[i];
		string title = STRING_SET(g_hubAvTag[i])
			? sprintf("[%s] %s", g_hubAvTag[i], g_hubAvName[i])
			: g_hubAvName[i];
		string badge = "";
		vector col = [0.85, 0.88, 0.95];
		if (fl & 32i)      { badge = "IN MATCH";  col = [0.95, 0.30, 0.30]; }
		else if (fl & 16i) { badge = "SEATED";    col = [1.00, 0.78, 0.25]; }
		else if (fl & 8i)  { badge = "SEARCHING"; col = [0.35, 0.85, 1.00]; }
		else if (fl & 4i)  { badge = sprintf("SPARRING %.0f HP", g_hubAvHp[i]); col = [1.00, 0.68, 0.22]; }

		Hub_DrawWorldTag(g_hubAvPos[i] + [0, 0, 56], title, badge, col);

		if (STRING_SET(g_hubAvBubble[i])) {
			Hub_DrawWorldTag(g_hubAvPos[i] + [0, 0, 84], g_hubAvBubble[i], "", [1.0, 0.95, 0.75]);
		}

		float d = vlen([plOrg[0] - g_hubAvPos[i][0], plOrg[1] - g_hubAvPos[i][1], 0]);
		if (d < bestDist && !Hub_IsLocalSparring()) {
			bestDist = d;
			g_hubNearKind = "player";
			g_hubNearId = sprintf("%.0f", g_hubAvRelay[i]);
			g_hubNearLabel = sprintf("Inspect %s", g_hubAvName[i]);
		}
	}

	/* World signs & proximity checks for Hub wings and 8 Duel Cabinets */
	vector cabPos[8];
	cabPos[0] = [-672, -288, 0]; cabPos[1] = [-672, -96, 0];
	cabPos[2] = [-672,  96,  0]; cabPos[3] = [-672,  288, 0];
	cabPos[4] = [-352, -288, 0]; cabPos[5] = [-352, -96, 0];
	cabPos[6] = [-352,  96,  0]; cabPos[7] = [-352,  288, 0];
	for (int c = 0i; c < 8i; c++) {
		string cid = sprintf("cab_0%i", c + 1i);
		float cst = 0;
		string csub = Hub_CabinetStatus(cid, &cst);
		vector ccol = (cst >= 2) ? [0.95, 0.28, 0.28] : (cst == 1 ? [1.0, 0.78, 0.22] : [0.35, 0.92, 0.45]);
		Hub_CheckStation(plOrg, "cabinet", cid, cabPos[c], sprintf("DUEL CABINET #%i", c + 1i), csub, ccol, &bestDist);
	}

	Hub_CheckStation(plOrg, "quickplay", "qp_01", [-160, 416, 0], "QUICK PLAY", "Casual Duel / Matchmaking", [0.95, 0.35, 0.35], &bestDist);
	Hub_CheckStation(plOrg, "servers", "srv_board", [0, 896, 0], "NEARBY SERVERS", "Browse by Region & Latency", [0.30, 0.82, 0.96], &bestDist);
	Hub_CheckStation(plOrg, "clubs", "club_board", [-208, -800, 0], "PROXIMITY CLUBS", "Local Scenes & Clans", [0.75, 0.48, 0.98], &bestDist);
	Hub_CheckStation(plOrg, "private", "private_gate", [208, -800, 0], "PRIVATE ROOM", "Room Code & Custom Lobby", [0.78, 0.62, 0.95], &bestDist);

	/* 4 Live Nearby Server Kiosks (populated by Phase 4 cl_master feed) */
	vector srvPos[4];
	srvPos[0] = [-352, 768, 0]; srvPos[1] = [-160, 768, 0];
	srvPos[2] = [ 160, 768, 0]; srvPos[3] = [ 352, 768, 0];
	for (int s = 0i; s < 4i; s++) {
		string kinfo = cvar_string(sprintf("hub_kiosk_%i", s));
		string ktitle = sprintf("SERVER KIOSK #%i", s + 1i);
		string ksub = "Scan Nearby Servers";
		if (STRING_SET(kinfo)) {
			tokenizebyseparator(kinfo, "|");
			ktitle = argv(1);
			ksub = sprintf("%s  %s/%s  %sms", argv(2), argv(4), argv(5), argv(6));
		}
		Hub_CheckStation(plOrg, "server_kiosk", sprintf("srv_%i", s), srvPos[s], ktitle, ksub, [0.28, 0.84, 0.98], &bestDist);
	}

	/* Sparring Pit banner */
	Hub_DrawWorldTag([320, 0, 96], "SPARRING PIT", "Walk inside for 1st-Person Hero Practice", [1.0, 0.72, 0.24]);

	/* Compact top-right status pill (keeps left clear for the slide-out Quick Menu) */
	string rname = cvar_string("hub_room_name");
	if (!STRING_SET(rname)) rname = "Online Hub";
	string pill = Hub_IsLocalSparring()
		? sprintf("%s  |  SPARRING PIT  |  [TAB] Quick Menu", rname)
		: sprintf("%s  |  [Q/E] Orbit  |  [TAB] Quick Menu", rname);
	float pw = Font_StringWidth(pill, false, FONT_SPEC_HINT) + 20.0f;
	float pillX = g_vidsize[0] - pw - 16.0f;
	drawfill([pillX, 16], [pw, 26], [0.06, 0.06, 0.08], 0.78f, 0);
	drawfill([pillX, 16], [3, 26], [0.85, 0.22, 0.26], 1.0f, 0);
	Font_DrawText_RGBA([pillX + 10.0f, 22], pill, [0.95, 0.95, 0.97], 1.0f, FONT_SPEC_HINT);

	if (STRING_SET(g_hubNearKind) && !Hub_IsLocalSparring()) {
		string prompt = sprintf("[F] %s", g_hubNearLabel);
		float tw = Font_StringWidth(prompt, false, FONT_SPEC_HINT) + 28.0f;
		float px = (g_vidsize[0] - tw) * 0.5f;
		float py = g_vidsize[1] - 74.0f;
		drawfill([px, py], [tw, 30], [0.08, 0.08, 0.10], 0.85f, 0);
		drawfill([px, py], [tw, 2], [0.90, 0.24, 0.28], 1.0f, 0);
		Font_DrawText_RGBA([px + 14.0f, py + 8.0f], prompt, [1, 1, 1], 1.0f, FONT_SPEC_HINT);
	}

	if (time < g_hubHitFlashUntil) {
		drawfill([0, 0], g_vidsize, [1.0, 0.78, 0.28], 0.12f, 0);
	}
}

void
HubAvatars_TryInteract(void)
{
	if (!STRING_SET(g_hubNearKind))
		return;
	if (g_hubNearKind == "cabinet") {
		float cst = 0;
		Hub_CabinetStatus(g_hubNearId, &cst);
		if (cst >= 2) {
			/* Occupied cabinet: open Quick Menu cabinet prompt (Join Queue / Spectate) */
			localcmd(sprintf("hub_menu_open cabinet %s\n", g_hubNearId));
		} else if (cst == 1) {
			localcmd(sprintf("hub_sit %s 1\n", g_hubNearId));
		} else {
			localcmd(sprintf("hub_sit %s 0\n", g_hubNearId));
		}
	} else if (g_hubNearKind == "quickplay") {
		localcmd("hub_menu_open quickplay\n");
	} else if (g_hubNearKind == "servers") {
		localcmd("hub_menu_open servers\n");
	} else if (g_hubNearKind == "clubs") {
		localcmd("hub_menu_open clubs\n");
	} else if (g_hubNearKind == "private") {
		localcmd("hub_menu_open private\n");
	} else if (g_hubNearKind == "server_kiosk") {
		localcmd(sprintf("hub_kiosk_join %s\n", g_hubNearId));
	} else if (g_hubNearKind == "player") {
		localcmd(sprintf("hub_menu_open inspect %s\n", g_hubNearId));
	}
}
