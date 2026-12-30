/* Juliet's charged balls hit players in a round zone (actor_hit_radius) while
 * the smaller box still meets walls. Real entityDefs, Touch path and frames.
 * Run on duel_alley, same recipe as juliet_orb.qc. */
int ballZoneChecks, ballZoneStage;
float ballZoneNext;
entity ballOwner, ballVictim;
ncProjectile ballShot;
class BallZonePlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void BallZonePlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}
void BallExpect(bool ok, string label) {
    if (!ok) error(strcat("JULIET_BALL_ZONE_FAIL: ", label));
    ballZoneChecks++;
}
BallZonePlayer BallPlayer(vector pos) {
    BallZonePlayer pl = spawn(BallZonePlayer);
    pl.classname = pl.declclass = "hero_collier";
    pl.flags |= FL_CLIENT | FL_ONGROUND;
    pl.health = pl.max_health = 20;
    pl.MakeVulnerable();
    pl.SetSolid(SOLID_BBOX);
    setsize(pl, VEC_HULL_MIN, VEC_HULL_MAX);
    setorigin(pl, pos);
    return pl;
}
void BallEdge(string def, float radius, float boxHalf) {
    vector center = '16 48 -260';
    ncProjectile b = ncProjectile_SpawnDefAtPosition(def, ballOwner, center, '0 90 0');
    setorigin(b, center);
    BallExpect(b.m_actorHitRadius == radius, strcat(def, " radius"));
    BallExpect(fabs(b.maxs[0] - boxHalf) < 0.01, strcat(def, " keeps its small box for walls"));
    /* 4-unit cube victims so the numbers are the ball's own */
    setsize(ballVictim, '-2 -2 -2', '2 2 2');
    setorigin(ballVictim, center + [0, 0, radius + 1]);
    BallExpect(b._ActorZoneTouches(center, ballVictim), strcat(def, " reaches its drawn edge"));
    setorigin(ballVictim, center + [0, 0, radius + 3]);
    BallExpect(!b._ActorZoneTouches(center, ballVictim), strcat(def, " stops at its drawn edge"));
    float d = radius * 0.8 + 2;
    setorigin(ballVictim, center + [0, d, d]);
    BallExpect(!b._ActorZoneTouches(center, ballVictim), strcat(def, " is round, not a box"));
    ncTimer t = b.m_actorZoneTimer;
    b.Destroy();
    if (t) BallExpect(t.removed || wasfreed(t), strcat(def, " timer cleaned up"));
}
void BallFire(string def, float side) {
    setsize(ballVictim, VEC_HULL_MIN, VEC_HULL_MAX);
    ballVictim.health = 20;
    ncPlayer pl = (ncPlayer)ballVictim;
    pl.m_stilettoInvulnEnd = 0; /* 1.3 s after each hit */
    setorigin(ballOwner, '16 -220 -260');
    setorigin(ballVictim, [16 + side, 20, -260]);
    ballShot = ncProjectile_SpawnDefAtPosition(def, ballOwner, ballOwner.origin, '0 90 0');
    setorigin(ballShot, ballOwner.origin);
    ballShot.velocity = [0, vlen(ballShot.velocity), 0];
    ballShot.m_actorZoneFrom = ballShot.origin;
}
__wrap void StartFrame(void) {
    prior();
    if (time < 2 || time < ballZoneNext || ballZoneStage > 6) return;
    switch (ballZoneStage) {
    case 0:
        ballOwner = BallPlayer('16 -220 -260');
        ballVictim = BallPlayer('16 48 -260');
        BallEdge("projectile_juliet_mid", 23, 11);
        BallEdge("projectile_juliet_near", 44, 19.25);
        BallEdge("projectile_juliet_full", 80, 35.2);
        ncProjectile w = ncProjectile_SpawnDefAtPosition("projectile_juliet_near", ballOwner, '16 48 -260', '0 90 0');
        /* the platform between these two is solid (see juliet_orb.qc) */
        setsize(ballVictim, '-4 -4 -4', '4 4 4');
        setorigin(ballVictim, '16 48 -380');
        BallExpect(!w._ActorZoneTouches('16 48 -345', ballVictim), "no hit through a wall");
        w.Destroy();
        BallFire("projectile_juliet_mid", 36);
        break;
    case 1: /* the old box reached 16 + 11 = 27 */
        BallExpect(ballVictim.health == 18, sprintf("mid ball grazes at 36 units: health %d", ballVictim.health));
        BallExpect(ballShot.removed || wasfreed(ballShot), "mid ball bursts on the graze");
        BallFire("projectile_juliet_mid", 42);
        break;
    case 2:
        BallExpect(ballVictim.health == 20, "mid ball misses at 42 units");
        BallFire("projectile_juliet_near", 56);
        break;
    case 3:
        BallExpect(ballVictim.health == 17, sprintf("near ball grazes at 56 units: health %d", ballVictim.health));
        BallFire("projectile_juliet_near", 0);
        break;
    case 4:
        BallExpect(ballVictim.health == 17, sprintf("a direct hit still hurts once: health %d inv %f last %f", ballVictim.health, ((ncPlayer)ballVictim).m_stilettoInvulnEnd, ((ncPlayer)ballVictim).m_stilettoLastDamageTime));
        BallFire("projectile_juliet_mid", 0);
        ballShot.owner = ballVictim;
        break;
    case 5:
        BallExpect(ballVictim.health == 20, "whoever owns the ball now is never hit by it");
        BallExpect(ballOwner.health < 20, "a ball that changed owner can hit its first shooter");
        break;
    case 6:
        print(sprintf("JULIET_BALL_ZONE_PASS: %i native assertions\n", ballZoneChecks));
        localcmd("quit\n");
        break;
    }
    ballZoneStage++;
    ballZoneNext = time + 1;
}
