/* Bullet clashes and melee reflects (sokky, 2026-12-30), flown through real
 * engine physics. Insert before #endlist in base/src/server/progs.src; prints
 * BULLET_CLASH_PASS. Every scenario has its own lane, 400 units apart. */
int bcChecks, bcFails, bcStage;
float bcStart;
void BC(bool ok, string label) {
    bcChecks++;
    if (!ok) { bcFails++; print(strcat("BULLET_CLASH_FAIL: ", label, "\n")); }
}
ncPlayer BCPlayer(string hero, vector at) {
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
    return pl;
}
/* Exact position and heading, whatever muzzle offset the def has. */
ncProjectile BCShot(string def, ncPlayer who, vector at, vector ang) {
    ncProjectile p = ncProjectile_SpawnDefAtPosition(def, who, at, ang);
    setorigin(p, at);
    makevectors(ang);
    p.SetVelocity(v_forward * vlen(p.velocity));
    p.m_flightVelocity = p.velocity;
    return p;
}
bool BCGone(entity p) { return wasfreed(p) || p.removed; }
ncWeaponBaseMelee BCMelee(string def, ncPlayer who) {
    ncWeaponBaseMelee w = (ncWeaponBaseMelee)EntityDef_CreateClassname(def);
    w.SetOwner(who);
    return w;
}
vector BCLane(float n) { return [-2000, -4000 + n * 400, 6000]; }

ncPlayer bcA, bcB;
ncProjectile bcP[80];
#define FWD '0 0 0'
#define BACK '0 180 0'
#define COL "projectile_collier"
#define PEA "projectile_juliet_min"
#define MID "projectile_juliet_mid"
#define NEAR "projectile_juliet_near"
#define FULL "projectile_juliet_full"

/* a from the left, b from the right, meeting head on */
void BCPair(int slot, float lane, string a, string b) {
    bcP[slot] = BCShot(a, bcA, BCLane(lane), FWD);
    bcP[slot+1] = BCShot(b, bcB, BCLane(lane) + '200 0 0', BACK);
}
ncPlayer bcSw[12], bcSh[12];
ncWeaponBaseMelee bcW[12];
ncProjectile bcR[24];
/* swinger at the lane start looking +x, shooter 500 away */
void BCDuel(int i, float lane, string hero, string def) {
    bcSw[i] = BCPlayer(hero, BCLane(lane));
    bcSh[i] = BCPlayer("hero_juliet", BCLane(lane) + '500 0 0');
    bcW[i] = BCMelee(def, bcSw[i]);
    bcSw[i].team = 1; bcSh[i].team = 2;
    bcSw[i].v_angle = '0 0 0';
}
vector BCEye(int i, float dist) { return bcSw[i].GetEyePos() + [dist, 0, 0]; }

void BCSetup(void) {
    ncRuleDelegate r = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
    bcA = BCPlayer("hero_juliet", '-3500 -3500 7000');
    bcB = BCPlayer("hero_collier", '3500 3500 7000');
    BCPair(0, 0, COL, COL);
    BCPair(2, 1, PEA, COL);
    BCPair(4, 2, MID, COL);
    BCPair(6, 3, MID, COL); bcP[8] = BCShot(COL, bcB, BCLane(3) + '330 0 0', BACK);
    BCPair(10, 4, NEAR, COL); bcP[12] = BCShot(COL, bcB, BCLane(4) + '330 0 0', BACK);
    BCPair(14, 5, NEAR, COL); bcP[16] = BCShot(COL, bcB, BCLane(5) + '330 0 0', BACK);
        bcP[17] = BCShot(COL, bcB, BCLane(5) + '460 0 0', BACK);
    BCPair(20, 6, FULL, COL); bcP[22] = BCShot(COL, bcB, BCLane(6) + '330 0 0', BACK);
        bcP[23] = BCShot(COL, bcB, BCLane(6) + '460 0 0', BACK);
        bcP[24] = BCShot(PEA, bcA, BCLane(6) + '0 0 25', FWD);
    BCPair(26, 7, MID, MID);
    BCPair(28, 8, NEAR, MID);
    BCPair(30, 9, NEAR, NEAR);
    BCPair(32, 10, FULL, NEAR);
    bcP[34] = BCShot(FULL, bcA, BCLane(11), FWD);
    bcP[35] = BCShot(FULL, bcB, BCLane(11) + '90 0 0', BACK);
    BCPair(36, 12, PEA, PEA);
    BCPair(38, 13, MID, PEA);

    /* Collier: two bullets inside the volume, one arriving 0.08 s later */
    BCDuel(0, 14, "hero_collier", "hero_collier_melee");
    bcR[0] = BCShot(COL, bcSh[0], BCEye(0, 60), BACK);
    bcR[1] = BCShot(MID, bcSh[0], BCEye(0, 60) + '0 -20 0', BACK);
    bcR[2] = BCShot(COL, bcSh[0], BCEye(0, 210) + '0 12 0', BACK);
    BC(!bcR[0].m_reflectCount, "bullet not reflected before the swing");
    bcW[0].DoSwingTrace();
    BC(bcR[0].owner == bcSw[0] && bcR[1].owner == bcSw[0], "Collier reflects every bullet in the volume");
    BC(bcR[2].owner == bcSh[0], "a bullet outside the volume isn't reflected yet");
    BC(fabs(vlen(bcR[0].velocity) - 1320) < 1, "reflected bullet flies 10% faster");
    BC(fabs(vlen(bcR[1].velocity) - 770) < 1, "reflected 25% ball flies 10% faster");
    BC(bcR[0].velocity[0] > 1200, "reflected bullet heads back at the shooter");
    BC(bcW[0].m_flDeflectCooldownEnd == time + 1.2f, "reflect locks the swing for 1.2 s");
    BC(fabs(bcSw[0].m_heroMeleeCooldown - 1.2f) < 0.001, "the lock is networked to the client");

    /* Beaumont, and the balls that can't be reflected */
    BCDuel(1, 15, "hero_beaumont", "hero_beaumont_melee");
    BC(EntityDef_GetKeyValue("hero_beaumont", "hero_melee_weapon") == "hero_beaumont_melee", "Beaumont has a melee");
    bcR[3] = BCShot(NEAR, bcSh[1], BCEye(1, 60), BACK);
    bcR[4] = BCShot(FULL, bcSh[1], BCEye(1, 60), BACK);
    bcW[1].DoSwingTrace();
    BC(bcR[3].owner == bcSh[1] && bcR[4].owner == bcSh[1], "55% ball and death ball aren't reflected");
    BC(bcW[1].m_flDeflectCooldownEnd <= time && bcSw[1].m_heroMeleeCooldown <= 0, "swinging at them costs no lock");
    bcR[3].Destroy(); bcR[4].Destroy();
    bcR[5] = BCShot(PEA, bcSh[1], BCEye(1, 60), BACK);
    bcW[1].DoSwingTrace();
    BC(bcR[5].owner == bcSw[1], "Beaumont reflects a pea shot");
    /* ping-pong */
    bcR[5].ReflectBy(bcSh[1], bcW[0]);
    BC(bcR[5].owner == bcSh[1] && bcR[5].m_reflectCount == 2i
        && fabs(vlen(bcR[5].velocity) - 1380 * 1.21) < 1, "second reflect stacks speed");
    bcR[5].Destroy();

    /* Vagrant */
    BCDuel(2, 16, "hero_vagrant", "hero_vagrant_melee");
    bcR[6] = BCShot(NEAR, bcSh[2], BCEye(2, 60), BACK);
    bcR[7] = BCShot(FULL, bcSh[2], BCEye(2, 60), BACK);
    bcW[2].DoSwingTrace();
    BC(!BCGone(bcR[6]) && !BCGone(bcR[7]), "Vagrant can't cut the 55% or death ball");
    BC(bcW[2].m_flDeflectCooldownEnd <= time, "and pays no lock for trying");
    bcR[6].Destroy(); bcR[7].Destroy();
    bcR[8] = BCShot(COL, bcSh[2], BCEye(2, 60), BACK);
    bcR[9] = BCShot(MID, bcSh[2], BCEye(2, 60) + '0 -24 0', BACK);
    bcR[10] = BCShot("projectile_vagrant_warpknife", bcSh[2], BCEye(2, 70) + '0 20 0', BACK);
    bcR[11] = BCShot(COL, bcSw[2], BCEye(2, 40), FWD);
    bcW[2].DoSwingTrace();
    BC(BCGone(bcR[8]) && BCGone(bcR[9]) && BCGone(bcR[10]), "Vagrant cuts bullets, the 25% ball and a warpknife");
    BC(!BCGone(bcR[11]), "but not a shot of Vagrant's own");
    BC(bcW[2].m_flDeflectCooldownEnd == time + 1.75f, "cut lock is still 1.75 s");
    bcR[11].Destroy();

    /* Arch, both weapons, through the blade sweep */
    string archDef[2] = {"weapon_archstiletto", "hero_archstiletto_melee"};
    for (int i = 0; i < 2; i++) {
        BCDuel(3 + i, 17 + i, "hero_archstiletto", archDef[i]);
        vector e = BCEye(3 + i, 0);
        bcR[12] = BCShot(COL, bcSh[3+i], e + '60 0 0', BACK);
        bcR[13] = BCShot(NEAR, bcSh[3+i], e + '60 30 0', BACK);
        bcR[14] = BCShot(FULL, bcSh[3+i], e + '60 0 0', BACK);
        bcR[15] = BCShot(COL, bcSh[3+i], e + '60 0 120', BACK);
        bcW[3+i]._MeleeBulletsInSweep(e + '20 -40 0', e + '80 -40 0', e + '20 40 0', e + '80 40 0', 18);
        BC(BCGone(bcR[12]) && BCGone(bcR[13]), strcat(archDef[i], " cuts a bullet and the 55% ball"));
        BC(!BCGone(bcR[14]) && !BCGone(bcR[15]), strcat(archDef[i], " leaves the death ball and shots off the blade"));
        BC(bcW[3+i].m_flDeflectCooldownEnd == time + 1.75f, strcat(archDef[i], " locks 1.75 s"));
        bcR[14].Destroy(); bcR[15].Destroy();
    }

    /* warpknife vs reflect */
    BCDuel(5, 19, "hero_collier", "hero_collier_melee");
    bcR[16] = BCShot("projectile_vagrant_warpknife", bcSh[5], BCEye(5, 60), BACK);
    bcW[5].DoSwingTrace();
    BC(!BCGone(bcR[16]) && bcR[16].owner == bcSh[5], "a warpknife isn't reflected");
    bcR[16].Destroy();

    /* teammates' shots are left alone in team modes */
    bcSh[5].team = bcSw[5].team;
    bcR[16] = BCShot(COL, bcSh[5], BCEye(5, 60), BACK);
    bcW[5].DoSwingTrace();
    BC((bcR[16].owner == bcSh[5]) == r.IsTeamplay(), "a teammate's shot is only reflected outside team modes");
    bcR[16].Destroy();

    /* damage and homing: the shooter has moved sideways since */
    BCDuel(6, 20, "hero_collier", "hero_collier_melee");
    bcR[17] = BCShot(MID, bcSh[6], BCEye(6, 60), BACK);
    bcW[6].DoSwingTrace();
    BCDuel(7, 21, "hero_collier", "hero_collier_melee");
    bcR[18] = BCShot(MID, bcSh[7], BCEye(7, 60), BACK);
    bcW[7].DoSwingTrace();
    setorigin(bcSh[7], bcSh[7].origin + '0 150 0');

    /* hitscan */
    bcP[60] = BCShot(MID, bcA, BCLane(23) + '300 0 0', FWD);
    BCShot("projectile_angel", bcB, BCLane(23), FWD);
    BC(!BCGone(bcP[60]) && bcP[60].m_clashAbsorb == 0, "25% ball absorbs one hitscan shot");
    BCShot("projectile_angel", bcB, BCLane(23), FWD);
    BC(BCGone(bcP[60]), "the second hitscan shot destroys it");
    bcP[61] = BCShot(PEA, bcA, BCLane(24) + '300 0 0', FWD);
    BCShot("projectile_angel", bcB, BCLane(24), FWD);
    BC(BCGone(bcP[61]), "hitscan destroys a pea shot");
    bcP[62] = BCShot(FULL, bcA, BCLane(25) + '300 0 0', FWD);
    bcP[63] = BCShot(PEA, bcA, BCLane(25) + '600 0 0', FWD);
    BCShot("projectile_angel", bcB, BCLane(25), FWD);
    BC(!BCGone(bcP[62]) && BCGone(bcP[63]), "hitscan passes through the death ball and hits behind it");
}

void BCMid(void) { /* 0.12 s in */
    BC(bcR[2].owner == bcSw[0] && bcR[2].m_reflectCount == 1i, "a bullet flying in during the window is reflected too");
}
void BCEnd(void) { /* 0.55 s in */
    BC(BCGone(bcP[0]) && BCGone(bcP[1]), "ordinary bullets cancel");
    BC(BCGone(bcP[2]) && BCGone(bcP[3]), "pea shot and bullet cancel");
    BC(!BCGone(bcP[4]) && BCGone(bcP[5]), "25% ball destroys a bullet and survives");
    BC(fabs(vlen(bcP[4].velocity) - 700) < 1 && fabs(bcP[4].origin[0] + 2000 - 700 * (time - bcStart)) < 40,
        sprintf("and keeps its course (at %v)", bcP[4].origin));
    BC(BCGone(bcP[6]) && BCGone(bcP[7]) && BCGone(bcP[8]), "the second bullet takes the 25% ball with it");
    BC(!BCGone(bcP[10]) && BCGone(bcP[11]) && BCGone(bcP[12]), "55% ball survives two bullets");
    BC(fabs(vlen(bcP[10].velocity) - 400) < 1, "at full speed");
    BC(BCGone(bcP[14]) && BCGone(bcP[15]) && BCGone(bcP[16]) && BCGone(bcP[17]), "the third takes it out");
    BC(!BCGone(bcP[20]) && BCGone(bcP[21]) && BCGone(bcP[22]) && BCGone(bcP[23]), "death ball destroys every bullet");
    BC(!BCGone(bcP[24]), "except its own Juliet's");
    BC(BCGone(bcP[26]) && BCGone(bcP[27]), "equal 25% balls cancel");
    BC(!BCGone(bcP[28]) && BCGone(bcP[29]) && bcP[28].m_clashAbsorb == 1, "55% beats 25%, one absorb left");
    BC(BCGone(bcP[30]) && BCGone(bcP[31]), "equal 55% balls cancel");
    BC(!BCGone(bcP[32]) && BCGone(bcP[33]), "death ball destroys a 55% ball");
    BC(BCGone(bcP[34]) && BCGone(bcP[35]), "two death balls cancel");
    BC(BCGone(bcP[36]) && BCGone(bcP[37]), "pea shots cancel");
    BC(!BCGone(bcP[38]) && BCGone(bcP[39]), "25% ball eats a pea shot");
    BC(BCGone(bcR[0]) && bcSh[0].health < 100, "the reflected bullet hits its shooter");
    print(sprintf("shooter health after reflects: %g\n", bcSh[0].health));
}
void BCLast(void) { /* 0.9 s in */
    BC(BCGone(bcR[17]) && bcSh[6].health == 97, sprintf("a reflected 25%% ball does 2+1 damage (health %g)", bcSh[6].health));
    BC(bcSw[6].health == 100, "and none to the reflector");
    if (BCGone(bcR[18])) BC(false, "homing shot should miss a big sidestep");
    else {
        float bend = fabs(vectoyaw(bcR[18].velocity));
        BC(bend > 1 && bend < 21, sprintf("homing only nudges (%g degrees)", bend));
    }
    print(sprintf("%s: %i checks, %i failed\n", bcFails ? "BULLET_CLASH_FAILED" : "BULLET_CLASH_PASS", bcChecks, bcFails));
}
__wrap void StartFrame(void) {
    prior();
    if (!bcStage && time > 2) { bcStage = 1; bcStart = time; BCSetup(); }
    else if (bcStage == 1 && time > bcStart + 0.12) { bcStage = 2; BCMid(); }
    else if (bcStage == 2 && time > bcStart + 0.55) { bcStage = 3; BCEnd(); }
    else if (bcStage == 3 && time > bcStart + 0.9) { bcStage = 4; BCLast(); }
}
