/* Melee clashes and Guard pushback (sokky, 2026-12-31). Insert before
 * #endlist in base/src/server/progs.src; prints MELEE_CLASH_PASS. Every
 * scenario has its own lane, 400 units apart. */
int mcChecks, mcFails, mcStage;
float mcStart;
void MC(bool ok, string label) {
    mcChecks++;
    if (!ok) { mcFails++; print(strcat("MELEE_CLASH_FAIL: ", label, "\n")); }
}
ncPlayer MCPlayer(string hero, vector at, float yaw) {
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
ncWeaponBaseMelee MCMelee(string def, ncPlayer who) {
    ncWeaponBaseMelee w = (ncWeaponBaseMelee)EntityDef_CreateClassname(def);
    w.SetOwner(who);
    return w;
}
vector MCLane(float n) { return [2000, -4000 + n * 400, 6000]; }

ncPlayer mcA[12], mcB[12];
ncWeaponBaseMelee mcWA[12], mcWB[12];
/* a at the lane start looking +x, b dist ahead looking back at a */
void MCPair(int i, string heroA, string defA, string heroB, string defB, float dist, float yawB) {
    mcA[i] = MCPlayer(heroA, MCLane(i), 0);
    mcB[i] = MCPlayer(heroB, MCLane(i) + [dist, 0, 0], yawB);
    mcA[i].team = 1; mcB[i].team = 2;
    mcWA[i] = MCMelee(defA, mcA[i]);
    mcWB[i] = MCMelee(defB, mcB[i]);
}
void MCGuard(ncPlayer pl) {
    pl.m_heroGuardHeld = true;
    pl.m_heroGuardExpire = time + 5;
    pl.m_heroGuardState = HERO_GUARD_HELD;
    pl.m_heroGuardParryEnd = 0;
    pl.m_heroGuardHP = pl.m_heroGuardHPMax = 2;
    pl.m_heroGrooveType = HERO_GROOVE_EX;
}

void MCSetup(void) {
    /* 0: Collier vs Collier, both swings live: nobody is hurt */
    MCPair(0, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    /* their hit is due in 0.05 s: inside the clash window */
    mcWB[0]._MeleeClashBegin(0.05, 0.05);
    mcWA[0]._MeleeClashBegin(0, 0);
    mcWA[0].DoSwingTrace();
    MC(mcB[0].health == 100 && mcA[0].health == 100, "a clash hurts nobody");
    MC(mcWA[0].m_meleeClashCancelled && mcWB[0].m_meleeClashCancelled, "both swings are spent");
    MC(fabs(mcA[0].m_meleeClashLock - 3) < 0.001 && fabs(mcB[0].m_meleeClashLock - 3) < 0.001,
        sprintf("both lose melee for 3 s (%g, %g)", mcA[0].m_meleeClashLock, mcB[0].m_meleeClashLock));
    MC(mcA[0].m_timeUntilNextAttack <= 0 && mcA[0].m_heroMeleeCooldown <= 0,
        "the EX Double Laser gates (next attack, melee cooldown) stay clear");
    ncWeapon gun = (ncWeapon)EntityDef_CreateClassname("weapon_collier_sidearm");
    gun.SetOwner(mcA[0]);
    MC(gun.CanFire(), "a gun hero keeps the primary");
    mcA[0].m_heroMeleeNextTime = 0;
    HeroActions_MeleePress(mcA[0]);
    MC(mcA[0].m_heroMeleeNextTime == 0, "the light melee press is refused");
    MC(mcA[0].velocity[0] < -200 && mcB[0].velocity[0] > 200,
        sprintf("they are pushed apart (%v, %v)", mcA[0].velocity, mcB[0].velocity));
    /* the cancelled pending hit must not fire later */
    mcWB[0]._MeleeHitThink();
    MC(mcA[0].health == 100, "the other swing's delayed hit is cancelled");

    /* 1: the other swing is still winding up (Arch's axe at 0.48 s): a normal hit */
    MCPair(1, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    mcWB[1]._MeleeClashBegin(0.48, 0.67);
    mcWA[1]._MeleeClashBegin(0, 0);
    mcWA[1].DoSwingTrace();
    MC(mcB[1].health < 100 && !mcWB[1].m_meleeClashCancelled, "a hit during the wind-up lands");

    /* 2: their swing faces away: a normal hit */
    MCPair(2, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 0);
    mcWB[2]._MeleeClashBegin(0, 0);
    mcWA[2]._MeleeClashBegin(0, 0);
    mcWA[2].DoSwingTrace();
    MC(mcB[2].health < 100 && mcA[2].m_meleeClashLock <= 0, "a swing aimed elsewhere doesn't clash");

    /* 3: Vagrant (2.5 s) vs ArchStiletto's claw on the sweep path (2 s + primary) */
    MCPair(3, "hero_archstiletto", "hero_archstiletto_melee", "hero_vagrant", "hero_vagrant_melee", 60, 180);
    mcWB[3]._MeleeClashBegin(0, 0);
    mcWA[3]._MeleeClashBegin(0.18, 0.24);
    vector at = mcB[3].origin;
    mcWA[3]._MeleeSweepTrace(at - '30 0 0', at - '10 0 0', 18);
    MC(mcB[3].health == 100, sprintf("Arch's sweep clashes (Vagrant health %g)", mcB[3].health));
    MC(fabs(mcA[3].m_meleeClashLock - 2) < 0.001 && mcA[3].m_timeUntilNextAttack <= 0,
        sprintf("Arch loses melee for 2 s (%g)", mcA[3].m_meleeClashLock));
    ncWeapon axe = (ncWeapon)EntityDef_CreateClassname("weapon_archstiletto");
    axe.SetOwner(mcA[3]);
    MC(!axe.CanFire(), "and his axe primary");
    mcA[3].m_meleeClashLock = 0;
    MC(axe.CanFire(), "the axe fires again once the lock ends");
    mcA[3].m_meleeClashLock = 2;
    MC(fabs(mcB[3].m_meleeClashLock - 2.5) < 0.001,
        sprintf("Vagrant loses melee for 2.5 s (%g)", mcB[3].m_meleeClashLock));
    ncWeapon knife = (ncWeapon)EntityDef_CreateClassname("weapon_vagrant_knife");
    knife.SetOwner(mcB[3]);
    MC(knife.CanFire(), "Vagrant can still throw the warpknife");
    mcWA[3]._MeleeSweepTrace(at - '30 0 0', at - '10 0 0', 18);
    MC(mcB[3].health == 100, "the rest of Arch's sweep is spent");

    /* 3b: their hit is due later than the window (0.16 s): we hit first */
    MCPair(11, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    mcWB[11]._MeleeClashBegin(0.16, 0.16);
    mcWA[11]._MeleeClashBegin(0, 0);
    mcWA[11].DoSwingTrace();
    MC(mcB[11].health < 100, "a hit 0.16 s before theirs lands");

    /* 4: their swing already landed: no clash, we trade */
    MCPair(4, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    mcWB[4]._MeleeClashBegin(0, 0);
    mcWB[4].DoSwingTrace();
    mcWA[4]._MeleeClashBegin(0, 0);
    mcWA[4].DoSwingTrace();
    MC(mcA[4].health < 100 && mcB[4].health < 100, "a swing that already landed only trades");

    /* 5: Guard blocks the swing and repels the swinger */
    MCPair(5, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    MCGuard(mcB[5]);
    mcWA[5]._MeleeClashBegin(0, 0);
    mcWA[5].DoSwingTrace();
    MC(mcB[5].health == 100, "guard blocks the swing");
    MC(fabs(mcA[5].velocity[0] + 320) < 1 && vlen(mcB[5].velocity) < 1,
        sprintf("the swinger is pushed back 320 u/s, the guard stays (%v, %v)", mcA[5].velocity, mcB[5].velocity));
    MC(mcA[5].m_meleeClashLock <= 0, "a block is not a clash");

    /* 6: perfect parry pushes harder */
    MCPair(6, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    MCGuard(mcB[6]);
    mcB[6].m_heroGuardParryEnd = time + 0.1;
    mcWA[6]._MeleeClashBegin(0, 0);
    mcWA[6].DoSwingTrace();
    MC(fabs(mcA[6].velocity[0] + 480) < 1, sprintf("a perfect parry pushes 480 u/s (%v)", mcA[6].velocity));

    /* 7: the hit that breaks Guard pushes nobody */
    MCPair(7, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    MCGuard(mcB[7]);
    mcB[7].m_heroGuardHP = 0;
    mcWA[7]._MeleeClashBegin(0, 0);
    mcWA[7].DoSwingTrace();
    MC(mcB[7].m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK, "third hit breaks guard");
    MC(vlen(mcA[7].velocity) < 1, sprintf("and the attacker stays to punish (%v)", mcA[7].velocity));

    /* 8: a lunging swinger loses the speed toward the guard */
    MCPair(8, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    MCGuard(mcB[8]);
    mcA[8].velocity = '900 0 0';
    mcWA[8]._MeleeClashBegin(0, 0);
    mcWA[8].DoSwingTrace();
    MC(fabs(mcA[8].velocity[0] + 320) < 1, sprintf("incoming speed is cancelled first (%v)", mcA[8].velocity));

    /* 9: pushback target cvar: defender */
    cvar_set("stiletto_guard_pushback_target", "1");
    MCPair(9, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    MCGuard(mcB[9]);
    mcWA[9]._MeleeClashBegin(0, 0);
    mcWA[9].DoSwingTrace();
    MC(vlen(mcA[9].velocity) < 1 && fabs(mcB[9].velocity[0] - 320) < 1,
        sprintf("stiletto_guard_pushback_target 1 pushes the guard instead (%v)", mcB[9].velocity));
    cvar_set("stiletto_guard_pushback_target", "0");

    /* 10: a gun hit on guard pushes nobody */
    MCPair(10, "hero_collier", "hero_collier_melee", "hero_collier", "hero_collier_melee", 48, 180);
    MCGuard(mcB[10]);
    ncDict d = spawn(ncDict);
    d.AddKey("damage", "5");
    d.AddKey("guardParry", "1");
    mcB[10].Damage(mcA[10], mcA[10], d, 1.0, '1 0 0', mcB[10].origin);
    remove(d);
    MC(mcB[10].health == 100 && vlen(mcA[10].velocity) < 1, "a blocked bullet pushes nobody");
}

void MCLater(void) { /* 1 s in */
    print(sprintf("%s: %i checks, %i failed\n", mcFails ? "MELEE_CLASH_FAILED" : "MELEE_CLASH_PASS", mcChecks, mcFails));
}
__wrap void StartFrame(void) {
    prior();
    if (!mcStage && time > 2) { mcStage = 1; mcStart = time; MCSetup(); }
    else if (mcStage == 1 && time > mcStart + 1) { mcStage = 2; MCLater(); }
}
