/* Screen parts of arch_charge.qc and arch_doom.qc: the Doom number over a
 * marked player's head, ArchStiletto's charge meter, and the grab mini game
 * both players see. Render-only. */
#ifdef CLIENT
#define ARCHHUD_HEAD_TOP	10	/* head bone to the crown */

/* The Doom number hangs over a player the way Deadlock's overhead display
 * does. Its rules and values are in docs/overhead-display.md; the ones marked
 * ours are not from Deadlock. */
#define DOOMLABEL_MIN_HEIGHT	52	/* above the feet: Deadlock's 75, for our 61 unit head bone */
#define DOOMLABEL_EASE_SMALL	2	/* height changes this small... */
#define DOOMLABEL_EASE_LARGE	10	/* ...and this large... */
#define DOOMLABEL_EASE_MIN	2	/* ...close at these rates per second */
#define DOOMLABEL_EASE_MAX	30
#define DOOMLABEL_NEAR_SCALE	0.2f	/* world size at the camera... */
#define DOOMLABEL_FULL_DIST	800	/* ...growing to full size here */
#define DOOMLABEL_FADE_START	4000
#define DOOMLABEL_FADE_DIST	200
#define DOOMLABEL_SIZE		48	/* ours: full world size of the digits' cell */
#define ARCHHUD_DIM	[0.45, 0.45, 0.5]

static void
ArchHud_Text(vector pos, string text, float size, vector rgb, float alpha)
{
	/* centered on pos, with a drop shadow so it reads on any background */
	drawfont = Font_GetID(FONT_20);
	float width = stringwidth(text, false, [size, size]);
	pos[0] = rint(pos[0] - width * 0.5f);
	pos[1] = rint(pos[1] - size * 0.5f);
	pos[2] = 0;
	drawstring(pos + [2, 2], text, [size, size], [0, 0, 0], alpha, DRAWFLAG_NORMAL);
	drawstring(pos, text, [size, size], rgb, alpha, DRAWFLAG_NORMAL);
}

/** Doom is drawn in the Groove gauge and countdown face, black with a white
 * outline (sokky, 2026-12-31). */
static void
ArchHud_DoomNumber(vector pos, int count, float size, float alpha)
{
	string text = itos(count);
	vector cell = [size, size];
	float edge = max(1.5f, size * 0.05f);

	drawfont = Font_GetID(FONT_GROOVENUMBER);
	pos[0] -= stringwidth(text, false, cell) * 0.5f;
	pos[1] -= size * 0.5f;
	pos[2] = 0;
	for (float i = 0; i < 16; i++) {
		float turn = i * (6.2831853f / 16);
		drawstring(pos + [cos(turn), sin(turn)] * edge, text, cell, [1, 1, 1], alpha, DRAWFLAG_NORMAL);
	}
	drawstring(pos, text, cell, [0, 0, 0], alpha, DRAWFLAG_NORMAL);
}

/** Height of the number above the feet: the top of the head in the current
 * pose, never lower than the minimum, eased so small bobs barely move it. */
static float
ArchHud_DoomHeight(ncPlayer pl)
{
	float feet = pl.origin[2] + pl.mins[2];
	float want = HERO_GROOVE_LABEL_HEIGHT - pl.mins[2];
	float bone = gettagindex(pl, "Bip01 Head");
	if (bone <= 0) bone = gettagindex(pl, "Head");
	if (bone <= 0) bone = gettagindex(pl, "head");
	if (bone <= 0) bone = gettagindex(pl, "HD-00");
	if (bone > 0) {
		vector head = gettaginfo(pl, bone);
		want = head[2] - feet + ARCHHUD_HEAD_TOP;
	}
	want = max(want, DOOMLABEL_MIN_HEIGHT);

	float passed = cltime - pl.m_doomLabelTime;
	pl.m_doomLabelTime = cltime;
	if (passed < 0 || passed > 0.25f) {
		/* newly marked, or back in view */
		pl.m_doomLabelHeight = want;
	} else {
		float delta = want - pl.m_doomLabelHeight;
		float large = bound(0, (fabs(delta) - DOOMLABEL_EASE_SMALL) / (DOOMLABEL_EASE_LARGE - DOOMLABEL_EASE_SMALL), 1);
		float rate = DOOMLABEL_EASE_MIN + (DOOMLABEL_EASE_MAX - DOOMLABEL_EASE_MIN) * large;
		pl.m_doomLabelHeight += delta * (1 - pow(2.7182818f, -rate * passed));
	}
	return pl.m_doomLabelHeight;
}

/** postdraw: the number over a marked player's head, for everyone else. The
 * marked player has their own copy on the screen (ArchHud_Draw). */
void
ArchHud_DrawDoom(ncPlayer pl)
{
	if (!pl.m_doomInfo || pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)
	    || pl.GetRenderMode() == RM_DONTRENDER || pl.entnum == player_localnum + 1) {
		return;
	}
	/* HeroGrooveLabel_Queue stored where this view drew the player */
	if (pl.m_grooveLabelDrawTime != cltime || !pl.m_grooveLabelVisible) {
		return;
	}
	/* over the middle of the body; only the height follows the pose */
	vector spot = pl.m_grooveLabelOrigin + [0, 0, pl.mins[2] + ArchHud_DoomHeight(pl)];
	vector camera = g_view.GetCameraOrigin();
	makevectors(g_view.GetCameraAngle());
	float dist = vlen(spot - camera);
	float alpha = 1 - bound(0, (dist - DOOMLABEL_FADE_START) / DOOMLABEL_FADE_DIST, 1);
	if (alpha <= 0 || dist < HERO_GROOVE_LABEL_NEAR || normalize(spot - camera) * v_forward <= 0) {
		return;
	}
	traceline(camera, spot, MOVE_WORLDONLY, pl);
	if (trace_fraction < 1.0) {
		return;
	}
	/* a sign standing in the world, so it follows distance, fov and resolution */
	float tall = DOOMLABEL_SIZE * (DOOMLABEL_NEAR_SCALE + (1 - DOOMLABEL_NEAR_SCALE) * min(dist / DOOMLABEL_FULL_DIST, 1));
	vector pos = project(spot);
	vector top = project(spot + v_up * tall);
	float size = vlen([top[0] - pos[0], top[1] - pos[1]]);
	pos[1] -= size * 0.4f;
	if (cltime < pl.m_grooveLabelUntil) {
		pos[1] -= Font_GetHeight(FONT_SPEC);
	}
	ArchHud_DoomNumber(pos, ARCHDOOM_COUNT(pl.m_doomInfo), size, alpha);
}

static void
ArchHud_Pips(vector pos, string label, int count, int total, vector rgb)
{
	float w = 12;
	float x = pos[0] - (float)total * (w + 3) * 0.5f;
	for (int i = 0i; i < total; i++) {
		drawfill([x + (float)i * (w + 3), pos[1]], [w, 6], (i < count) ? rgb : ARCHHUD_DIM,
			(i < count) ? 1.0f : 0.5f, DRAWFLAG_NORMAL);
	}
	drawfont = Font_GetID(FONT_16);
	float width = stringwidth(label, false, [16, 16]);
	vector at = [rint(x - width - 8), pos[1] - 5];
	drawstring(at + [1, 1], label, [16, 16], [0, 0, 0], 0.9f, DRAWFLAG_NORMAL);
	drawstring(at, label, [16, 16], [1, 1, 1], 0.9f, DRAWFLAG_NORMAL);
}

/* ArchStiletto's own charge: which move a release gives, then the armor. */
static void
ArchHud_DrawCharge(ncPlayer pl, vector mid)
{
	float t = pl.m_archMoveTime;
	vector at = mid + [0, 56];

	if (pl.m_archMove == ARCHMOVE_CHARGE && t >= ARCHCHARGE_TAP) {
		float w = 150;
		float full = bound(0, t / ARCHCHARGE_FULL, 1);
		bool armored = ArchCharge_InStance(pl);
		vector rgb = armored ? [1.0, 0.72, 0.25] : [0.9, 0.95, 1.0];
		vector bar = at - [w * 0.5f, 0];
		drawfill(bar - [2, 2], [w + 4, 10], [0, 0, 0], 0.55f, DRAWFLAG_NORMAL);
		drawfill(bar, [w * full, 6], rgb, 1.0f, DRAWFLAG_NORMAL);
		drawfill(bar + [w * ARCHCHARGE_THRUST / ARCHCHARGE_FULL - 1, -2], [2, 10], [1, 1, 1], 0.9f, DRAWFLAG_NORMAL);
		at[1] += 22;
		if (armored) {
			ArchHud_Pips(at, "MELEE HITS", pl.m_archMeleeHits, ARCHCHARGE_BREAK_HITS, [1.0, 0.3, 0.25]);
			at[1] += 16;
			ArchHud_Pips(at, "BACK HITS", pl.m_archBackHits, ARCHCHARGE_BREAK_HITS, [1.0, 0.3, 0.25]);
			at[1] += 16;
			ArchHud_Pips(at, "GRAB", pl.m_archGrabHits, ARCHCHARGE_GRAB_HITS, [1.0, 0.72, 0.25]);
			at[1] += 24;
		}
	} else if (pl.m_archGrabWindow <= 0 || !HeroActions_IsGuardActive(pl)) {
		return;
	}
	if (ArchCharge_GrabReady(pl)) {
		ArchHud_Text(at, "GRAB READY", 20, [1.0, 0.3, 0.2], 0.75f + 0.25f * sin(cltime * 14));
	}
}

#define ARCHHUD_GRAB	"gfx/hud/grab/"
#define ARCHHUD_REVEAL	0.6	/* of a beat: how long the last picks stay lit */

static void
ArchHud_GrabPic(vector center, string pic, float size)
{
	drawpic(center - [size * 0.5f, size * 0.5f], strcat(ARCHHUD_GRAB, pic), [size, size], [1, 1, 1], 1.0f, DRAWFLAG_NORMAL);
}

/* Xelu's picture for a bound key, "" when the pack has none. */
static string
ArchHud_KeyPic(string k)
{
	k = strtoupper(k);
	switch (k) {
	case "UPARROW": return "Arrow_Up_Key_Dark";
	case "DOWNARROW": return "Arrow_Down_Key_Dark";
	case "LEFTARROW": return "Arrow_Left_Key_Dark";
	case "RIGHTARROW": return "Arrow_Right_Key_Dark";
	case "SPACE": return "Space_Key_Dark";
	case "TAB": return "Tab_Key_Dark";
	case "ENTER": return "Enter_Key_Dark";
	case "CAPSLOCK": return "Caps_Lock_Key_Dark";
	case "SHIFT": case "LSHIFT": case "RSHIFT": return "Shift_Key_Dark";
	case "CTRL": case "LCTRL": case "RCTRL": return "Ctrl_Key_Dark";
	case "ALT": case "LALT": case "RALT": return "Alt_Key_Dark";
	case "INS": return "Insert_Key_Dark";
	case "DEL": return "Del_Key_Dark";
	case "HOME": return "Home_Key_Dark";
	case "END": return "End_Key_Dark";
	case "PGUP": return "Page_Up_Key_Dark";
	case "PGDN": return "Page_Down_Key_Dark";
	case "SEMICOLON": case ";": return "Semicolon_Key_Dark";
	case "'": return "Quote_Key_Dark";
	case ",": return "Mark_Left_Key_Dark";
	case ".": return "Mark_Right_Key_Dark";
	case "/": return "Slash_Key_Dark";
	case "[": return "Bracket_Left_Key_Dark";
	case "]": return "Bracket_Right_Key_Dark";
	case "-": return "Minus_Key_Dark";
	case "=": case "+": return "Plus_Key_Dark";
	case "`": case "~": case "TILDE": return "Tilda_Key_Dark";
	case "MOUSE1": return "Mouse_Left_Key_Dark";
	case "MOUSE2": return "Mouse_Right_Key_Dark";
	case "MOUSE3": return "Mouse_Middle_Key_Dark";
	case "GP_A": return "XboxSeriesX_A";
	case "GP_B": return "XboxSeriesX_B";
	case "GP_X": return "XboxSeriesX_X";
	case "GP_Y": return "XboxSeriesX_Y";
	case "GP_LSHOULDER": return "XboxSeriesX_LB";
	case "GP_RSHOULDER": return "XboxSeriesX_RB";
	case "GP_LTRIGGER": return "XboxSeriesX_LT";
	case "GP_RTRIGGER": return "XboxSeriesX_RT";
	case "GP_LTHUMB": return "XboxSeriesX_Left_Stick_Click";
	case "GP_RTHUMB": return "XboxSeriesX_Right_Stick_Click";
	case "GP_DPAD_UP": return "XboxSeriesX_Dpad_Up";
	case "GP_DPAD_DOWN": return "XboxSeriesX_Dpad_Down";
	case "GP_DPAD_LEFT": return "XboxSeriesX_Dpad_Left";
	case "GP_DPAD_RIGHT": return "XboxSeriesX_Dpad_Right";
	}
	if (strlen(k) == 1) {
		float c = str2chr(k, 0);
		if ((c >= 65 && c <= 90) || (c >= 48 && c <= 57)) {
			return strcat(k, "_Key_Dark");
		}
	}
	return "";
}

/* What this player moves with: the key bound to that direction, or on a
 * controller the button bound to it, else the left stick. */
static void
ArchHud_GrabHint(vector at, string cmd, float unit)
{
	bool pad = (cvar("in_lastdevice") == 1);
	int n = (int)tokenize(findkeysforcommand(cmd));
	string other = "";

	for (int i = 0i; i < n; i++) {
		string k = keynumtostring(stof(argv(i)));
		bool isPad = (substring(k, 0, 3) == "GP_");
		if (isPad != pad || stof(argv(i)) < 0) {
			continue;
		}
		string pic = ArchHud_KeyPic(k);
		if (pic != "") {
			ArchHud_GrabPic(at, sprintf("keys/%s.png", pic), 100 * unit);
			return;
		}
		other = k;
	}
	if (pad) {
		ArchHud_GrabPic(at, "keys/XboxSeriesX_Left_Stick.png", 100 * unit);
	} else if (other != "") {
		ArchHud_Text(at, other, 28 * unit, [1, 1, 1], 1.0f);
	}
}

static string
ArchHud_GrabArm(int dir)
{
	return (dir == 1i) ? "up" : ((dir == 2i) ? "right" : ((dir == 3i) ? "down" : "left"));
}

/* The mini game, from sokky's layout (2026-12-31): sizes are its pixels in a
 * 1080 high view. White is the own pick, pink the opponent's, which stays
 * hidden until the beat is over. Hints show the directions on offer. */
static void
ArchHud_DrawGame(ncPlayer pl, vector mid)
{
	bool isArch = (pl.m_archMove == ARCHMOVE_HOLD);
	int info = pl.m_grabInfo;
	int mask = GRABINFO_MASK(info);
	float unit = g_hudres[1] / 1080;
	float length = ArchGrab_BeatTime(GRABINFO_STACKS(info));
	float turn = 1.0f - bound(0, pl.m_grabBeatLeft / length, 1);
	vector clock;

	/* a new beat: the pick starts empty again */
	if (pl.m_grabHudInfo != info) {
		pl.m_grabHudInfo = info;
		pl.m_grabPick = 0i;
	}

	int mine = pl.m_grabPick;
	int theirs = 0i;
	if (GRABINFO_BEAT(info) > 0i && turn < ARCHHUD_REVEAL) {
		theirs = isArch ? GRABINFO_LASTPREY(info) : GRABINFO_LASTARCH(info);
		if (!mine) {
			mine = isArch ? GRABINFO_LASTARCH(info) : GRABINFO_LASTPREY(info);
		}
	}

	ArchHud_GrabPic(mid, "ring.png", 237 * unit);
	ArchHud_GrabPic(mid, "disc.png", 164 * unit);
	ArchHud_GrabPic(mid, "pad.png", 249 * unit);
	if (mine) {
		ArchHud_GrabPic(mid, sprintf("white_%s.png", ArchHud_GrabArm(mine)), 249 * unit);
	}
	if (theirs) {
		string pink = sprintf("pink_%s.png", ArchHud_GrabArm(theirs));
		if (theirs == mine) {
			/* a match: the arm is half white, half pink */
			bool upright = (theirs == 1i || theirs == 3i);
			vector from = upright ? [0.5, 0] : [0, 0.5];
			vector span = upright ? [0.5, 1] : [1, 0.5];
			drawsubpic(mid + (from - [0.5, 0.5]) * (249 * unit), span * (249 * unit),
				strcat(ARCHHUD_GRAB, pink), from, span, [1, 1, 1], 1.0f, DRAWFLAG_NORMAL);
		} else {
			ArchHud_GrabPic(mid, pink, 249 * unit);
		}
	}
	/* the dot goes once round the ring per beat */
	clock = [sin(turn * 6.2831853f), -cos(turn * 6.2831853f)] * (108.75f * unit);
	ArchHud_GrabPic(mid + clock, "dot.png", 42 * unit);

	float out = 176 * unit;
	if (mask & 1i) {
		ArchHud_GrabHint(mid - [0, out], "+forward", unit);
	}
	if (mask & 2i) {
		ArchHud_GrabHint(mid + [out, 0], "+moveright", unit);
	}
	if (mask & 4i) {
		ArchHud_GrabHint(mid + [0, out], "+back", unit);
	}
	if (mask & 8i) {
		ArchHud_GrabHint(mid - [out, 0], "+moveleft", unit);
	}
}

/** Local player's parts, after the normal HUD. */
void
ArchHud_Draw(ncPlayer pl)
{
	if (!pl || pl.health <= 0) {
		return;
	}
	vector mid = g_hudmins + g_hudres * 0.5f;

	if (pl.m_archMove == ARCHMOVE_HOLD || pl.m_archMove == ARCHMOVE_GRABBED) {
		if (!(pl.m_grabInfo & GRABINFO_CHOKE)) {
			ArchHud_DrawGame(pl, mid);
		}
		return;
	}
	ArchHud_DrawCharge(pl, mid);
	if (pl.m_doomInfo) {
		vector at = [mid[0], g_hudmins[1] + g_hudres[1] * 0.2f];
		ArchHud_DoomNumber(at, ARCHDOOM_COUNT(pl.m_doomInfo), 96, 1.0f);
	}
}
#endif
