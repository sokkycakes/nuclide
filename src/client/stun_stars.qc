/* Guard Break stun stars: a ring of small spinning stars circling over a
 * stunned hero's head, so opponents can read the opening from a distance
 * (TF2 shows a stars effect on control-stunned players). Original geometry:
 * flat five-point stars drawn as camera-facing polygons, no textures.
 * Queued from ncPlayer::predraw, drawn in renderscene like arch_boss_eyes.qc.
 */
#define STUNSTARS_COUNT 4
#define STUNSTARS_RADIUS 9.0f   /* ring radius around the head */
#define STUNSTARS_LIFT 11.0f    /* ring height above the head bone */
#define STUNSTARS_SIZE 2.6f     /* outer radius of one star */
#define STUNSTARS_SPEED 200.0f  /* ring rotation, degrees per second */
#define STUNSTARS_FADE 0.25f    /* fade in at the start and out at the end */

entity ssPlayers[128];
vector ssCenter[128];
float ssAlpha[128];
int ssCount;

/* Caller (ncPlayer::predraw) only queues heroes in a Guard Break stun. */
bool
StunStars_Visible(ncPlayer pl)
{
	return pl.health > 0 && pl.m_stilettoPunishTime > 0.0f && pl.modelindex
	    && !pl.HasVFlags(VFL_FAKESPEC) && pl.GetRenderMode() != RM_DONTRENDER;
}

/* Head socket for the hero rigs: CSO Biped (Collier), Smash/Metroid rigs
 * (Juliet, Vagrant) and the UE-style Clazy rig. */
static float
StunStars_HeadTag(ncPlayer pl)
{
	float tag = gettagindex(pl, "Bip01 Head");
	if (tag <= 0) tag = gettagindex(pl, "Head");
	if (tag <= 0) tag = gettagindex(pl, "head");
	return tag;
}

void
StunStars_Queue(ncPlayer pl, vector drawOrigin, bool visible)
{
	if (!visible || !StunStars_Visible(pl) || ssCount >= 128) {
		return;
	}
	vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
	vector center;
	float tag = StunStars_HeadTag(pl);
	if (tag > 0) {
		vector savedOrigin = pl.origin;
		pl.origin = drawOrigin;
		center = gettaginfo(pl, tag);
		pl.origin = savedOrigin;
		/* gettaginfo omits entity scale; scale the offset about the origin. */
		float modelScale = pl.scale == 0 ? 1 : pl.scale;
		center = drawOrigin + (center - drawOrigin) * modelScale;
	} else {
		center = drawOrigin + [0, 0, pl.maxs[2] - 6.0f];
	}
	v_forward = savedForward; v_right = savedRight; v_up = savedUp;

	/* The stun timer counts down; only the end of the lock is known, so
	 * fade in on a per-player clock and out on the time left. */
	float alpha = bound(0.0f, pl.m_stilettoPunishTime / STUNSTARS_FADE, 1.0f);
	for (int i = 0; i < ssCount; i++) {
		if (ssPlayers[i] == pl) {
			return;
		}
	}
	ssPlayers[ssCount] = pl;
	ssCenter[ssCount] = center + [0, 0, STUNSTARS_LIFT];
	ssAlpha[ssCount] = alpha;
	ssCount++;
}

static void
StunStars_Tri(vector a, vector b, vector c, vector rgb, float alpha)
{
	R_BeginPolygon("textures/vfx/stun_star", 0, 0);
	R_PolygonVertex(a, [0, 0], rgb, alpha);
	R_PolygonVertex(b, [0, 0], rgb, alpha);
	R_PolygonVertex(c, [0, 0], rgb, alpha);
	R_EndPolygon();
}

static void
StunStars_DrawStar(vector c, vector right, vector up, float size, float spin, vector rgb, float alpha)
{
	vector pts[10];
	for (int k = 0; k < 10; k++) {
		float r = (k & 1) ? size * 0.45f : size;
		float a = (spin + k * 36.0f) * (MATH_PI / 180.0f);
		pts[k] = c + right * (sin(a) * r) + up * (cos(a) * r);
	}
	for (int k = 0; k < 10; k++) {
		StunStars_Tri(c, pts[k], pts[(k + 1) % 10], rgb, alpha);
	}
}

void
StunStars_Render(void)
{
	if (!ssCount) {
		return;
	}
	vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
	makevectors(getproperty(VF_ANGLES));
	vector right = v_right, up = v_up, fwd = v_forward;
	v_forward = savedForward; v_right = savedRight; v_up = savedUp;

	for (int i = 0; i < ssCount; i++) {
		ncPlayer pl = (ncPlayer)ssPlayers[i];
		if (!pl || wasfreed(pl)) {
			continue;
		}
		float alpha = ssAlpha[i];
		/* Each player's ring is offset by entnum so stunned heroes side by
		 * side don't spin in lockstep. */
		float ringBase = cltime * STUNSTARS_SPEED + pl.entnum * 47.0f;
		for (int s = 0; s < STUNSTARS_COUNT; s++) {
			float ang = (ringBase + s * (360.0f / STUNSTARS_COUNT)) * (MATH_PI / 180.0f);
			float bob = sin(cltime * 5.0f + s * 1.7f) * 1.2f;
			vector p = ssCenter[i] + [cos(ang) * STUNSTARS_RADIUS, sin(ang) * STUNSTARS_RADIUS, bob];
			float spin = cltime * 240.0f + s * 50.0f;
			/* Dark rim behind a bright gold star, then a pale core, each a
			 * hair nearer the camera so the layers never z-fight. */
			StunStars_DrawStar(p + fwd * 0.15f, right, up, STUNSTARS_SIZE * 1.35f, spin, [0.35f, 0.18f, 0.0f], alpha * 0.85f);
			StunStars_DrawStar(p, right, up, STUNSTARS_SIZE, spin, [1.0f, 0.82f, 0.18f], alpha);
			StunStars_DrawStar(p - fwd * 0.15f, right, up, STUNSTARS_SIZE * 0.45f, spin, [1.0f, 0.98f, 0.8f], alpha);
		}
	}
	ssCount = 0;
}

__wrap void clearscene(void) { ssCount = 0; prior(); }
__wrap void renderscene(void) { StunStars_Render(); prior(); }
