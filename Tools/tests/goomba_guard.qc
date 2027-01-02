/* Goomba stomps are unblockable and always kill (sokky, 2027-01-01).
 * Insert before #endlist in base/src/server/progs.src; prints
 * GOOMBA_GUARD_PASS. Every case has its own lane, 400 units apart. */
int ggChecks, ggFails, ggRan;
void GG(bool ok, string label) {
    ggChecks++;
    if (!ok) { ggFails++; print(strcat("GOOMBA_GUARD_FAIL: ", label, "\n")); }
}
ncPlayer GGPlayer(string hero, vector at, float yaw) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = "player";
    pl.declclass = hero;
    pl.flags |= FL_CLIENT;
    pl.health = pl.max_health = 100;
    pl.SetMovetype(MOVETYPE_FLY);
    pl.SetSolid(SOLID_SLIDEBOX);
    pl.MakeVulnerable();
    setsize(pl, '-16 -16 -24', '16 16 32');
    setorigin(pl, at);
    pl.v_angle = pl.angles = [0, yaw, 0];
    pl.velocity = '0 0 0';
    return pl;
}
vector GGLane(float n) { return [2000, -4000 + n * 400, 6000]; }

/* victim in lane n, stomper falling onto its head with feet 4u above */
ncPlayer ggVictim, ggStomper;
void GGPair(int n) {
    ggVictim = GGPlayer("hero_collier", GGLane(n), 0);
    ggStomper = GGPlayer("hero_collier", GGLane(n) + '0 0 60', 180);
    ggVictim.team = 1; ggStomper.team = 2;
    ggStomper.m_stilettoAirTime = 1.0;
}
void GGGuard(ncPlayer pl, int hp, bool parry) {
    pl.m_heroGuardHeld = true;
    pl.m_heroGuardExpire = time + 5;
    pl.m_heroGuardState = HERO_GUARD_HELD;
    pl.m_heroGuardParryEnd = parry ? time + 1 : 0;
    pl.m_heroGuardHP = hp;
    pl.m_heroGuardHPMax = 2;
    pl.m_heroGrooveType = HERO_GROOVE_EX;
}
void GGStomp(void) { GoombaStomp_PostMove(ggStomper, 600); }

void GGTests(void) {
    GGPair(0);
    GGStomp();
    GG(ggVictim.health <= 0, sprintf("unguarded stomp kills (hp %g)", ggVictim.health));

    GGPair(1);
    GGGuard(ggVictim, 2, false);
    GGStomp();
    GG(ggVictim.health <= 0, sprintf("stomp kills through a full Guard (hp %g)", ggVictim.health));
    GG(ggVictim.m_heroGuardHP == 2, "stomp spends no Guard HP");

    GGPair(2);
    GGGuard(ggVictim, 2, true);
    GGStomp();
    GG(ggVictim.health <= 0, sprintf("stomp kills through a perfect parry (hp %g)", ggVictim.health));

    GGPair(3);
    GGGuard(ggVictim, 0, false);
    GGStomp();
    GG(ggVictim.health <= 0, sprintf("stomp kills an empty Guard instead of breaking it (hp %g)", ggVictim.health));
    GG(ggVictim.m_stilettoPunishState != STILETTO_PUNISH_GUARDBREAK, "no Guard Break stun from a stomp");

    GGPair(4);
    ggVictim.health = 99.5;
    GGGuard(ggVictim, 2, false);
    GGStomp();
    GG(ggVictim.health <= 0, sprintf("fractional health still dies (hp %g)", ggVictim.health));

    GGPair(5);
    ggVictim.m_stilettoInvulnEnd = time + 5;
    GGStomp();
    GG(ggVictim.health <= 0, sprintf("stomp kills through hit i-frames (hp %g)", ggVictim.health));

    print(sprintf("%s: %i checks, %i failed\n", ggFails ? "GOOMBA_GUARD_FAILED" : "GOOMBA_GUARD_PASS", ggChecks, ggFails));
}
__wrap void StartFrame(void) {
    prior();
    if (!ggRan && time > 2) { ggRan = 1; GGTests(); }
}
