/*
 * Copyright (c) 2026 Vera Visions LLC.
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

/* Framework always-on spectator HUD chrome.

   Drawn for every ncSpectator from src/client/hud.qc HUD_DrawSpectator()
   (before the game's hud.dat extension), so every game inherits it.

   Layout follows Counter-Strike spectator conventions: a thin dark top bar
   (match timer + team scores, right-aligned) and a thin dark bottom bar
   (compact key hints on the left, the watched player's name centered,
   camera mode label on the right). A free-roam-only crosshair sits in the
   middle.

   Typography uses Trade Gothic (Franklin Gothic Medium stand-in per the
   project's CEF menu convention) via FONT_SPEC / FONT_SPEC_HINT.

   This is a pure draw module: it reads existing client-side state via the
   CLPF_spectating_* accessors, serverkeys and Util_GetTime(), and never
   mutates spectator state or handles input. Everything is anchored to the
   letterboxed HUD rect (g_hudmins/g_hudres) so it tracks the safe HUD area
   on non-4:3 windows, mirroring HUD_Draw(). */

#define SPECHUD_BAR_COLOR	[0.0f, 0.0f, 0.0f]
#define SPECHUD_BAR_ALPHA	0.5f
#define SPECHUD_FG_COLOR	[1.0f, 1.0f, 1.0f]
#define SPECHUD_ACCENT_COLOR	[1.0f, 0.8f, 0.2f]	/* CS-style gold for timer/scores */
#define SPECHUD_NAME_COLOR	[1.0f, 0.8f, 0.2f]	/* watched player name */
#define SPECHUD_DIM_COLOR	[0.62f, 0.62f, 0.62f]	/* subtle key hints */

#define SPECHUD_PAD_X		12	/* horizontal text inset from the bar edges */
#define SPECHUD_BAR_VPAD	6	/* vertical text inset, sets the bar height */

/** Vertical text position that centers a glyph of fontHeight in a bar. */
static float
Spectator_BarTextY(float barY, float barHeight, float fontHeight)
{
	return barY + ((barHeight - fontHeight) / 2);
}

/** Top bar: match timer + team scores (right-aligned). */
static void
Spectator_DrawTopBar(vector hudMins, vector hudSize)
{
	float lineHeight = Font_GetHeight(FONT_SPEC);
	float barHeight = lineHeight + (SPECHUD_BAR_VPAD * 2);
	float barY = hudMins[1];
	float textY = Spectator_BarTextY(barY, barHeight, lineHeight);

	if (serverinfo.GetString("mode") == "duel" && ArenaViewInfo_String("arena_state") == "WARMUP") {
		float labelWidth = Font_StringWidth("WARMUP", true, FONT_SPEC);
		Font_DrawText_RGBA([hudMins[0] + (hudSize[0] - labelWidth) / 2, textY],
			"WARMUP", SPECHUD_FG_COLOR, 1.0f, FONT_SPEC);
		return;
	}

	/* the bar chrome itself */
	drawfill([hudMins[0], barY], [hudSize[0], barHeight], SPECHUD_BAR_COLOR, SPECHUD_BAR_ALPHA, DRAWFLAG_NORMAL);

	/* timer, right-aligned */
	string timeStr = Util_GetTime();
	float timeWidth = Font_StringWidth(timeStr, true, FONT_SPEC);
	float timeX = hudMins[0] + hudSize[0] - SPECHUD_PAD_X - timeWidth;
	Font_DrawText_RGBA([timeX, textY], timeStr, SPECHUD_ACCENT_COLOR, 1.0f, FONT_SPEC);

	/* per-team scores, sitting to the left of the timer (teams only) */
	int teamCount = (int)serverkeyfloat("teams");

	if (teamCount > 0) {
		string scoreLine = "";

		for (int t = 1; t <= teamCount; t++) {
			string teamName = serverkey(sprintf("team_%i", t));
			int teamScore = (int)serverkeyfloat(sprintf("teamscore_%i", t));
			string entry;

			if (STRING_SET(teamName)) {
				entry = sprintf("%s %i", teamName, teamScore);
			} else {
				entry = sprintf("T%i %i", t, teamScore);
			}

			scoreLine = STRING_SET(scoreLine) ? sprintf("%s   %s", scoreLine, entry) : entry;
		}

		float scoreWidth = Font_StringWidth(scoreLine, true, FONT_SPEC);
		float scoreX = timeX - 24 - scoreWidth;
		Font_DrawText_RGBA([scoreX, textY], scoreLine, SPECHUD_ACCENT_COLOR, 1.0f, FONT_SPEC);
	}
}

/** The key (or, after controller input, the controller button) bound to
 * a command, short enough for the hint bar: "MOUSE1", "RT"; "" if none. */
static string
Spectator_HintKey(string cmd, bool pad)
{
	int n = (int)tokenize(findkeysforcommand(cmd));

	for (int i = 0i; i < n; i++) {
		string k = keynumtostring(stof(argv(i)));
		bool isPad = (substring(k, 0, 3) == "GP_");

		if (isPad != pad)
			continue;
		if (!pad)
			return k;

		switch (k) {
		case "GP_RTRIGGER": return "RT";
		case "GP_LTRIGGER": return "LT";
		case "GP_RSHOULDER": return "RB";
		case "GP_LSHOULDER": return "LB";
		case "GP_LTHUMB": return "L3";
		case "GP_RTHUMB": return "R3";
		default: return substring(k, 3, -1);
		}
	}

	return "";
}

/** The hint line, following the device the player used last (in_lastdevice:
 * an engine without it reads 0, keyboard and mouse). The zoom and free camera
 * keys are fixed, see CSQC_InputEvent. */
static string
Spectator_HintLine(void)
{
	bool pad = (cvar("in_lastdevice") == 1);
	string next = Spectator_HintKey("+attack", pad);
	string prev = Spectator_HintKey("+hero_tool", pad);
	string freeKey = pad ? "X" : "C";

	if (prev == "")
		prev = Spectator_HintKey("+attack2", pad);
	if (next == "")
		next = "?";
	if (prev == "")
		prev = "?";

	if (CLPF_spectating_Mode() == SPECMODE_FREE) {
		string up = Spectator_HintKey("+jump", pad);
		string down = Spectator_HintKey("+duck", pad);

		return sprintf("%s/%s Up/Down   %s Follow", up == "" ? "?" : up, down == "" ? "?" : down, freeKey);
	}

	return sprintf("%s/%s Player   %s Zoom   %s Free Cam", next, prev, pad ? "LB/RB" : "Wheel", freeKey);
}

/** Bottom bar: compact key hints (left), watched name (center), mode (right). */
static void
Spectator_DrawBottomBar(vector hudMins, vector hudSize)
{
	ncSpectatorMode_t specMode = CLPF_spectating_Mode();
	string modeLabel = CLPF_spectating_LocalizedMode();

	float lineHeight = Font_GetHeight(FONT_SPEC);
	float hintHeight = Font_GetHeight(FONT_SPEC_HINT);
	float barHeight = lineHeight + (SPECHUD_BAR_VPAD * 2);
	float barY = hudMins[1] + hudSize[1] - barHeight;
	float textY = Spectator_BarTextY(barY, barHeight, lineHeight);

	/* the bar chrome itself */
	drawfill([hudMins[0], barY], [hudSize[0], barHeight], SPECHUD_BAR_COLOR, SPECHUD_BAR_ALPHA, DRAWFLAG_NORMAL);

	/* compact key hints, left-aligned in the smaller hint font */
	string hintLine = Spectator_HintLine();
	float hintY = Spectator_BarTextY(barY, barHeight, hintHeight);
	Font_DrawText_RGBA([hudMins[0] + SPECHUD_PAD_X, hintY], hintLine, SPECHUD_DIM_COLOR, 1.0f, FONT_SPEC_HINT);

	/* watched player name, centered (free-roam isn't tracking anyone) */
	if (specMode != SPECMODE_FREE) {
		string nameStr = CLPF_spectating_Name();
		float nameWidth = Font_StringWidth(nameStr, true, FONT_SPEC);
		float nameX = hudMins[0] + (hudSize[0] / 2) - (nameWidth / 2);
		Font_DrawText_RGBA([nameX, textY], nameStr, SPECHUD_NAME_COLOR, 1.0f, FONT_SPEC);
	}

	/* camera mode label, right-aligned */
	float modeWidth = Font_StringWidth(modeLabel, true, FONT_SPEC);
	float modeX = hudMins[0] + hudSize[0] - SPECHUD_PAD_X - modeWidth;
	Font_DrawText_RGBA([modeX, textY], modeLabel, SPECHUD_FG_COLOR, 1.0f, FONT_SPEC);
}

/** Observer crosshair, only in free-roam (SPECMODE_FREE). */
static void
Spectator_DrawCrosshair(vector hudMins, vector hudSize)
{
	if (CLPF_spectating_Mode() != SPECMODE_FREE) {
		return;
	}

	vector crossPos = hudMins + (hudSize / 2);
	crossPos[0] -= Font_StringWidth("+", false, FONT_SPEC) / 2;
	crossPos[1] -= Font_GetHeight(FONT_SPEC) / 2;
	Font_DrawText_RGBA(crossPos, "+", SPECHUD_FG_COLOR, 1.0f, FONT_SPEC);
}

/* The watched player's heart follows the game HUD's own health icon
   (bulwark-engine data/panorama/scripts/web/hud.js HpBox): the heart,
   tinted blue at full health and white below it; the broken heart at 1 HP,
   pulsing red once a second; the cross when dead; and a 0.5 s shake that
   flashes red on the first fifth whenever their health drops. The art is the
   HUD's own (nuclide base/data/web/hud/assets), rasterised to gfx/spechud. */
#define SPECHUD_HP_FULL	"gfx/spechud/hp_full.png"
#define SPECHUD_HP_LOW	"gfx/spechud/hp_low.png"
#define SPECHUD_HP_DEAD	"gfx/spechud/hp_dead.png"
#define SPECHUD_HP_SIZE	35	/* the HUD's heart at its 1080-line stage */
#define SPECHUD_SHAKE_TIME	0.5
#define SPECHUD_SHAKE_PX	10

static float g_specHpEnt;
static float g_specHpLast;
static float g_specHpShakeEnd;

/** TF2-style plate for the player being watched, low in the middle of the
 * screen: the HUD's health heart and their name. Drawn in the chase and
 * first-person modes, not in free cam. */
static void
Spectator_DrawTargetPlate(vector hudMins, vector hudSize)
{
	if (CLPF_spectating_Mode() == SPECMODE_FREE)
		return;

	ncSpectator spec = (ncSpectator)pSeat->m_ePlayer;

	if (!spec || spec.m_spectatingEntity <= 0)
		return;

	string nameStr = getplayerkeyvalue(spec.m_spectatingEntity - 1, "name");

	if (!STRING_SET(nameStr))
		return;

	ncPlayer target = (ncPlayer)findfloat(world, ::entnum, spec.m_spectatingEntity);
	float hp = 0;
	float hpMax = 0;

	if (target) {
		hp = rint(max(0, target.health));
		/* max_health isn't networked; the hero decl sets it at spawn */
		if (STRING_SET(target.declclass))
			hpMax = stof(EntityDef_GetKeyValue(target.declclass, "max_health"));
		if (hpMax <= 0)
			hpMax = max(100, hp);
	}

	/* a new target starts without a shake */
	if (g_specHpEnt != spec.m_spectatingEntity) {
		g_specHpEnt = spec.m_spectatingEntity;
		g_specHpLast = hp;
		g_specHpShakeEnd = 0;
	}
	if (hp < g_specHpLast)
		g_specHpShakeEnd = time + SPECHUD_SHAKE_TIME;
	g_specHpLast = hp;

	float scale = max(0.7f, hudSize[1] / 1080);
	float heartSize = rint(SPECHUD_HP_SIZE * scale);
	float lineHeight = Font_GetHeight(FONT_SPEC);
	float nameWidth = Font_StringWidth(nameStr, true, FONT_SPEC);
	float gap = SPECHUD_PAD_X / 2;
	float panelHeight = max(heartSize, lineHeight) + (SPECHUD_BAR_VPAD * 2);
	float panelWidth = SPECHUD_PAD_X + heartSize + gap + nameWidth + SPECHUD_PAD_X;
	vector panelPos = hudMins + [rint((hudSize[0] - panelWidth) / 2), rint(hudSize[1] * 0.84) - panelHeight];

	drawfill(panelPos, [panelWidth, panelHeight], SPECHUD_BAR_COLOR, SPECHUD_BAR_ALPHA, DRAWFLAG_NORMAL);

	vector heartPos = panelPos + [SPECHUD_PAD_X, rint((panelHeight - heartSize) / 2)];
	float shakeLeft = g_specHpShakeEnd - time;
	vector tint = [1, 1, 1];
	string pic = SPECHUD_HP_FULL;

	if (hp <= 0) {
		/* the HUD draws the cross 1.45x the heart, centred the same */
		float deadSize = rint(heartSize * 50.87 / 35);
		heartPos -= [rint(7.38 * heartSize / 35), rint(8.87 * heartSize / 35)];
		drawpic(heartPos, SPECHUD_HP_DEAD, [deadSize, deadSize], tint, 1.0f, DRAWFLAG_NORMAL);
	} else {
		if (hp == 1) {
			pic = SPECHUD_HP_LOW;
			/* hud.js hpLowPulseBucket: a 1 Hz sine in five steps */
			if (shakeLeft <= 0) {
				float bucket = rint(((sin(time * M_PI * 2) + 1) * 0.5) * 4);
				if (bucket > 0)
					tint = [1, 1.0f - (bucket * 0.1875f), 1.0f - (bucket * 0.1875f)];
			}
		} else if (hp >= hpMax && shakeLeft <= 0) {
			tint = [0.302f, 0.6f, 1.0f];	/* #4d99ff */
		}

		if (shakeLeft > 0) {
			float shakePx = SPECHUD_SHAKE_PX * scale * (shakeLeft / SPECHUD_SHAKE_TIME);
			heartPos += [rint((random() * 2 - 1) * shakePx), rint((random() * 2 - 1) * shakePx)];
			if (shakeLeft > SPECHUD_SHAKE_TIME * 0.8)
				tint = [1, 0, 0];
		}

		drawpic(heartPos, pic, [heartSize, heartSize], tint, 1.0f, DRAWFLAG_NORMAL);
	}

	vector namePos = panelPos + [SPECHUD_PAD_X + heartSize + gap, rint((panelHeight - lineHeight) / 2)];
	Font_DrawText_RGBA(namePos, nameStr, SPECHUD_FG_COLOR, 1.0f, FONT_SPEC);
}

/** Entry point: draws the framework spectator chrome for the local observer.
 * Which parts draw is set by the cvars in spectatorhud_cvars.qc. */
void
Spectator_DrawHUD(void)
{
	vector hudMins = g_hudmins;
	vector hudSize = g_hudres;

	if (autocvar_cl_spectatorBars) {
		Spectator_DrawTopBar(hudMins, hudSize);
		Spectator_DrawBottomBar(hudMins, hudSize);
	}

	if (autocvar_cl_spectatorPlate)
		Spectator_DrawTargetPlate(hudMins, hudSize);

	if (autocvar_cl_spectatorCrosshair)
		Spectator_DrawCrosshair(hudMins, hudSize);
}
