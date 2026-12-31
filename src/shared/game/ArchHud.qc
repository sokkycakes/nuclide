/* Screen parts of arch_charge.qc and arch_doom.qc: the Doom number over a
 * marked player's head, ArchStiletto's charge meter, and the grab mini game
 * both players see. Render-only. */
#ifdef CLIENT
#define ARCHHUD_ARCH	[1.0, 0.45, 0.25]
#define ARCHHUD_PREY	[0.35, 0.75, 1.0]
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
ArchHud_DoomNumber(vector pos, int count, float size)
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
		drawstring(pos + [cos(turn), sin(turn)] * edge, text, cell, [1, 1, 1], 1.0f, DRAWFLAG_NORMAL);
	}
	drawstring(pos, text, cell, [0, 0, 0], 1.0f, DRAWFLAG_NORMAL);
}

/** postdraw: the number over a marked player's head, for everyone. */
void
ArchHud_DrawDoom(ncPlayer pl)
{
	if (!pl.m_doomInfo || pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)
	    || pl.GetRenderMode() == RM_DONTRENDER) {
		return;
	}
	/* HeroGrooveLabel_Queue stored where this view drew the player */
	if (pl.m_grooveLabelDrawTime != cltime || !pl.m_grooveLabelVisible) {
		return;
	}
	float height = pl.GetDefFloat("groove_label_height");
	if (height <= 0) {
		height = HERO_GROOVE_LABEL_HEIGHT;
	}
	if (pl.scale > 0) {
		height *= pl.scale;
	}
	vector head = pl.m_grooveLabelOrigin + [0, 0, height + 6];
	vector camera = g_view.GetCameraOrigin();
	makevectors(g_view.GetCameraAngle());
	float dist = vlen(head - camera);
	if (dist < HERO_GROOVE_LABEL_NEAR || normalize(head - camera) * v_forward <= 0) {
		return;
	}
	traceline(camera, head, MOVE_WORLDONLY, pl);
	if (trace_fraction < 1.0) {
		return;
	}
	float size = bound(28, 16000 / dist, 72);
	vector pos = project(head);
	pos[1] -= size * 0.6f;
	ArchHud_DoomNumber(pos, ARCHDOOM_COUNT(pl.m_doomInfo), size);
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

static void
ArchHud_DrawGame(ncPlayer pl, vector mid)
{
	bool isArch = (pl.m_archMove == ARCHMOVE_HOLD);
	int info = pl.m_grabInfo;
	int stacks = GRABINFO_STACKS(info);
	int mask = GRABINFO_MASK(info);
	int lastArch = GRABINFO_LASTARCH(info);
	int lastPrey = GRABINFO_LASTPREY(info);
	int need = ArchGrab_Needed(stacks) - GRABINFO_MATCHES(info);
	float cell = 54;
	vector center = mid + [0, 40];

	/* a new beat: the pick starts empty again */
	if (pl.m_grabHudInfo != info) {
		pl.m_grabHudInfo = info;
		pl.m_grabPick = 0i;
	}

	drawfill(center - [190, cell * 1.5f + 78], [380, cell * 3 + 144], [0, 0, 0], 0.55f, DRAWFLAG_NORMAL);
	ArchHud_Text(center - [0, cell * 1.5f + 58], isArch ? "PICK A DIFFERENT DIRECTION" : "PICK THE SAME DIRECTION",
		24, isArch ? ARCHHUD_ARCH : ARCHHUD_PREY, 1.0f);
	ArchHud_Text(center - [0, cell * 1.5f + 34], sprintf("Beat %i of %i, %s %i more to escape",
		GRABINFO_BEAT(info) + 1i, ArchGrab_Beats(stacks), isArch ? "they need" : "match", need), 16, [1, 1, 1], 0.9f);

	for (int dir = 1i; dir <= 4i; dir++) {
		vector step = (dir == 1i) ? [0, -1] : ((dir == 2i) ? [1, 0] : ((dir == 3i) ? [0, 1] : [-1, 0]));
		bool open = (mask & (1i << (dir - 1i))) ? true : false;
		bool mine = (pl.m_grabPick == dir);
		vector pos = center + step * (cell + 4) - [cell * 0.5f, cell * 0.5f];
		string label = (dir == 1i) ? "UP" : ((dir == 2i) ? "RIGHT" : ((dir == 3i) ? "DOWN" : "LEFT"));
		vector rgb = mine ? (isArch ? ARCHHUD_ARCH : ARCHHUD_PREY) : [0.1, 0.1, 0.14];

		drawfill(pos - [2, 2], [cell + 4, cell + 4], open ? [1, 1, 1] : [0, 0, 0], open ? 0.8f : 0.25f, DRAWFLAG_NORMAL);
		drawfill(pos, [cell, cell], rgb, open ? 0.95f : 0.35f, DRAWFLAG_NORMAL);
		if (open) {
			ArchHud_Text(pos + [cell * 0.5f, cell * 0.5f], label, 16, mine ? [0, 0, 0] + [1, 1, 1] : [0.9, 0.9, 0.95], 1.0f);
		}
		/* what both picked last beat */
		if (lastArch == dir) {
			drawfill(pos + [2, cell - 8], [cell * 0.5f - 3, 6], ARCHHUD_ARCH, 1.0f, DRAWFLAG_NORMAL);
		}
		if (lastPrey == dir) {
			drawfill(pos + [cell * 0.5f + 1, cell - 8], [cell * 0.5f - 3, 6], ARCHHUD_PREY, 1.0f, DRAWFLAG_NORMAL);
		}
	}

	/* the beat running out */
	float w = 180;
	float left = bound(0, pl.m_grabBeatLeft / ArchGrab_BeatTime(stacks), 1);
	vector bar = center + [-w * 0.5f, cell * 1.5f + 18];
	drawfill(bar - [2, 2], [w + 4, 12], [0, 0, 0], 0.6f, DRAWFLAG_NORMAL);
	drawfill(bar, [w * left, 8], [1, 1, 1], 1.0f, DRAWFLAG_NORMAL);
	if (GRABINFO_BEAT(info) > 0i) {
		bool matched = (lastPrey != 0i && (lastArch == lastPrey || lastArch == 0i));
		ArchHud_Text(bar + [w * 0.5f, 28], matched ? "MATCHED" : "NO MATCH", 20,
			matched ? ARCHHUD_PREY : ARCHHUD_ARCH, 1.0f);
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
		ArchHud_DrawGame(pl, mid);
		return;
	}
	ArchHud_DrawCharge(pl, mid);
	if (pl.m_doomInfo) {
		vector at = [mid[0], g_hudmins[1] + g_hudres[1] * 0.2f];
		ArchHud_DoomNumber(at, ARCHDOOM_COUNT(pl.m_doomInfo), 96);
	}
}
#endif
