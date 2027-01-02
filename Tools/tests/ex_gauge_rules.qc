/* EX gauge fill rules (sokky 2027-01-02): +25 when hit, +25 per bullet or
 * melee clash (each side, groove_ex_clashCooldown apart), +10 per blocked
 * attack, the meter carries over respawns and rounds, +50 for a lost round
 * (outside arena rounds: a death). Insert before #endlist in
 * base/src/server/progs.src; prints EX_GAUGE_PASS. */
int egChecks, egFails;
void EGE(bool ok, string label) {
    egChecks++;
    if (!ok) { egFails++; print(strcat("EX_GAUGE_FAIL: ", label, "\n")); }
}
ncPlayer EGPlayer(string hero, vector at, float yaw) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = "player";
    pl.declclass = hero;
    pl._isPlayer = true;
    pl.flags |= FL_CLIENT;
    pl.health = pl.max_health = 6;
    pl.SetMovetype(MOVETYPE_WALK);
    pl.SetSolid(SOLID_SLIDEBOX);
    pl.MakeVulnerable();
    setsize(pl, '-16 -16 -24', '16 16 32');
    setorigin(pl, at);
    pl.v_angle = pl.angles = [0, yaw, 0];
    pl.flags |= FL_ONGROUND;
    HeroActions_InitResources(pl);
    pl.nextthink = 0;
    return pl;
}
void EGRun(void) {
    float start = time;
    ncPlayer a = EGPlayer("hero_collier", [1500, 3000, 6000], 0);
    ncPlayer b = EGPlayer("hero_vagrant", [1600, 3000, 6000], 180);
    a.team = 1; b.team = 2;
    EGE(a.m_ex == 0 && a.m_heroGrooveType == HERO_GROOVE_EX, "starts empty");
    ncDict hit = spawn(ncDict);
    hit.AddKey("damage", "1");
    /* hit */
    b.Damage(a, a, hit, 1.0, [1, 0, 0], b.origin);
    EGE(b.health == 5 && b.m_ex == 25, "taking a hit gives 25");
    EGE(a.m_ex == 0, "landing it gives the attacker nothing");
    /* self/world damage gives nothing */
    float before = b.m_ex;
    time = start + 2;	/* past the i-frames */
    b.Damage(world, world, hit, 1.0, [1, 0, 0], b.origin);
    EGE(b.m_ex == before, "world damage gives nothing");
    /* block: Guard facing the attacker */
    time = start + 4;
    b.m_heroGuardHP = b.m_heroGuardHPMax = 3;
    HeroActions_SetGuardHeld(b, true);
    before = b.m_ex;
    float hp = b.health;
    b.Damage(a, a, hit, 1.0, [1, 0, 0], b.origin);
    EGE(b.health == hp, "guarded hit does no damage");
    EGE(b.m_ex == before + 10, "blocking gives 10 (not 25)");
    HeroActions_SetGuardHeld(b, false);
    HeroActions_ClearGuard(b);
    /* clash: each side 25, once per cooldown */
    a.m_ex = 0; b.m_ex = 0;
    HeroActions_ClashEX(a, b);
    EGE(a.m_ex == 25 && b.m_ex == 25, "a clash gives both sides 25");
    HeroActions_ClashEX(b, a);
    EGE(a.m_ex == 25 && b.m_ex == 25, "the same clash touching twice pays once");
    time = time + 0.6;
    HeroActions_ClashEX(a, b);
    EGE(a.m_ex == 50 && b.m_ex == 50, "the next clash pays again");
    /* a real bullet trade goes through ClashWith */
    time = time + 0.6;
    ncProjectile pa = spawn(ncProjectile); pa.classname = "projectile_test"; pa.owner = a;
    ncProjectile pb = spawn(ncProjectile); pb.classname = "projectile_test"; pb.owner = b;
    pa.ClashWith(pb);
    EGE(a.m_ex == 75 && b.m_ex == 75, "two shots meeting pay both owners");
    remove(pa); remove(pb);
    /* cap */
    a.m_ex = 95;
    HeroActions_GainEX(a, 25, "test");
    EGE(a.m_ex == a.m_exMax, "capped at the bar");
    /* respawn keeps the meter */
    a.m_ex = 40;
    HeroActions_InitResources(a);
    EGE(a.m_ex == 40, "meter carries over a respawn");
    /* death outside arena rounds = a lost round: +50, once */
    a.m_ex = 30;
    a.m_exDeathAwardPending = false;
    userinfo.SetString(a, "*exrounds", "");
    a.health = 0;
    HeroActions_FillEXOnDeath(a);
    HeroActions_FillEXOnDeath(a);
    EGE(a.m_ex == 80, "a death outside rounds gives 50, once");
    a.health = 6;
    HeroActions_InitResources(a);
    EGE(a.m_ex == 80 && !a.m_exDeathAwardPending, "kept through the respawn");
    /* the arena keys (*exrounds, *exbonus, *exreset) need real clients'
     * userinfo: Tools/tests/ex_gauge_duel.qc checks them in a bot duel */
    remove(hit);
    time = start;
    a.Destroy(); b.Destroy();
    if (egFails == 0) print(sprintf("EX_GAUGE_PASS: %i checks\n", egChecks));
    else print(sprintf("EX_GAUGE_FAILED: %i of %i\n", egFails, egChecks));
}
bool egRan;
__wrap void StartFrame(void){prior();if(!egRan&&time>2){egRan=true;EGRun();}}
