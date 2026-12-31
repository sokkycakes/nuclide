#ifdef SERVER
/* Bullet limb hits.
 *
 * Bulwark never fills trace_surface_id, so hit regions are found here: the
 * victim's skeleton is posed on the server from its current frame and the
 * bullet's ray is tested against a capsule per bone segment. Bones are sorted
 * into hand/arm/foot/leg by name; that covers the Bip01 (CSO), UE (clazy),
 * Joker/Damus (HandL, ArmL...) and MHP3 (AL-00..03, LL-00..02) rigs.
 *
 *   hand: 1 damage, weapon locked LIMB_DISARM_HAND (2 s)
 *   arm:  1 damage, weapon locked LIMB_DISARM_ARM (1 s)
 *   foot: 1 damage, slow fading over LIMB_SLOW_FOOT (1 s)
 *   leg:  1 damage, slow fading over LIMB_SLOW_LEG (0.5 s)
 *   anything else: unchanged
 *
 * Applies to direct hits from bullets (is_bullet / guardParry projectiles,
 * see ncProjectile::_ApplyDamage) unless the def sets "limbHits" "0".
 * sv_limbHits 0 turns it off; sv_limbHits_debug 1 prints each classification.
 * "cmd limbProbe" sweeps rays at your own skeleton and prints the regions.
 */

#define LIMB_CORE 0
#define LIMB_HAND 1
#define LIMB_ARM 2
#define LIMB_FOOT 3
#define LIMB_LEG 4
#define LIMB_SKIP -1
#define LIMB_NEAR_MISS 6.0f

string
Limb_RegionName(int region)
{
	switch (region) {
	case LIMB_HAND: return "hand";
	case LIMB_ARM: return "arm";
	case LIMB_FOOT: return "foot";
	case LIMB_LEG: return "leg";
	default: return "body";
	}
}

/* sort a bone into a region by its name */
int
Limb_BoneRegion(string boneName)
{
	string n = strtolower(boneName);

	/* helpers, attachments and cloth: not body */
	if (strstrofs(n, "_sub") >= 0 || strstrofs(n, "mantle") >= 0 || strstrofs(n, "collar") >= 0
		|| strstrofs(n, "cso_") >= 0 || strstrofs(n, "cylinder") >= 0 || strstrofs(n, "skult") >= 0
		|| strstrofs(n, "eye") >= 0 || strstrofs(n, "xmas") >= 0 || strstrofs(n, "axe_") >= 0
		|| strstrofs(n, "_null") >= 0 || strstrofs(n, "_eff") >= 0 || substring(n, 0, 2) == "h_"
		|| n == "trans" || n == "rot" || n == "throw" || n == "bone.255" || n == "armature"
		|| n == "null" || strstrofs(n, "have") >= 0 || strstrofs(n, "gun") >= 0
		|| strstrofs(n, "knife") >= 0 || strstrofs(n, "hr-") >= 0 || strstrofs(n, "cl-") >= 0
		|| strstrofs(n, "shoulderpad") >= 0) {
		return LIMB_SKIP;
	}

	/* MHP3 hunter: AL/AR-00..03 arm chain (03 = hand), LL/LR-00..02 leg chain (02 = foot) */
	if (substring(n, 0, 3) == "al-" || substring(n, 0, 3) == "ar-") {
		return (substring(n, 3, 2) == "03") ? LIMB_HAND : LIMB_ARM;
	}
	if (substring(n, 0, 3) == "ll-" || substring(n, 0, 3) == "lr-") {
		return (substring(n, 3, 2) == "02") ? LIMB_FOOT : LIMB_LEG;
	}

	if (strstrofs(n, "hand") >= 0 || strstrofs(n, "finger") >= 0 || strstrofs(n, "thumb") >= 0
		|| strstrofs(n, "index_") >= 0 || strstrofs(n, "middle_") >= 0 || strstrofs(n, "pinky") >= 0
		|| strstrofs(n, "ring_0") >= 0 || strstrofs(n, "palm") >= 0 || strstrofs(n, "wrist") >= 0) {
		return LIMB_HAND;
	}
	if (strstrofs(n, "foot") >= 0 || strstrofs(n, "toe") >= 0 || strstrofs(n, "ball_") >= 0
		|| strstrofs(n, "ankle") >= 0) {
		return LIMB_FOOT;
	}
	if (strstrofs(n, "clavicle") >= 0) {
		return LIMB_CORE;
	}
	if (strstrofs(n, "arm") >= 0 || strstrofs(n, "elbow") >= 0 || strstrofs(n, "shoulder") >= 0
		|| strstrofs(n, "sleeve") >= 0) {
		return LIMB_ARM;
	}
	if (n == "legc") {
		return LIMB_CORE;
	}
	if (strstrofs(n, "thigh") >= 0 || strstrofs(n, "calf") >= 0 || strstrofs(n, "leg") >= 0
		|| strstrofs(n, "knee") >= 0 || strstrofs(n, "shin") >= 0) {
		return LIMB_LEG;
	}
	return LIMB_CORE;
}

float
Limb_RegionRadius(int region)
{
	switch (region) {
	case LIMB_HAND: return 4.5f;
	case LIMB_ARM: return 3.5f;
	case LIMB_FOOT: return 4.0f;
	case LIMB_LEG: return 5.0f;
	default: return 8.0f;
	}
}

/* closest approach between ray r0 + t*rd (t in 0..1) and segment a..b.
 * Returns distance; g_limbRayT receives t at that point. */
float g_limbRayT;
float
Limb_RaySegmentDistance(vector r0, vector rd, vector a, vector b)
{
	vector u = rd;
	vector v = b - a;
	vector w = r0 - a;
	float uu = u * u, uv = u * v, vv = v * v, uw = u * w, vw = v * w;
	float det = uu * vv - uv * uv;
	float t, s;

	if (vv < 0.0001f) {
		/* degenerate segment: point */
		t = bound(0.0f, -uw / max(uu, 0.0001f), 1.0f);
		g_limbRayT = t;
		return vlen((r0 + u * t) - a);
	}
	if (det < 0.0001f) {
		t = 0.0f;
		s = bound(0.0f, vw / vv, 1.0f);
	} else {
		t = bound(0.0f, (uv * vw - vv * uw) / det, 1.0f);
		s = bound(0.0f, (uv * t + vw) / vv, 1.0f);
		/* re-solve t for the clamped s */
		t = bound(0.0f, ((a + v * s - r0) * u) / uu, 1.0f);
	}
	g_limbRayT = t;
	return vlen((r0 + u * t) - (a + v * s));
}

string g_limbBoneName;
bool Limb_ApplyDebuff(ncPlayer pl, int region);

/* Region the ray from rayStart along rayDir (through hitPos) strikes on victim. */
int
Limb_ClassifyHit(entity victim, vector hitPos, vector rayDir)
{
	g_limbBoneName = "";
	if (!victim.modelindex || !checkbuiltin(skel_create)) {
		return LIMB_CORE;
	}

	entity pose = spawn();
	pose.modelindex = victim.modelindex;
	pose.origin = victim.origin;
	pose.angles = [0, victim.angles[1], 0];
	pose.frame = victim.frame;
	pose.frame1time = victim.frame1time;
	pose.scale = victim.scale;
	pose.skeletonindex = skel_create(pose.modelindex);
	if (!pose.skeletonindex) {
		remove(pose);
		return LIMB_CORE;
	}
	skel_build(pose.skeletonindex, pose, pose.modelindex, 0, 0, 0, 1);

	rayDir = normalize(rayDir);
	vector r0 = hitPos - rayDir * 48.0f;
	vector rd = rayDir * 96.0f;
	int numBones = (int)skel_get_numbones(pose.skeletonindex);
	int bestHit = LIMB_CORE, bestNear = LIMB_CORE;
	float bestT = 2.0f, bestMiss = 99999.0f;
	string bestHitName = "", bestNearName = "";

	for (int b = 1; b <= numBones; b++) {
		string boneName = skel_get_bonename(pose.skeletonindex, b);
		int region = Limb_BoneRegion(boneName);
		if (region == LIMB_SKIP) {
			continue;
		}
		vector pos = gettaginfo(pose, b);
		int parent = (int)skel_get_boneparent(pose.skeletonindex, b);
		vector ppos = pos;
		int segRegion = region;
		string segName = boneName;
		if (parent > 0) {
			int parentRegion = Limb_BoneRegion(skel_get_bonename(pose.skeletonindex, parent));
			if (parentRegion != LIMB_SKIP) {
				ppos = gettaginfo(pose, parent);
				/* the segment parent->bone is the parent's limb (forearm->hand is forearm) */
				segRegion = parentRegion;
				segName = skel_get_bonename(pose.skeletonindex, parent);
			}
		}

		/* joint sphere for this bone, capsule for the segment to its parent */
		for (int pass = 0; pass < 2; pass++) {
			int r = pass ? segRegion : region;
			float d = pass ? Limb_RaySegmentDistance(r0, rd, ppos, pos)
			               : Limb_RaySegmentDistance(r0, rd, pos, pos);
			float excess = d - Limb_RegionRadius(r);
			if (excess <= 0.0f) {
				if (g_limbRayT < bestT) {
					bestT = g_limbRayT;
					bestHit = r;
					bestHitName = pass ? segName : boneName;
				}
			} else if (excess < bestMiss) {
				bestMiss = excess;
				bestNear = r;
				bestNearName = pass ? segName : boneName;
			}
		}
	}

	skel_delete(pose.skeletonindex);
	remove(pose);

	if (bestT <= 1.0f) {
		g_limbBoneName = bestHitName;
		return bestHit;
	}
	/* the bullet clipped the hull but missed every capsule: count the nearest
	 * part if it was a near miss, otherwise it is a body (graze) hit */
	if (bestMiss <= LIMB_NEAR_MISS) {
		g_limbBoneName = strcat(bestNearName, " (near miss)");
		return bestNear;
	}
	g_limbBoneName = "(hull only)";
	return LIMB_CORE;
}

/* Called for a direct bullet hit before damage is applied. Returns true for
 * a limb hit (damage is then capped at 1) and applies its debuff. */
bool
Limb_ApplyBulletHit(entity victim, vector hitPos, vector rayDir)
{
	if (!autocvar(sv_limbHits, 1) || !is.Player(victim) || ArchCharge_Armored(victim, false)
	    || ((ncPlayer)victim).m_archMove >= ARCHMOVE_HOLD) {
		return false;
	}

	int region = Limb_ClassifyHit(victim, hitPos, rayDir);
	if (autocvar(sv_limbHits_debug, 0)) {
		printf("limbHits: %s hit %s (%s)\n", victim.netname, Limb_RegionName(region), g_limbBoneName);
	}

	return Limb_ApplyDebuff((ncPlayer)victim, region);
}

bool
Limb_ApplyDebuff(ncPlayer pl, int region)
{
	switch (region) {
	case LIMB_HAND:
		pl.m_limbDisarmTime = max(pl.m_limbDisarmTime, LIMB_DISARM_HAND);
		break;
	case LIMB_ARM:
		pl.m_limbDisarmTime = max(pl.m_limbDisarmTime, LIMB_DISARM_ARM);
		break;
	case LIMB_FOOT:
		if (pl.m_limbSlowTime <= LIMB_SLOW_FOOT) {
			pl.m_limbSlowTime = LIMB_SLOW_FOOT;
			pl.m_limbSlowTotal = LIMB_SLOW_FOOT;
		}
		break;
	case LIMB_LEG:
		if (pl.m_limbSlowTime <= LIMB_SLOW_LEG) {
			pl.m_limbSlowTime = LIMB_SLOW_LEG;
			pl.m_limbSlowTotal = LIMB_SLOW_LEG;
		}
		break;
	default:
		return false;
	}
	pl.SendFlags |= PLAYER_STILETTO;
	return true;
}

void
Limb_TestWatch(void)
{
	ncPlayer pl = (ncPlayer)self.owner;
	int clip = pl.m_activeWeapon ? ((ncWeapon)pl.m_activeWeapon).GetClip() : -1;
	printf("LIMB_WATCH t %.2f speed %d disarm %.2f slow %.2f clip %i\n", self.health * 0.1f,
		vlen([pl.velocity[0], pl.velocity[1], 0]), pl.m_limbDisarmTime, pl.m_limbSlowTime, clip);
	self.health += 1;
	if (self.health > 25) {
		remove(self);
		return;
	}
	self.nextthink = time + 0.1f;
}

/* cmd limbTest hand|arm|foot|leg: apply that debuff to yourself */
void
Limb_Test(entity pl, string part)
{
	int region = LIMB_CORE;
	switch (part) {
	case "hand": region = LIMB_HAND; break;
	case "arm": region = LIMB_ARM; break;
	case "foot": region = LIMB_FOOT; break;
	case "leg": region = LIMB_LEG; break;
	}
	Limb_ApplyDebuff((ncPlayer)pl, region);
	if (autocvar(sv_limbHits_debug, 0)) {
		entity watch = spawn();
		watch.owner = pl;
		watch.health = 0;
		watch.think = Limb_TestWatch;
		watch.nextthink = time;
	}
	printf("limbTest: %s -> disarm %f slow %f/%f\n", part, ((ncPlayer)pl).m_limbDisarmTime,
		((ncPlayer)pl).m_limbSlowTime, ((ncPlayer)pl).m_limbSlowTotal);
}

/* cmd limbProbe: fire test rays at your own posed skeleton from the front
 * and the side, top to bottom, and print what each would hit. */
void
Limb_DumpBones(entity victim)
{
	entity pose = spawn();
	pose.modelindex = victim.modelindex;
	pose.origin = victim.origin;
	pose.angles = [0, victim.angles[1], 0];
	pose.frame = victim.frame;
	pose.frame1time = victim.frame1time;
	pose.skeletonindex = skel_create(pose.modelindex);
	skel_build(pose.skeletonindex, pose, pose.modelindex, 0, 0, 0, 1);
	int numBones = (int)skel_get_numbones(pose.skeletonindex);
	printf("LIMB_DUMP model %s mi %d skel %d bones %i frame %d org %v\n", victim.model, victim.modelindex, pose.skeletonindex, numBones, victim.frame, victim.origin);
	for (int b = 1; b <= numBones; b++) {
		string n = skel_get_bonename(pose.skeletonindex, b);
		printf("LIMB_DUMP %i %s %s rel %v\n", b, n, Limb_RegionName(Limb_BoneRegion(n)), gettaginfo(pose, b) - victim.origin);
	}
	skel_delete(pose.skeletonindex);
	remove(pose);
}

void
Limb_Probe(entity pl)
{
	if (autocvar(sv_limbHits_debug, 0)) {
		Limb_DumpBones(pl);
	}
	makevectors([0, pl.angles[1], 0]);
	vector fwd = v_forward;
	vector right = v_right;
	for (float z = pl.maxs[2] - 2; z > pl.mins[2]; z -= 6) {
		string line = sprintf("z %3d:", z);
		for (float x = -20; x <= 20; x += 5) {
			vector p = pl.origin + [0, 0, z] + right * x;
			int region = Limb_ClassifyHit(pl, p, fwd * -1);
			line = strcat(line, " ", substring(Limb_RegionName(region), 0, 4));
		}
		sprint(pl, PRINT_HIGH, strcat(line, "\n"));
		print(strcat(line, "\n"));
	}
}
#endif
