int lungeChecks;
void LungeExpect(bool result, string label) {
    if (!result) error(strcat("ARCH_LUNGE_FAIL: ", label));
    lungeChecks++;
}
void LungeCrouch(ncPlayer pl, bool down) {
    if (down) pl.m_nuclideFlags |= VFL_CROUCHING;
    else pl.m_nuclideFlags &= ~VFL_CROUCHING;
}
/* Crouch, let the charge build for hold seconds, then right click. */
void LungeChargeAndFire(ncPlayer pl, float hold) {
    LungeCrouch(pl, true);
    input_timelength = 0;
    Stiletto_EndPhysicsFrame(pl, 0);
    LungeExpect(pl.m_stilettoLungeCharging == 1, "crouch starts charging");
    input_timelength = hold;
    Stiletto_EndPhysicsFrame(pl, 0);
    Archstiletto_AbilityPress(pl);
}
void LungeTests(void) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = pl.declclass = "hero_archstiletto";
    pl.health = 8;
    pl.v_angle = '0 0 0';
    float savedStep = input_timelength;
    vector savedMove = input_movevalues;

    /* Standing right click: quick lunge, fixed strength, with lift. */
    for (int q = 0; q < 2; q++) {
        Stiletto_Lunge_Clear(pl);
        LungeCrouch(pl, false);
        pl.m_stilettoLungeCooldown = 0;
        pl.flags = FL_ONGROUND;
        pl.v_angle = q ? '-10 90 0' : '0 0 0';
        Archstiletto_AbilityPress(pl);
        LungeExpect(!pl.m_stilettoLungeCharging, "standing press does not charge");
        LungeExpect(pl.m_stilettoLungeLaunch == STILETTO_LUNGE_LAUNCH_QUICK, "standing press queues a quick lunge");
        LungeExpect(pl.m_stilettoLungeCooldown == STILETTO_LUNGE_QUICK_COOLDOWN, "quick lunge starts cooldown");
        Stiletto_Lunge_PreMove(pl);
        LungeExpect(pl.m_stilettoLungeFlight == STILETTO_LUNGE_FLIGHT_QUICK, "quick lunge flight");
        LungeExpect(pl.velocity[2] >= STILETTO_LUNGE_QUICK_LIFT - 0.01, "quick lunge lifts");
        LungeExpect(vlen([pl.velocity[0], pl.velocity[1], 0]) > STILETTO_LUNGE_QUICK_CARRY + 100, "quick lunge is fast");
        pl.flags = 0;
        input_timelength = STILETTO_LUNGE_QUICK_TIME * 0.5;
        Stiletto_Lunge_PostMove(pl);
        LungeExpect(vlen([pl.velocity[0], pl.velocity[1], 0]) > STILETTO_LUNGE_QUICK_CARRY + 100, "quick lunge keeps speed during the burst");
        input_timelength = STILETTO_LUNGE_QUICK_TIME;
        Stiletto_Lunge_PostMove(pl);
        LungeExpect(fabs(vlen([pl.velocity[0], pl.velocity[1], 0]) - STILETTO_LUNGE_QUICK_CARRY) < 0.01, "quick lunge bleeds to carry speed");
        Archstiletto_AbilityPress(pl);
        LungeExpect(pl.m_stilettoLungeLaunch == 0, "quick lunge respects cooldown");
    }

    /* Wall re-lunge after a quick lunge repeats a quick lunge. */
    pl.m_nuclideFlags |= VFL_STILETTO_WALL;
    Archstiletto_AbilityPress(pl);
    LungeExpect(pl.m_stilettoLungeLaunch == STILETTO_LUNGE_LAUNCH_QUICK, "wall re-lunge repeats quick lunge");
    pl.m_nuclideFlags &= ~VFL_STILETTO_WALL;
    Stiletto_Lunge_Clear(pl);

    /* Crouch charge: same impulse scaling as the old held right click. */
    pl.v_angle = '0 0 0';
    for (int level = 0; level < 3; level++) {
        float hold = (float)level * STILETTO_LUNGE_CHARGE_TIME * 0.5;
        Stiletto_Lunge_Clear(pl);
        pl.m_stilettoLungeCooldown = 0;
        pl.flags = FL_ONGROUND;
        LungeChargeAndFire(pl, hold);
        LungeExpect(!pl.m_stilettoLungeCharging, "right click releases the crouch charge");
        LungeExpect(pl.m_stilettoLungeLaunch == 1, "crouch release queues a full lunge");
        Stiletto_Lunge_PreMove(pl);
        float groundSpeed = vlen(pl.velocity);
        LungeExpect(fabs(groundSpeed - (380 + 540 * max(0.25, (float)level * 0.5))) < 0.01,
            "ground impulse retains normal charge scaling");
        LungeExpect(pl.m_stilettoLungeFlight == 1 && pl.m_stilettoLungeQuickTime == 0, "charged lunge is not quick");

        Stiletto_Lunge_Clear(pl);
        pl.m_stilettoLungeCooldown = 0;
        pl.flags = 0;
        LungeChargeAndFire(pl, hold);
        LungeExpect(pl.m_stilettoLungeLaunch == STILETTO_LUNGE_LAUNCH_AIR, "air release halves impulse");
        Stiletto_Lunge_PreMove(pl);
        LungeExpect(fabs(vlen(pl.velocity) - groundSpeed * 0.5) < 0.01, "air impulse is exactly half");
        LungeExpect(pl.m_stilettoLungeCharging == 0 && pl.m_stilettoLungeCharge == 0
            && pl.m_stilettoLungeLaunch == 0, "release clears charge and consumes pending launch");
    }

    /* Standing up cancels the charge. */
    Stiletto_Lunge_Clear(pl);
    pl.m_stilettoLungeCooldown = 0;
    pl.flags = FL_ONGROUND;
    LungeCrouch(pl, true);
    input_timelength = 0.5;
    Stiletto_EndPhysicsFrame(pl, 0);
    Stiletto_EndPhysicsFrame(pl, 0);
    LungeExpect(pl.m_stilettoLungeCharge > 0.4, "charge builds while crouched");
    LungeCrouch(pl, false);
    Stiletto_EndPhysicsFrame(pl, 0);
    LungeExpect(!pl.m_stilettoLungeCharging && pl.m_stilettoLungeCharge == 0, "standing up cancels the charge");
    Archstiletto_AbilityPress(pl);
    LungeExpect(pl.m_stilettoLungeLaunch == STILETTO_LUNGE_LAUNCH_QUICK, "after cancelling, right click is a quick lunge");
    Stiletto_Lunge_Clear(pl);

    /* Crouched on cooldown: no charge until the cooldown is over. */
    pl.m_stilettoLungeCooldown = 1;
    LungeCrouch(pl, true);
    input_timelength = 0.5;
    Stiletto_EndPhysicsFrame(pl, 0);
    LungeExpect(!pl.m_stilettoLungeCharging, "no charge during cooldown");
    Archstiletto_AbilityPress(pl);
    LungeExpect(pl.m_stilettoLungeLaunch == 0, "crouched press on cooldown does nothing");
    input_timelength = 1;
    Stiletto_EndPhysicsFrame(pl, 0);
    Stiletto_EndPhysicsFrame(pl, 0);
    LungeExpect(pl.m_stilettoLungeCharging, "charge starts once cooldown ends while crouched");
    input_timelength = 2;
    Stiletto_EndPhysicsFrame(pl, 0);
    LungeExpect(pl.m_stilettoLungeCharge == STILETTO_LUNGE_CHARGE_TIME, "charge caps at full");
    Archstiletto_AbilityRelease(pl);
    LungeExpect(pl.m_stilettoLungeCharging, "letting go of right click keeps the charge");
    Archstiletto_AbilityPress(pl);
    Stiletto_Lunge_PreMove(pl);
    LungeExpect(fabs(vlen(pl.velocity) - 920) < 0.01, "full crouch charge gives full power");
    pl.m_nuclideFlags |= VFL_STILETTO_WALL;
    Archstiletto_AbilityPress(pl);
    Stiletto_Lunge_PreMove(pl);
    LungeExpect(fabs(vlen(pl.velocity) - 920) < 0.01, "wall re-lunge retains charged sequence strength");
    Stiletto_Lunge_Clear(pl);
    LungeExpect(!pl.m_stilettoLungeCharging && pl.m_stilettoLungeCharge == 0
        && pl.m_stilettoLungeLaunch == 0 && pl.m_stilettoLungeQuickTime == 0, "clear resets lunge state");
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
