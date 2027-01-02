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

vector
Cross_GetPos(vector sizeXY)
{
	vector crossPos;

	/* with aim converge, third-person shots go to the centre of the screen */
	if (autocvar_pm_thirdPerson == false || autocvar_pm_thirdPersonAimConverge) {
		crossPos = g_hudmins + (g_hudres / 2) + [-(sizeXY[0]/2),-(sizeXY[1]/2)];
		crossPos[0] = rint(crossPos[0]);
		crossPos[1] = rint(crossPos[1]);

		/* terrible hack to deal with engine's bad autoscale positioning */
		if (cvar("vid_conautoscale") > 1) {
			crossPos[0] -= 0.25f;
			crossPos[1] -= 0.25f;
		}
	} else {
		vector vecSrc;
		vector vecDst;
		ncPlayer pl = (ncPlayer)pSeat->m_ePlayer;

		vecSrc = pSeat->m_vecPredictedOrigin + pSeat->m_ePlayer.view_ofs;
		makevectors(view_angles);
		vecDst = (vecSrc + v_forward * 4096);
		traceline(vecSrc, vecDst, MOVE_NORMAL, pSeat->m_ePlayer);
		crossPos = project(trace_endpos) + [-(sizeXY[0]/2),-(sizeXY[1]/2)];
		crossPos[0] = rint(crossPos[0]);
		crossPos[1] = rint(crossPos[1]);
	}

	return (crossPos);
}

void
Cross_Draw(string materialPath, vector sizeXY)
{
	Cross_DrawSubRGBA(materialPath, sizeXY, [0,0], [1,1], [1.0f, 1.0f, 1.0f], 1.0f);
}

void
Cross_DrawRGB(string materialPath, vector sizeXY, vector colorRGB)
{
	Cross_DrawSubRGBA(materialPath, sizeXY, [0,0], [1,1], colorRGB, 1.0f);
}

void
Cross_DrawRGBA(string materialPath, vector sizeXY, vector colorRGB, float alphaValue)
{
	Cross_DrawSubRGBA(materialPath, sizeXY, [0,0], [1,1], colorRGB, alphaValue);
}

void
Cross_DrawSub(string materialPath, vector sizeXY, vector sourcePosXY, vector sourceSizeXY)
{
	Cross_DrawSubRGBA(materialPath, sizeXY, sourcePosXY, sourceSizeXY, [1.0f, 1.0f, 1.0f], 1.0f);
}

void
Cross_DrawSubRGB(string materialPath, vector sizeXY, vector sourcePosXY, vector sourceSizeXY, vector colorRGB)
{
	Cross_DrawSubRGBA(materialPath, sizeXY, sourcePosXY, sourceSizeXY, colorRGB, 1.0f);
}

void
Cross_DrawSubRGBA(string materialPath, vector sizeXY, vector sourcePosXY, vector sourceSizeXY, vector colorRGB, float alphaValue)
{
	vector crossPos = Cross_GetPos(sizeXY);

	if (autocvar_pm_thirdPerson == false) {
		drawsubpic(crossPos, sizeXY, materialPath, sourcePosXY, sourceSizeXY, colorRGB, alphaValue, DRAWFLAG_NORMAL);
	} else {
		drawsubpic(crossPos, sizeXY, materialPath, sourcePosXY, sourceSizeXY, colorRGB, alphaValue, DRAWFLAG_NORMAL);
	}
}

/* 3 seconds in 1/30 steps covers every fuse in use */
#define CROSS_ARC_STEP		(1 / 30)
#define CROSS_ARC_TIME		3

string
Cross_ArcProjectile(void)
{
	ncPlayer pl = (ncPlayer)pSeat->m_ePlayer;

	if (autocvar_pm_thirdPerson != TRUE || g_view.GetViewMode() != VIEWMODE_FPS)
		return "";
	if (!pl || !is.Player(pl) || pl.IsFakeSpectator() || pl.IsDead() || pl.vehicle || !pl.m_activeWeapon)
		return "";

	return pl.m_activeWeapon.GetDefString("crosshair_projectile");
}

/* First point the projectile touches, or where its fuse runs out. Sweeps the
 * box around the whole projectile, like ncProjectile's rotate_collision_bounds:
 * a long one touches things well ahead of its origin. */
static vector
Cross_ArcLanding(string projectileDef)
{
	ncPlayer pl = (ncPlayer)pSeat->m_ePlayer;
	vector start = pSeat->m_vecPredictedOrigin + pl.view_ofs;
	vector dir = anglesToForward(pSeat->m_vecThirdPersonAim);
	vector vel = dir * stof(EntityDef_GetKeyValue(projectileDef, "velocity"));
	float size = stof(EntityDef_GetKeyValue(projectileDef, "modelscale"));
	vector far = stov(EntityDef_GetKeyValue(projectileDef, "maxs")) * (size > 0 ? size : 1);
	vector nose = dir * far[0];
	vector boxMin, boxMax;
	float grav = pl.m_activeWeapon.GetDefFloat("crosshair_gravity");
	float fuse = stof(EntityDef_GetKeyValue(projectileDef, "fuse"));
	vector from = start;
	vector to;

	grav = (grav > 0 ? grav : 1) * serverkeyfloat("sv_gravity");
	fuse = (fuse > 0) ? min(fuse, CROSS_ARC_TIME) : CROSS_ARC_TIME;

	for (int i = 0; i < 3; i++) {
		boxMin[i] = min(0, nose[i]) - far[2];
		boxMax[i] = max(0, nose[i]) + far[2];
	}

	for (float t = CROSS_ARC_STEP; t <= fuse; t += CROSS_ARC_STEP) {
		to = start + vel * t;
		/* the engine adds gravity before each move, 72 times a second */
		to[2] -= 0.5 * grav * t * (t + 1 / 72);
		tracebox(from, boxMin, boxMax, to, MOVE_NORMAL, pl);
		if (trace_fraction < 1 || trace_startsolid) {
			/* mark the tip, on whatever it runs into */
			from = trace_endpos;
			traceline(from, from + nose, MOVE_NORMAL, pl);
			return trace_endpos;
		}
		from = to;
	}
	return from + nose;
}

static vector
Cross_EngineColor(void)
{
	string col = cvar_string("crosshaircolor");
	vector rgb = [1, 1, 1];

	if (substring(col, 0, 1) == "#")
		col = strcat("0x", substring(col, 1, -1));

	if (strtolower(substring(col, 0, 2)) == "0x") {
		int hex = (int)stof(col);
		rgb[0] = (float)((hex >> 16i) & 255i) / 255;
		rgb[1] = (float)((hex >> 8i) & 255i) / 255;
		rgb[2] = (float)(hex & 255i) / 255;
	} else if (tokenize(col) == 3) {
		rgb[0] = bound(0, stof(argv(0)), 255) / 255;
		rgb[1] = bound(0, stof(argv(1)), 255) / 255;
		rgb[2] = bound(0, stof(argv(2)), 255) / 255;
	}
	return rgb;
}

/* The engine can only draw its crosshair in the centre, so draw the same shapes
 * from the same cvars (Bulwark r_scene.c draw_crosshair) at c, scaled by
 * sizeScale and with its alpha multiplied by alphaScale. */
static void
Cross_DrawEngineStyle(vector c, float sizeScale, float alphaScale)
{
	float style = cvar("crosshair");
	float alphaValue = bound(0, cvar("crosshairalpha"), 1) * bound(0, alphaScale, 1);
	float arm = cvar("crosshairsize");
	string image = cvar_string("crosshairimage");
	vector rgb = Cross_EngineColor();
	float t, h, gap;

	if (style <= 0 || alphaValue <= 0)
		return;
	if (arm <= 0)
		arm = 8;
	arm = max(2, arm * sizeScale);
	if (STRING_SET(image)) {
		drawpic(c - [arm, arm], image, [arm * 2, arm * 2], [1,1,1], alphaValue, DRAWFLAG_NORMAL);
		return;
	}

	t = max(1, rint(arm / 8));
	h = t / 2;
	gap = rint(arm * 0.4);
	c = [rint(c[0]), rint(c[1])];
	style = (style - 1) % 6;

	switch (style) {
	case 0: /* plus */
		drawfill(c - [arm, h], [arm * 2, t], rgb, alphaValue, DRAWFLAG_NORMAL);
		drawfill(c - [h, arm], [t, arm - h], rgb, alphaValue, DRAWFLAG_NORMAL);
		drawfill(c + [-h, h], [t, arm - h], rgb, alphaValue, DRAWFLAG_NORMAL);
		break;
	case 2: /* dot */
		drawfill(c - [t * 1.5, t * 1.5], [t * 3, t * 3], rgb, alphaValue, DRAWFLAG_NORMAL);
		break;
	case 1: /* open plus */
	case 3: /* open plus and dot */
		drawfill(c - [arm, h], [arm - gap, t], rgb, alphaValue, DRAWFLAG_NORMAL);
		drawfill(c + [gap, -h], [arm - gap, t], rgb, alphaValue, DRAWFLAG_NORMAL);
		drawfill(c - [h, arm], [t, arm - gap], rgb, alphaValue, DRAWFLAG_NORMAL);
		drawfill(c + [-h, gap], [t, arm - gap], rgb, alphaValue, DRAWFLAG_NORMAL);
		if (style == 3)
			drawfill(c - [h, h], [t, t], rgb, alphaValue, DRAWFLAG_NORMAL);
		break;
	case 4: /* ring */
		float n = max(12, floor(arm * 3));
		for (float i = 0; i < n; i++) {
			float ang = i * 2 * M_PI / n;
			drawfill(c + [cos(ang) * arm - h, sin(ang) * arm - h], [t, t], rgb, alphaValue, DRAWFLAG_NORMAL);
		}
		drawfill(c - [h, h], [t, t], rgb, alphaValue, DRAWFLAG_NORMAL);
		break;
	default: /* corners */
		for (float sx = -1; sx <= 1; sx += 2) {
			for (float sy = -1; sy <= 1; sy += 2) {
				drawfill(c + [sx < 0 ? -arm : gap, sy < 0 ? -arm : arm - t], [arm - gap, t], rgb, alphaValue, DRAWFLAG_NORMAL);
				drawfill(c + [sx < 0 ? -arm : arm - t, sy < 0 ? -arm : gap], [t, arm - gap], rgb, alphaValue, DRAWFLAG_NORMAL);
			}
		}
		break;
	}
}

/* The landing marker is a second, fainter crosshair; the engine keeps drawing
 * the normal one in the centre. It shrinks as the landing point gets farther
 * away: full size at cl_crossLandNear units from the throw, and never smaller
 * than cl_crossLandMinScale of it. */
var float autocvar_cl_crossLandAlpha = 0.5;
var float autocvar_cl_crossLandNear = 256;
var float autocvar_cl_crossLandMinScale = 0.5;

void
Cross_DrawArc(vector viewPos, vector viewSize)
{
	string projectileDef = Cross_ArcProjectile();
	float edge = max(8, cvar("crosshairsize"));
	ncPlayer pl;
	vector land, c;
	float dist, scale;

	if (projectileDef == "")
		return;

	pl = (ncPlayer)pSeat->m_ePlayer;
	land = Cross_ArcLanding(projectileDef);
	c = project(land);

	/* no second marker when the knife lands out of view */
	if (c[2] <= 0)
		return;

	dist = vlen(land - (pSeat->m_vecPredictedOrigin + pl.view_ofs));
	scale = bound(bound(0.05, autocvar_cl_crossLandMinScale, 1), max(1, autocvar_cl_crossLandNear) / max(1, dist), 1);

	c[0] = bound(viewPos[0] + edge, c[0], viewPos[0] + viewSize[0] - edge) + cvar("cl_crossx");
	c[1] = bound(viewPos[1] + edge, c[1], viewPos[1] + viewSize[1] - edge) + cvar("cl_crossy");
	c[2] = 0;
	Cross_DrawEngineStyle(c, scale, autocvar_cl_crossLandAlpha);
}
