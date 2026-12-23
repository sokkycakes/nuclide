/* Guard Break (sokky, 2026-12-23): the hit that takes a raised guard's last
 * Guard HP is blocked, then a 3s stun, no HP lost. Prints GUARD_BREAK_PASS. */
int gbChecks;
void GBExpect(bool result, string label) {
    if (!result) error(strcat("GUARD_BREAK_FAIL: ", label));
    gbChecks++;
}
void GBRaise(ncPlayer pl, int hp) {
    HeroActions_ClearGuard(pl);
    pl.m_heroGuardHP = hp;
    pl.m_heroGuardHPMax = 2;
    pl.m_heroGrooveType = HERO_GROOVE_EX;
    HeroActions_SetGuardHeld(pl, true);
    /* past the perfect parry window */
    pl.m_heroGuardParryEnd = time - 1;
}
void GBTick(ncPlayer pl, float dt) {
    input_timelength = dt;
    Stiletto_Combat_PostMove(pl);
}
void GBTests(void) {
    float savedStep = input_timelength;
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = pl.declclass = "hero_base";
    pl.health = pl.max_health = 8;
    pl.v_angle = '0 0 0';
    anglesToForward('0 1 0');
    pl.origin = '0 0 128';
    pl.flags = FL_ONGROUND;
    ncPlayer attacker = spawn(ncPlayer);
    attacker.origin = '128 0 128';

    GBRaise(pl, 2);
    GBExpect(pl.m_heroGuardState == HERO_GUARD_HELD, "guard up");
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 0, "first hit blocked");
    GBExpect(pl.m_heroGuardHP == 1 && pl.m_stilettoPunishState == 0, "one guard HP left, no stun");
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 0, "breaking hit still blocked");
    GBExpect(pl.m_heroGuardHP == 0, "guard HP ran out");
    GBExpect(pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK, "guard break stun");
    GBExpect(pl.m_stilettoPunishTime == STILETTO_GUARDBREAK_STUN, "grounded stun starts at 3s");
    GBExpect(pl.m_heroGuardState == HERO_GUARD_OFF && !pl.m_heroGuardHeld, "guard drops on break");
    GBExpect(pl.health == 8, "no HP lost");
    GBExpect(Stiletto_Combat_IsFullyStunned(pl), "fully stunned");
    HeroActions_SetGuardHeld(pl, true);
    GBExpect(pl.m_heroGuardState == HERO_GUARD_OFF, "can't guard while stunned");
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 5, "hits land during the stun");
    GBTick(pl, 1.0); GBTick(pl, 1.0); GBTick(pl, 0.9);
    GBExpect(pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK, "still stunned at 2.9s");
    GBTick(pl, 0.2);
    GBExpect(pl.m_stilettoPunishState == 0, "stun ends after 3s");
    HeroActions_SetGuardHeld(pl, true);
    GBExpect(pl.m_heroGuardState == HERO_GUARD_HELD, "guard can go up again after the stun");
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 5 && pl.m_stilettoPunishState == 0,
        "empty guard lets hits through without another break");

    /* Airborne break: crash down, 3s stun from landing. */
    pl.flags = 0;
    pl.m_stilettoPunishState = 0;
    GBRaise(pl, 1);
    HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false);
    GBExpect(pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK && pl.m_stilettoPunishTime == 0, "airborne break waits for landing");
    GBExpect(pl.velocity[2] < 0, "airborne break drives down");
    pl.flags = FL_ONGROUND;
    GBTick(pl, 0.016);
    GBExpect(pl.m_stilettoPunishTime == STILETTO_GUARDBREAK_STUN, "3s stun on landing");

    /* Perfect parry never breaks. */
    pl.m_stilettoPunishState = 0; pl.m_stilettoPunishTime = 0;
    GBRaise(pl, 1);
    pl.m_heroGuardParryEnd = time + 1;
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, true) == 0 && pl.m_heroGuardHP == 1
        && pl.m_stilettoPunishState == 0, "perfect parry costs nothing and doesn't break");

    pl.Destroy(); attacker.Destroy();
    input_timelength = savedStep;
    print(sprintf("GUARD_BREAK_PASS: %i native assertions\n", gbChecks));
}
int gbRan;
__wrap void StartFrame(void) {
    prior();
    if (!gbRan && time > 2) { gbRan = 1; GBTests(); }
}
