/* Screenshot staging for the per-hero EX moves in the real client.
 * Build: insert this file before #endlist in base/src/server/progs.src and
 * compile to base/maps/exview.dat. Run (from the nuclide root, exec'ing a
 * copy of Tools/tests/ex_moves_view.cfg placed in base/):
 *   bulwark -basedir . -game base +set sv_progs maps/exview.dat +exec exview.cfg
 * The local player picks a hero and stays put as the camera (the client
 * predicts its own view, so it is never moved); bot A uses each move on
 * bot B in front of it and the server stuffs `screenshot` at key moments.
 * Shots land in base/screenshots/ex_*.png; the run leaves base/bulwark.cfg
 * behind, delete it. */
ncPlayer exvCam, exvA, exvB;
float exvStart;
vector exvBase, exvFwd, exvRight;
var int exvPhase = -1;
float exvPhaseAt;
int exvShots;
var int exvFired = -1;
vector exvAimA;

void EXV_Hero(ncPlayer pl, string hero)
{
	if (pl.declclass != hero) {
		changeClass(pl, hero);
		pl.MakePlayer();
	}
	/* vulnerable: is.Alive() is false for invulnerable players, which
	 * blocks the vault; health is topped up every frame instead */
	pl.MakeVulnerable();
	pl.health = pl.max_health;
	pl.m_stilettoPunishState = 0i;
	pl.m_stilettoSnareInside = 0;
}

void EXV_Place(ncPlayer pl, vector at, vector look, int mt)
{
	setorigin(pl, at);
	pl.velocity = '0 0 0';
	pl.v_angle = vectoangles(look - (pl.origin + pl.view_ofs));
	pl.angles = [0, pl.v_angle[1], 0];
	pl.fixangle = true;
	if (pl == exvA) exvAimA = pl.v_angle;
	pl.SetMovetype(mt);
	pl.SendFlags = UPDATE_ALL;
}

void EXV_Shot(string name)
{
	stuffcmd(exvCam, sprintf("screenshot ex_%s.png\n", name));
	print(sprintf("EXV shot %s cam %v ang %v A %v B %v slam %d\n", name, exvCam.origin, exvCam.v_angle, exvA.origin, exvB.origin, exvA.m_archSlam));
	exvShots++;
}

__wrap void StartFrame(void)
{
	/* a paused bot's view angles fall back to its empty input each
	 * frame; hold the staged aim through the cast update in prior() */
	if (exvA && exvStart) exvA.v_angle = exvAimA;
	prior();
	if (!exvStart) {
		for (entity e = world; (e = next.Player(e));) {
			if (clienttype(e) == CLIENTTYPE_REAL) exvCam = (ncPlayer)e;
			else if (!exvA) exvA = (ncPlayer)e;
			else if (e != exvA) exvB = (ncPlayer)e;
		}
		static float exvPicked;
		if (exvCam && !exvPicked && time > 3) {
			/* pick a hero so the hero menu closes, and hide the gun */
			stuffcmd(exvCam, "selecthero hero_collier; set cg_gunZ -80\n");
			exvPicked = time;
		}
		if (!exvPicked || time < exvPicked + 3 || !exvCam || !exvA || !exvB || exvCam.health <= 0) return;
		/* the client predicts its own view, so the camera is never moved:
		 * stage the fight in front of wherever it spawned and looks */
		exvBase = exvCam.origin;
		exvFwd = anglesToForward([0, exvCam.v_angle[1], 0]);
		traceline(exvBase, exvBase + exvFwd * 900, MOVE_NOMONSTERS, exvCam);
		float best = trace_fraction;
		exvRight = [exvFwd[1], -exvFwd[0], 0];
		print(sprintf("EXV base %v fwd %v clear %g\n", exvBase, exvFwd, best));
		exvStart = time;
	}
	int phase = (int)((time - exvStart) / 4.0f);
	float t = time - exvStart - phase * 4.0f;
	vector cam = exvBase;
	vector a = exvBase + exvFwd * 190 + exvRight * 110;
	vector b = exvBase + exvFwd * 330 - exvRight * 50;
	vector mid = (a + b) * 0.5f;
	if (exvPhase != (int)((time - exvStart) / 4.0f) && exvCam)
		print(sprintf("EXV cam %v ang %v\n", exvCam.origin, exvCam.v_angle));
	exvCam.MakeInvulnerable();
	if (exvA.health > 0) exvA.health = max(exvA.health, 5);
	if (exvB.health > 0) exvB.health = max(exvB.health, 5);

	if (phase != exvPhase) {
		exvPhase = phase;
		exvPhaseAt = time;
		ncProjectile old;
		if (phase == 0) { EXV_Hero(exvA, "hero_collier"); EXV_Hero(exvB, "hero_vagrant"); }
		if (phase == 1) { EXV_Hero(exvA, "hero_vagrant"); EXV_Hero(exvB, "hero_collier"); }
		if (phase == 2) { EXV_Hero(exvA, "hero_archstiletto"); EXV_Hero(exvB, "hero_juliet"); }
		if (phase == 3 || phase == 4) { EXV_Hero(exvA, "hero_juliet"); EXV_Hero(exvB, "hero_vagrant"); }
		if (phase == 5) { localcmd("quit\n"); return; }
		if (phase == 4) {
			ncProjectile orb = ncProjectile_SpawnDef("projectile_juliet_full", exvA);
			setorigin(orb, b + exvRight * 60 + [0, 0, 10]);
			orb.SetVelocity('0 0 0');
		}
	}
	/* hold both before the action */
	bool before = (t < 0.5f);
	if (before || phase == 0 || phase == 1) {
		vector bAt = b;
		if (phase == 2) bAt = a + exvFwd * 40 + [0, 0, 230];
		if (phase == 3) bAt = a + exvFwd * 70;
		EXV_Place(exvA, a, (phase == 1) ? (b + [0, 0, -60]) : b, MOVETYPE_WALK);
		if (!(phase == 0 && t > 1.0f)) EXV_Place(exvB, bAt, a, (phase == 2) ? MOVETYPE_NONE : MOVETYPE_WALK);
		if (phase == 2) exvB.flags &= ~FL_ONGROUND;
	}
	if (phase == 2 && !before && exvA.m_archSlam == ARCH_SLAM_VAULT) {
		/* B hangs in the air until he reaches them */
		EXV_Place(exvB, a + exvFwd * 40 + [0, 0, 230], a, MOVETYPE_NONE);
		exvB.flags &= ~FL_ONGROUND;
	}
	if (phase == 2 && exvA.m_archSlam == ARCH_SLAM_NONE && !before) exvB.SetMovetype(MOVETYPE_WALK);
	if (t >= 0.5f && exvFired != phase) {
		{
			exvFired = phase;
			exvA.m_ex = exvA.m_exMax;
			exvA.m_heroActionNextTime = 0;
			exvA.m_timeUntilNextAttack = 0;
			HeroActions_RequestSlot(exvA, 0, "groove");
			print(sprintf("EXV phase %i fired kind %i\n", phase, exvA.m_heroGrooveActionKind));
		}
	}
	if (phase > 4) return;
	/* the slam: shoot right after the landing */
	static float exvLastSlam, exvLandAt;
	if (phase == 2 && exvLastSlam != ARCH_SLAM_NONE && exvA.m_archSlam == ARCH_SLAM_NONE)
		exvLandAt = time + 0.05f;
	exvLastSlam = exvA.m_archSlam;
	if (exvLandAt && time >= exvLandAt) { exvLandAt = 0; EXV_Shot("vault_1"); }
	/* screenshots */
	string names[5] = {"magnum", "tether", "vault", "nova", "well"};
	float shotsAt[4];
	shotsAt[0] = (phase == 0) ? 0.75f : (phase == 1) ? 1.6f : (phase == 2) ? 0.66f : 0.56f;
	shotsAt[1] = (phase == 0) ? 0.98f : (phase == 1) ? 2.6f : (phase == 2) ? -1.0f : (phase == 3) ? 0.75f : 1.1f;
	shotsAt[2] = (phase == 0) ? 0.62f : -1;
	shotsAt[3] = (phase == 0) ? 0.9f : -1;
	for (int s = 0; s < 4; s++) {
		if (shotsAt[s] < 0) continue;
		if (t >= shotsAt[s] && t - frametime < shotsAt[s])
			EXV_Shot(sprintf("%s_%i", names[phase], s));
	}
}
