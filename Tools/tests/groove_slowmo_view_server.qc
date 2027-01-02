/* Staging + timing check for the EX/Drive slow motion (GrooveSlowmo.qc) in
 * the real client. Build: insert this file before #endlist in
 * base/src/server/progs.src and compile to base/maps/slowview.dat (change the
 * progs_dat pragma), then from the nuclide root:
 *   bulwark -basedir . -game base +set sv_progs maps/slowview.dat +exec slowview.cfg
 * with Tools/tests/groove_slowmo_view.cfg copied to base/slowview.cfg.
 * Bot A stands in front of the camera, bot B further away; A fires its
 * Groove Z action (EX) and the server takes shots before, during and after,
 * and prints game time against real time and sv_timescale. Shots land in
 * base/screenshots/slowmo_*.png; delete base/bulwark.cfg afterwards. */
ncPlayer svCam, svA, svB;
float svStart;
vector svBase, svFwd, svRight;
float svFiredReal;
float svFiredGame;
int svShot;

void SV_Stage(ncPlayer pl, vector at, vector look)
{
	setorigin(pl, at);
	pl.velocity = '0 0 0';
	pl.v_angle = vectoangles(look - (pl.origin + pl.view_ofs));
	pl.angles = [0, pl.v_angle[1], 0];
	pl.fixangle = true;
	pl.SendFlags = UPDATE_ALL;
}

__wrap void StartFrame(void)
{
	prior();
	if (!svStart) {
		for (entity e = world; (e = next.Player(e));) {
			if (clienttype(e) == CLIENTTYPE_REAL) svCam = (ncPlayer)e;
			else if (!svA) svA = (ncPlayer)e;
			else if (e != svA) svB = (ncPlayer)e;
		}
		static float picked;
		if (svCam && !picked && time > 3) {
			stuffcmd(svCam, "selecthero hero_collier; set cg_gunZ -80\n");
			picked = time;
		}
		if (!picked || time < picked + 3 || !svCam || !svA || !svB) return;
		if (svA.declclass != "hero_collier") { changeClass(svA, "hero_collier"); svA.MakePlayer(); }
		if (svB.declclass != "hero_vagrant") { changeClass(svB, "hero_vagrant"); svB.MakePlayer(); }
		svBase = svCam.origin;
		svFwd = anglesToForward([0, svCam.v_angle[1], 0]);
		svRight = [svFwd[1], -svFwd[0], 0];
		svStart = time;
	}
	svCam.MakeInvulnerable();
	svA.MakeInvulnerable();
	svB.MakeInvulnerable();
	vector a = svBase + svFwd * 170 + svRight * 60;
	vector b = svBase + svFwd * 320 - svRight * 70;
	if (!svFiredReal) {
		SV_Stage(svA, a, b);
		SV_Stage(svB, b, a);
	}
	float real = gettime(1);
	if (!svFiredReal && time > svStart + 1.5f) {
		if (!svShot) { stuffcmd(svCam, "screenshot slowmo_0_before.png\n"); svShot = 1; return; }
		svA.m_ex = svA.m_exMax;
		svA.m_heroActionNextTime = 0;
		HeroActions_RequestSlot(svA, 0, "groove");
		svFiredReal = real;
		svFiredGame = time;
		/* B falls from a height: the fall shows the world slowed */
		setorigin(svB, b + [0, 0, 120]);
		svB.flags &= ~FL_ONGROUND;
		print(sprintf("SLOWMO fired kind %i timescale %s real %g game %g\n", svA.m_heroGrooveActionKind, cvar_string("sv_timescale"), real, time));
		return;
	}
	if (!svFiredReal) return;
	float dr = real - svFiredReal;
	static float lastLog;
	if (real - lastLog >= 0.125f) {
		lastLog = real;
		print(sprintf("SLOWMO real +%.3f game +%.3f timescale %s Bz %.1f\n", dr, time - svFiredGame, cvar_string("sv_timescale"), svB.origin[2] - b[2]));
	}
	if (svShot == 1 && dr >= 0.3f) { stuffcmd(svCam, "screenshot slowmo_1_during.png\n"); svShot = 2; }
	if (svShot == 2 && dr >= 1.4f) { stuffcmd(svCam, "screenshot slowmo_2_after.png\n"); svShot = 3; }
	if (svShot == 3 && dr >= 2.2f) localcmd("quit\n");
}
