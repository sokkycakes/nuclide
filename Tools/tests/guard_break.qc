/* Guard Break (sokky, 2026-12-23, rule fixed 2026-12-29): two Guard HP block
 * two hits for free; the third hit with guard up breaks it (blocked, 3s stun,
 * no HP lost). Guard HP refills when the stun ends. Later breaks stun 5s,
 * then 8s (count per round). Prints GUARD_BREAK_PASS. */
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
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 0, "second hit blocked");
    GBExpect(pl.m_heroGuardHP == 0 && pl.m_stilettoPunishState == 0, "second hit is free: no break");
    GBExpect(pl.m_heroGuardState == HERO_GUARD_HELD, "guard still up with 0 guard HP");
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 0, "breaking third hit still blocked");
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
    GBExpect(pl.m_heroGuardHP == 0, "no guard HP back during the stun");
    GBTick(pl, 0.2);
    GBExpect(pl.m_stilettoPunishState == 0, "stun ends after 3s");
    GBExpect(pl.m_heroGuardHP == 2, "surviving the break refills guard HP");
    HeroActions_SetGuardHeld(pl, true);
    GBExpect(pl.m_heroGuardState == HERO_GUARD_HELD, "guard can go up again after the stun");
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 0 && pl.m_heroGuardHP == 1
        && pl.m_stilettoPunishState == 0, "refilled guard blocks for free again");

    /* Guard raised at 0 guard HP: the first hit breaks it. */
    GBRaise(pl, 0);
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false) == 0
        && pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK, "empty guard breaks on the next hit");
    GBTick(pl, 3.1);
    GBExpect(pl.m_stilettoPunishState == 0 && pl.m_heroGuardHP == 2, "and refills afterwards");

    /* Guard HP never regenerates on its own. */
    GBRaise(pl, 1);
    HeroActions_ClearGuard(pl);
    GBTick(pl, 5.0); GBTick(pl, 5.0);
    GBExpect(pl.m_heroGuardHP == 1, "no guard HP regen outside a break");

    /* Airborne break: crash down, 3s stun from landing. */
    pl.flags = 0;
    pl.m_stilettoPunishState = 0;
    GBRaise(pl, 1);
    HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false);
    GBExpect(pl.m_stilettoPunishState == 0, "airborne: last guard HP blocks for free");
    HeroActions_ApplyGuardDamageRules(pl, attacker, 5, false);
    GBExpect(pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK && pl.m_stilettoPunishTime == 0, "airborne break waits for landing");
    GBExpect(pl.velocity[2] < 0, "airborne break drives down");
    pl.flags = FL_ONGROUND;
    GBTick(pl, 0.016);
    GBExpect(pl.m_stilettoPunishTime == STILETTO_GUARDBREAK_STUN, "3s stun on landing");

    /* Perfect parry never breaks. */
    pl.m_stilettoPunishState = 0; pl.m_stilettoPunishTime = 0;
    GBRaise(pl, 0);
    pl.m_heroGuardParryEnd = time + 1;
    GBExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 5, true) == 0 && pl.m_heroGuardHP == 0
        && pl.m_stilettoPunishState == 0, "perfect parry costs nothing and doesn't break");

    /* Escalating stuns: 3s, 5s, then 8s; the count lives in the *gbreaks
     * userinfo key, so this needs a real client slot. */
    entity oldSelf = self;
    self = spawnclient();
    GBExpect(self != world, "got a client slot");
    ClientConnect();
    ncPlayer c = (ncPlayer)self;
    self = oldSelf;
    c.classname = c.declclass = "hero_base";
    c.health = c.max_health = 8;
    c.v_angle = '0 0 0';
    c.origin = '0 0 128';
    c.flags = FL_ONGROUND;
    GBExpect(userinfo.GetInteger(c, "*gbreaks") == 0, "connect clears the break count");
    float expectStun[4] = {3, 5, 8, 8};
    for (int n = 0; n < 4; n++) {
        c.m_stilettoPunishState = 0; c.m_stilettoPunishTime = 0;
        GBRaise(c, 0);
        HeroActions_ApplyGuardDamageRules(c, attacker, 5, false);
        GBExpect(c.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK
            && c.m_stilettoPunishTime == expectStun[n], sprintf("break %i stuns %gs", n + 1, expectStun[n]));
    }
    GBExpect(userinfo.GetInteger(c, "*gbreaks") == 4, "four breaks counted");
    /* the rules progs clears the key at round start */
    userinfo.SetString(c, "*gbreaks", "");
    c.m_stilettoPunishState = 0; c.m_stilettoPunishTime = 0;
    GBRaise(c, 0);
    HeroActions_ApplyGuardDamageRules(c, attacker, 5, false);
    GBExpect(c.m_stilettoPunishTime == STILETTO_GUARDBREAK_STUN, "cleared count starts at 3s again");
    /* airborne: the landing stun uses the count too */
    c.m_stilettoPunishState = 0; c.m_stilettoPunishTime = 0;
    c.flags = 0;
    GBRaise(c, 0);
    HeroActions_ApplyGuardDamageRules(c, attacker, 5, false);
    GBExpect(c.m_stilettoPunishTime == 0, "airborne second break waits for landing");
    c.flags = FL_ONGROUND;
    GBTick(c, 0.016);
    GBExpect(c.m_stilettoPunishTime == STILETTO_GUARDBREAK_STUN2, "second break lands into 5s");
    dropclient(c);

    pl.Destroy(); attacker.Destroy();
    input_timelength = savedStep;
    print(sprintf("GUARD_BREAK_PASS: %i native assertions\n", gbChecks));
}
int gbRan;
__wrap void StartFrame(void) {
    prior();
    if (!gbRan && time > 2) { gbRan = 1; GBTests(); }
}
