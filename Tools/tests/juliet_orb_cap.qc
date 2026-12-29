/* At most two of Juliet's charged orbs in the world (sokky, 2026-12-23):
 * with two out she can't start, resume or reload a charge. Pea shots don't
 * count. Insert before #endlist in base/src/server/progs.src; prints
 * JULIET_ORB_CAP_PASS. */
int orbCapChecks;
void OrbCapExpect(bool result, string label) {
    if (!result) error(strcat("JULIET_ORB_CAP_FAIL: ", label));
    orbCapChecks++;
}
ncPlayer OrbCapPlayer(void) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = pl.declclass = "hero_juliet";
    pl.SetMovetype(MOVETYPE_WALK);
    pl.flags |= FL_CLIENT | FL_ONGROUND;
    pl.health = pl.max_health = 4;
    setorigin(pl, '16 48 -260');
    return pl;
}
/* Fire at a given level the way the gun does: charging, then press. */
bool OrbCapFire(ncPlayer pl, float level) {
    pl.m_timeUntilNextAttack = 0;
    pl.m_julietCharging = 1;
    pl.m_julietChargeLevel = level;
    return Juliet_ChargePress(pl);
}
int OrbCapCount(ncPlayer pl, string cls) {
    int n = 0;
    for (entity e = world; (e = find(e, ::classname, cls));) {
        if (e.owner == pl) n++;
    }
    return n;
}
void OrbCapRemove(ncPlayer pl, string cls) {
    for (entity e = world; (e = find(e, ::classname, cls));) {
        if (e.owner == pl) { remove(e); return; }
    }
}
void OrbCapTap(ncPlayer pl) {
    HeroActions_HeroToolPress(pl);
    HeroActions_HeroToolRelease(pl);
}
void OrbCapTests(void) {
    int oldButtons = input_buttons;
    vector oldMove = input_movevalues;
    input_buttons = 0;
    input_movevalues = '0 0 0';
    ncPlayer pl = OrbCapPlayer();
    ncPlayer other = OrbCapPlayer();
    pl.movement = other.movement = '0 0 0';

    OrbCapExpect(!Juliet_OrbCapReached(pl) && pl.m_julietOrbsOut == 0, "no orbs out at spawn");

    OrbCapExpect(OrbCapFire(pl, 0.6) && OrbCapCount(pl, "projectile_juliet_near") == 1,
        "first charged shot fires a near orb");
    OrbCapExpect(pl.m_julietOrbsOut == 1, "the near orb is counted as soon as it spawns");

    OrbCapExpect(OrbCapFire(pl, 0.1) && OrbCapCount(pl, "projectile_juliet_min") == 1,
        "a pea shot still fires with one orb out");
    OrbCapExpect(pl.m_julietOrbsOut == 1, "pea shots don't count toward the cap");

    OrbCapExpect(OrbCapFire(pl, 0.3) && OrbCapCount(pl, "projectile_juliet_mid") == 1,
        "second charged shot fires a mid orb");
    OrbCapExpect(pl.m_julietOrbsOut == 2 && Juliet_OrbCapReached(pl), "two orbs out reaches the cap");

    /* Fresh charge start is refused. */
    pl.m_timeUntilNextAttack = 0;
    pl.m_julietCharging = 0;
    pl.m_julietChargeLevel = 0;
    OrbCapExpect(!Juliet_ChargePress(pl) && !pl.m_julietCharging, "with two orbs out a press can't start a charge");

    /* A stored level (guard, jump, dodge) can't resume, and is kept. */
    pl.m_julietChargeLevel = 0.7;
    OrbCapExpect(!Juliet_ChargePress(pl) && !pl.m_julietCharging && pl.m_julietChargeLevel == 0.7,
        "a stored charge can't resume into a third orb and stays stored");

    /* Banking is allowed (it fires nothing); reloading the bank is not. */
    OrbCapTap(pl);
    OrbCapExpect(pl.m_julietStoredCharge == 0.7 && pl.m_julietChargeLevel == 0,
        "the ability still banks a stored level at the cap");
    OrbCapTap(pl);
    OrbCapExpect(!pl.m_julietCharging && pl.m_julietStoredCharge == 0.7 && pl.m_julietChargeLevel == 0,
        "quick reload can't put a banked charge back in the gun at the cap");

    /* Live PMove recount: no new orbs appear while capped. */
    input_buttons = INPUT_PRIMARY;
    self = pl;
    Juliet_ChargePMove(pl);
    OrbCapExpect(pl.m_julietOrbsOut == 2 && OrbCapCount(pl, "projectile_juliet_mid")
        + OrbCapCount(pl, "projectile_juliet_near") == 2, "still exactly two orbs after a capped frame");
    input_buttons = 0;

    /* The cap is per Juliet. */
    OrbCapExpect(!Juliet_OrbCapReached(other), "another Juliet's cap isn't touched by these orbs");
    OrbCapExpect(OrbCapFire(other, 1.0) && other.m_julietOrbsOut == 1 && pl.m_julietOrbsOut == 2,
        "another Juliet fires her own orb");

    /* One orb gone: charging works again, from the bank too. */
    OrbCapRemove(pl, "projectile_juliet_mid");
    Juliet_ChargePMove(pl);
    OrbCapExpect(pl.m_julietOrbsOut == 1 && !Juliet_OrbCapReached(pl), "an orb leaving the world frees a slot");
    pl.m_timeUntilNextAttack = 0;
    OrbCapTap(pl);
    OrbCapExpect(pl.m_julietCharging && pl.m_julietChargeLevel == 0.7 && pl.m_julietStoredCharge == 0,
        "quick reload works again once a slot is free");
    pl.m_timeUntilNextAttack = 0;
    OrbCapExpect(Juliet_ChargePress(pl) && pl.m_julietOrbsOut == 2, "that shot is the second orb");

    pl.m_timeUntilNextAttack = 0;
    pl.m_julietCharging = 0;
    pl.m_julietChargeLevel = 0;
    OrbCapExpect(!Juliet_ChargePress(pl), "capped again after refilling");

    OrbCapRemove(pl, "projectile_juliet_near");
    pl.m_timeUntilNextAttack = 0;
    OrbCapExpect(Juliet_ChargePress(pl) && pl.m_julietCharging, "a fresh charge starts once a slot is free");
    pl.m_timeUntilNextAttack = 0;
    pl.m_julietChargeLevel = 1.0;
    OrbCapExpect(Juliet_ChargePress(pl) && OrbCapCount(pl, "projectile_juliet_full") == 1
        && pl.m_julietOrbsOut == 2, "full orbs count too");

    Juliet_ChargeReset(pl);
    pl.Destroy();
    other.Destroy();
    input_buttons = oldButtons;
    input_movevalues = oldMove;
    print(sprintf("JULIET_ORB_CAP_PASS: %i native assertions\n", orbCapChecks));
    localcmd("quit\n");
}
int orbCapRan;
__wrap void StartFrame(void) {
    prior();
    if (!orbCapRan && time > 2) { orbCapRan = 1; OrbCapTests(); }
}
