/* Overhead callout when a player commits a Groove Action. Render-only. */
#ifdef CLIENT
var float autocvar_cg_grooveLabel = 1;
/* 0 hides the callout over your own hero in third person. */
var float autocvar_cg_grooveLabelSelf = 1;

#define HERO_GROOVE_LABEL_FADE		0.2f
/* Units above the player origin. Hero hulls are taller than the visible models,
 * so heroes override "groove_label_height" instead of using the hull top. */
#define HERO_GROOVE_LABEL_HEIGHT	26
/* Closer than this the camera is inside the hero: a first-person view. */
#define HERO_GROOVE_LABEL_NEAR		32
#define HERO_GROOVE_LABEL_COLOR		[1.0, 0.85, 0.3]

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
	float alpha = bound(0, (pl.m_grooveLabelUntil - cltime) / HERO_GROOVE_LABEL_FADE, 1);
	vector pos = project(head);
	pos[0] -= Font_StringWidth(text, false, FONT_SPEC) / 2;
	pos[1] -= Font_GetHeight(FONT_SPEC);
	pos[2] = 0;
	Font_DrawText_RGBA(pos + [1, 1], text, [0, 0, 0], alpha, FONT_SPEC);
	Font_DrawText_RGBA(pos, text, HERO_GROOVE_LABEL_COLOR, alpha, FONT_SPEC);
	return (true);
}
#endif
