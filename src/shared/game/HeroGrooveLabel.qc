/* Overhead callout when a player commits a Groove Action. Render-only. */
#ifdef CLIENT
var float autocvar_cg_grooveLabel = 1;
/* 0 hides the callout over your own hero in third person. */
var float autocvar_cg_grooveLabelSelf = 1;

/* Open and close (sokky, 2027-01-01, after PSO's windows): a thin upright
 * sliver 1.5x the text's height shrinks to the text's height, then widens to
 * full width; closing squashes to a horizontal sliver. */
#define HERO_GROOVE_LABEL_OPEN_TALL	0.08f	/* sliver: 1.5x tall to 1x */
#define HERO_GROOVE_LABEL_OPEN_WIDE	0.10f	/* then out to full width */
#define HERO_GROOVE_LABEL_CLOSE		0.12f	/* full height to nothing */
#define HERO_GROOVE_LABEL_SLIVER_TALL	1.5f	/* of the text's height */
#define HERO_GROOVE_LABEL_BAR		0.06f	/* sliver width, of the full text */
/* Units above the player origin. Hero hulls are taller than the visible models,
 * so heroes override "groove_label_height" instead of using the hull top. */
#define HERO_GROOVE_LABEL_HEIGHT	26
/* Closer than this the camera is inside the hero: a first-person view. */
#define HERO_GROOVE_LABEL_NEAR		32
/* The callout uses the Groove gauge / Doom number lettering (sokky,
 * 2027-01-01): Helvetica Neue 97 Black Condensed Oblique, the face of the
 * HUD's EX count and of the Doom number, black with a white outline like Doom.
 * GrooveNumber.otf is that face cut down to digits, so the callout loads
 * GrooveText.otf, the whole face with the slant baked in (drawstring ignores
 * the font matrix that slants the HUD copy), as FONT_GROOVETEXT. */
#define HERO_GROOVE_LABEL_SIZE		30	/* cell height in a 1080 line view */
#define HERO_GROOVE_LABEL_MIN_SIZE	20
#define HERO_GROOVE_LABEL_FILL		[0, 0, 0]
#define HERO_GROOVE_LABEL_EDGE		[1, 1, 1]

/** Groove gauge lettering: fill colour with a ring of edge colour around it.
 * pos is the top left corner of the text. Shared with the Doom number. */
void
HeroGrooveLabel_DrawLettering(vector pos, string text, vector cell, vector fill, vector edge, float alpha)
{
	float width = max(1.5f, cell[1] * 0.05f);

	/* drawfont is the caller's: GrooveNumber.otf holds only the digits */
	pos[2] = 0;
	for (float i = 0; i < 16; i++) {
		float turn = i * (6.2831853f / 16);
		drawstring(pos + [cos(turn), sin(turn)] * width, text, cell, edge, alpha, DRAWFLAG_NORMAL);
	}
	drawstring(pos, text, cell, fill, alpha, DRAWFLAG_NORMAL);
}

static float
HeroGrooveLabel_Ease(float t)
{
	t = bound(0, t, 1);
	return 1 - (1 - t) * (1 - t);
}

/** Open/close stretch of the callout: [width, height] as parts of full size. */
vector
HeroGrooveLabel_Stretch(float shown, float left)
{
	float tall = HeroGrooveLabel_Ease(shown / HERO_GROOVE_LABEL_OPEN_TALL);
	float wide = HeroGrooveLabel_Ease((shown - HERO_GROOVE_LABEL_OPEN_TALL) / HERO_GROOVE_LABEL_OPEN_WIDE);
	vector stretch;
	stretch[0] = HERO_GROOVE_LABEL_BAR + (1 - HERO_GROOVE_LABEL_BAR) * wide;
	stretch[1] = HERO_GROOVE_LABEL_SLIVER_TALL + (1 - HERO_GROOVE_LABEL_SLIVER_TALL) * tall;
	if (left < HERO_GROOVE_LABEL_CLOSE) {
		stretch[1] *= HeroGrooveLabel_Ease(left / HERO_GROOVE_LABEL_CLOSE);
	}
	return stretch;
}

/** On-screen height of the callout, so the Doom number can sit above it. */
float
HeroGrooveLabel_Size(void)
{
	return rint(max(HERO_GROOVE_LABEL_MIN_SIZE, HERO_GROOVE_LABEL_SIZE * g_hudres[1] / 1080));
}

string
HeroGrooveLabel_Text(int kind)
{
	switch (kind) {
	case HERO_GROOVE_ACTION_DOUBLE_LASER:
		return "DOUBLE LASERS";
	case HERO_GROOVE_ACTION_EX_PULSE:
		return "EX PULSE";
	case HERO_GROOVE_ACTION_DRIVE_PULSE:
		return "DRIVE PULSE";
	case HERO_GROOVE_ACTION_RAGE_INSTALL:
		return "RAGE INSTALL";
	case HERO_GROOVE_ACTION_PIERCING_MAGNUM:
		return "PIERCING MAGNUM";
	case HERO_GROOVE_ACTION_TETHER_KNIFE:
		return "TETHER KNIFE";
	case HERO_GROOVE_ACTION_SEISMIC_VAULT:
		return "SEISMIC VAULT";
	case HERO_GROOVE_ACTION_PSYCHO_NOVA:
		return "PSYCHO NOVA";
	case HERO_GROOVE_ACTION_GRAVITY_WELL:
		return "GRAVITY WELL";
	}
	return "GROOVE ACTION";
}

/* Called after each network read; a fresh entity adopts the counter silently
 * so entering the PVS never replays an old action. */
void
HeroGrooveLabel_Receive(ncPlayer pl, float isNew)
{
	if (pl.m_heroGrooveActionSequence == pl.m_grooveLabelSeenSequence) return;
	pl.m_grooveLabelSeenSequence = pl.m_heroGrooveActionSequence;
	if (isNew || pl.m_heroGrooveActionSequence == 0) return;
	pl.m_grooveLabelKind = pl.m_heroGrooveActionKind;
	pl.m_grooveLabelUntil = cltime + HERO_GROOVE_LABEL_TIME;
}

/* predraw: remember where this view rendered the player. 2D happens later. */
void
HeroGrooveLabel_Queue(ncPlayer pl, vector drawOrigin, bool visible)
{
	pl.m_grooveLabelDrawTime = cltime;
	pl.m_grooveLabelOrigin = drawOrigin;
	pl.m_grooveLabelVisible = visible;
}

/* Returns true when the label reached the screen in the current view. */
bool
HeroGrooveLabel_Draw(ncPlayer pl)
{
	if (!autocvar_cg_grooveLabel || cltime >= pl.m_grooveLabelUntil) return (false);
	/* Only players the current view actually rendered this frame. */
	if (pl.m_grooveLabelDrawTime != cltime || !pl.m_grooveLabelVisible) return (false);
	/* Your own callout only makes sense from the third-person camera. */
	if (pl.entnum == player_localnum + 1
	    && (!autocvar_cg_grooveLabelSelf || autocvar_pm_thirdPerson != TRUE)) return (false);
	if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)
	    || pl.GetRenderMode() == RM_DONTRENDER) return (false);

	float height = pl.GetDefFloat("groove_label_height");
	if (height <= 0) height = HERO_GROOVE_LABEL_HEIGHT;
	if (pl.scale > 0) height *= pl.scale;
	vector head = pl.m_grooveLabelOrigin + [0, 0, height];
	vector camera = g_view.GetCameraOrigin();
	makevectors(g_view.GetCameraAngle());
	if (vlen(head - camera) < HERO_GROOVE_LABEL_NEAR) return (false);
	if (normalize(head - camera) * v_forward <= 0) return (false);
	/* Never reveal a player through world geometry. */
	traceline(camera, head, MOVE_WORLDONLY, pl);
	if (trace_fraction < 1.0) return (false);

	string text = HeroGrooveLabel_Text(pl.m_grooveLabelKind);
	float left = pl.m_grooveLabelUntil - cltime;
	vector stretch = HeroGrooveLabel_Stretch(HERO_GROOVE_LABEL_TIME - left, left);
	if (stretch[1] <= 0) return (true);
	float size = HeroGrooveLabel_Size();
	vector cell = [size * stretch[0], size * stretch[1]];
	vector pos = project(head);
	drawfont = Font_GetID(FONT_GROOVETEXT);
	/* grows from the middle of where the full text sits */
	pos[0] = rint(pos[0] - stringwidth(text, false, cell) * 0.5f);
	pos[1] = rint(pos[1] - size * 0.5f - cell[1] * 0.5f);
	HeroGrooveLabel_DrawLettering(pos, text, cell, HERO_GROOVE_LABEL_FILL, HERO_GROOVE_LABEL_EDGE, 1.0f);
	drawfont = 0;
	return (true);
}
#endif
