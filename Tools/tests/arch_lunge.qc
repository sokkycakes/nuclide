int lungeChecks;
void LungeExpect(bool result, string label) {
    if (!result) error(strcat("ARCH_LUNGE_FAIL: ", label));
    lungeChecks++;
}
void LungeTests(void) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = pl.declclass = "hero_archstiletto";
    pl.health = 8;
    pl.v_angle = '0 0 0';
    float savedStep = input_timelength;
    vector savedMove = input_movevalues;
    for (int level = 0; level < 3; level++) {
        float hold = (float)level * STILETTO_LUNGE_CHARGE_TIME * 0.5;
        Stiletto_Lunge_Clear(pl);
        pl.m_stilettoLungeCooldown = 0;
        pl.flags = FL_ONGROUND;
        Archstiletto_AbilityPress(pl);
        LungeExpect(pl.m_stilettoLungeCharging == 1, "ground press starts charging");
        input_timelength = hold;
        Stiletto_EndPhysicsFrame(pl, 0);
        Archstiletto_AbilityRelease(pl);
        Stiletto_Lunge_PreMove(pl);
        float groundSpeed = vlen(pl.velocity);
        LungeExpect(fabs(groundSpeed - (380 + 540 * max(0.25, (float)level * 0.5))) < 0.01,
            "ground impulse retains normal charge scaling");
        Stiletto_Lunge_Clear(pl);
        pl.m_stilettoLungeCooldown = 0;
        pl.flags = 0;
        Archstiletto_AbilityPress(pl);
        LungeExpect(pl.m_stilettoLungeCharging == 1, "air press starts charging");
        Stiletto_EndPhysicsFrame(pl, 0);
        Stiletto_Lunge_PostMove(pl);
        LungeExpect(pl.m_stilettoLungeCharging == 1, "airborne movement preserves charge");
        Archstiletto_AbilityRelease(pl);
        LungeExpect(pl.m_stilettoLungeLaunch == STILETTO_LUNGE_LAUNCH_AIR,
            "air release records reduced impulse before prediction");
        Stiletto_Lunge_PreMove(pl);
        LungeExpect(fabs(vlen(pl.velocity) - groundSpeed * 0.5) < 0.01,
            "air impulse is exactly half at tap, partial, and full charge");
        LungeExpect(pl.m_stilettoLungeCharging == 0 && pl.m_stilettoLungeCharge == 0
            && pl.m_stilettoLungeLaunch == 0, "release clears charge and consumes pending launch");
    }
    Stiletto_Lunge_Clear(pl);
    pl.m_stilettoLungeCooldown = 0;
    pl.flags = FL_ONGROUND;
    Archstiletto_AbilityPress(pl);
    pl.flags = 0;
    input_timelength = 2;
    Stiletto_EndPhysicsFrame(pl, 0);
    Stiletto_Lunge_PostMove(pl);
    LungeExpect(pl.m_stilettoLungeCharging && pl.m_stilettoLungeCharge == STILETTO_LUNGE_CHARGE_TIME,
        "leaving ledge keeps charge, capped at full");
    Archstiletto_AbilityRelease(pl);
    pl.v_angle = '-30 45 0';
    Stiletto_Lunge_PreMove(pl);
    LungeExpect(fabs(vlen(pl.velocity) - 460) < 0.01 && pl.velocity[2] > 200,
        "air lunge halves total look-directed impulse including vertical component");
    Stiletto_Lunge_Clear(pl);
    Archstiletto_AbilityPress(pl);
    LungeExpect(!pl.m_stilettoLungeCharging, "air charge respects normal cooldown");
    pl.m_stilettoLungeCooldown = 0;
    Archstiletto_AbilityPress(pl);
    pl.m_stilettoLungeCharge = STILETTO_LUNGE_CHARGE_TIME;
    pl.flags = FL_ONGROUND;
    Archstiletto_AbilityRelease(pl);
    Stiletto_Lunge_PreMove(pl);
    LungeExpect(fabs(vlen(pl.velocity) - 920) < 0.01, "landing before release gives grounded power");
    pl.m_nuclideFlags |= VFL_STILETTO_WALL;
    Archstiletto_AbilityPress(pl);
    Stiletto_Lunge_PreMove(pl);
    LungeExpect(fabs(vlen(pl.velocity) - 920) < 0.01, "existing wall re-lunge retains its sequence strength");
    Stiletto_Lunge_Clear(pl);
    LungeExpect(!pl.m_stilettoLungeCharging && pl.m_stilettoLungeCharge == 0
        && pl.m_stilettoLungeLaunch == 0, "cancel clears charge visuals and pending launch");
    pl.Destroy();
    input_timelength = savedStep;
    input_movevalues = savedMove;
    print(sprintf("ARCH_LUNGE_PASS: %i native assertions\n", lungeChecks));
    localcmd("quit\n");
}
int lungeRan;
__wrap void StartFrame(void) {
    prior();
    if (!lungeRan && time > 2) { lungeRan = 1; LungeTests(); }
}
