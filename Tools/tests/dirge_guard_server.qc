/* Disposable test server: drive the actual Player::Damage path. */
int giSent, giStep;
float giNext;
__wrap void HeroGuardImpact_Send(ncPlayer victim, entity attacker, vector dir, vector pos) {
    giSent++;
    prior(victim, attacker, dir, pos);
}
__wrap void StartFrame(void) {
    prior();
    if (time < 4 || time < giNext || giStep > 7) return;
    ncPlayer pl = (ncPlayer)find(world, ::classname, "player");
    if (!pl || pl.health <= 0) return;
    giNext = time + 1.5;
    if (giStep == 7) {
        if (giSent != 5) error(sprintf("GUARD_IMPACT_SERVER_FAIL: expected 5 events, got %i",giSent));
        print("GUARD_IMPACT_SERVER_PASS: parry, partial, linger, overlapping hits; no unguarded/rear/depleted events\n");
        giStep++;
        return;
    }
    pl.health = 100;
    vector savedMins=pl.mins, savedMaxs=pl.maxs;
    if (giStep == 5) {
        vector crouchMaxs=savedMaxs;
        crouchMaxs[2]=savedMins[2]+(savedMaxs[2]-savedMins[2])*0.5;
        setsize(pl,savedMins,crouchMaxs);
    }
    pl.m_stilettoInvulnEnd = 0;
    pl.m_julietDashRecovery = 0;
    pl.m_heroGrooveType = HERO_GROOVE_EX;
    pl.m_heroGuardHP = pl.m_heroGuardHPMax = 2;
    pl.view_ofs = '0 0 64';
    pl.v_angle = '0 0 0';
    anglesToForward('0 1 0');
    HeroActions_ClearGuard(pl);
    if (giStep != 2) HeroActions_SetGuardHeld(pl, true);
    if (giStep != 0 && giStep != 6) pl.m_heroGuardParryEnd = 0;
    if (giStep == 4) pl.m_heroGuardHP = 0;
    if (giStep == 5) HeroActions_SetGuardHeld(pl, false);
    ncPlayer atk = spawn(ncPlayer);
    atk.origin = pl.origin + (giStep == 3 ? '-128 0 0' : '128 0 0');
    ncDict damage = spawn(ncDict);
    damage.AddKey("damage", "3");
    damage.AddKey("guardParry", "1");
    damage.AddKey("noArmor", "1");
    int before = giSent;
    vector dir = giStep == 3 ? '1 0 0' : '-1 0 0';
    vector contact = pl.origin + '22 0 50';
    pl.Damage(atk, atk, damage, 1, dir, contact);
    if (giStep == 6) pl.Damage(atk, atk, damage, 1, dir, contact + '0 12 0');
    setsize(pl,savedMins,savedMaxs);
    int expected = (giStep == 0 || giStep == 1 || giStep == 5) ? 1 : (giStep == 6 ? 2 : 0);
    if (giSent-before != expected) error(sprintf("GUARD_IMPACT_SERVER_FAIL: stage %i delta %i",giStep,giSent-before));
    print(sprintf("GUARD_IMPACT_SERVER_STAGE: %i events=%i health=%g\n",giStep,giSent,pl.health));
    HeroActions_ClearGuard(pl);
    remove(damage);
    atk.Destroy();
    giStep++;
}
