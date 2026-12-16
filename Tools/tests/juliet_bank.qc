/* Juliet ability tool: real hero_juliet def routed through HeroActions. */
int julietBankChecks;
void BankExpect(bool result, string label) {
    if (!result) error(strcat("JULIET_BANK_FAIL: ", label));
    julietBankChecks++;
}
ncPlayer BankPlayer(string hero) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = pl.declclass = hero;
    pl.SetMovetype(MOVETYPE_WALK);
    pl.flags |= FL_CLIENT | FL_ONGROUND;
    pl.health = pl.max_health = 4;
    setorigin(pl, '16 48 -260');
    return pl;
}
void SetMove(ncPlayer pl, vector move) {
    input_movevalues = move;
    pl.movement = move;
}
/* What a live server sees: button 11 never arrives in SSQC usercmds, so the
 * reliable nuclide_abi_grapple cmd is the press and release. */
void BankTap(ncPlayer pl) {
    HeroActions_HeroToolPress(pl);
    HeroActions_HeroToolRelease(pl);
}
bool Near(float a, float b) { return fabs(a - b) < 0.001; }
void BankChecks(void) {
    int oldButtons = input_buttons;
    vector oldMove = input_movevalues;
    input_buttons = 0;
    ncPlayer pl = BankPlayer("hero_juliet");
    SetMove(pl, '0 0 0');
    BankExpect(pl.GetDefString("hero_tool") == "juliet", "hero_juliet routes the ability to her tool");

    BankExpect(Juliet_ChargePercent(0) == 0 && Juliet_ChargePercent(0.999) == 99
        && Juliet_ChargePercent(1) == 100, "only a full shot displays 100 percent");
    BankExpect(Juliet_StoredStage(0) == 0 && Juliet_StoredStage(.25) == 1
        && Juliet_StoredStage(.55) == 2 && Juliet_StoredStage(.85) == 3, "ability pips match the bank tiers");
    /* ---- Bank ---- */
    pl.m_julietCharging = 1;
    pl.m_julietChargeLevel = 0.6;
    pl.m_julietMoveLatch = 1;
    HeroActions_HeroToolPress(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.6), "reliable cmd press while charging banks the level");
    BankExpect(pl.m_julietChargeLevel == 0 && !pl.m_julietCharging && !pl.m_julietMoveLatch,
        "banking empties and stops the gun");
    pl.m_julietChargeLevel = 0.5;
    HeroActions_HeroToolPress(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.6) && Near(pl.m_julietChargeLevel, 0.5),
        "duplicate press before release is ignored");
    HeroActions_HeroToolRelease(pl);

    input_buttons = INPUT_HERO_TOOL;
    HeroActions_InputFrame(pl, INPUT_HERO_TOOL, 0);
    input_buttons = 0;
    HeroActions_InputFrame(pl, 0, INPUT_HERO_TOOL);
    BankExpect(Near(pl.m_julietStoredCharge, 0.5) && pl.m_julietChargeLevel == 0,
        "input-frame button edge (client prediction) banks too");

    pl.m_julietCharging = 1;
    pl.m_julietChargeLevel = 0.2;
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.5) && Near(pl.m_julietChargeLevel, 0.2)
        && pl.m_julietCharging, "below the first orb tier cannot bank (charging mode not yet built)");

    pl.m_julietCharging = 0;
    pl.m_julietChargeLevel = 1.0;
    BankTap(pl);
    BankExpect(pl.m_julietStoredCharge == 1 && pl.m_julietChargeLevel == 0,
        "guard/jump-stored level banks without active charging");

    pl.m_julietChargeLevel = 0.3;
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.3), "a weaker charge still replaces the bank");

    pl.m_julietChargeLevel = 0.9;
    pl.m_julietDashRecovery = 0.4;
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.3) && Near(pl.m_julietChargeLevel, 0.9),
        "dodge recovery blocks the tool");
    pl.m_julietDashRecovery = 0;

    pl.m_heroGuardState = HERO_GUARD_HELD;
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.3), "guard blocks the tool");
    pl.m_heroGuardState = HERO_GUARD_OFF;

    /* ---- Standing reload ---- */
    pl.m_julietChargeLevel = 0;
    pl.m_julietStoredCharge = 0.6;
    pl.m_timeUntilNextAttack = 1.45;
    SetMove(pl, '200 0 0');
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.6) && !pl.m_julietCharging, "held movement is not the standing mode");
    input_movevalues = '0 0 0';
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.6) && !pl.m_julietCharging,
        "server cmd path reads the player's last usercmd movement");
    SetMove(pl, '0 0 0');
    pl.flags &= ~FL_ONGROUND;
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.6) && !pl.m_julietCharging, "midair is not the standing mode");
    pl.flags |= FL_ONGROUND;
    BankExpect(pl.m_julietReloadSequence == 0, "banking and refused presses do not flash");
    SetMove(pl, '4 4 0');
    BankTap(pl);
    BankExpect(pl.m_julietReloadSequence == 1, "Quick Reload bumps the body-flash sequence once");
    BankExpect(Near(pl.m_julietChargeLevel, 0.6) && pl.m_julietCharging && pl.m_julietStoredCharge == 0,
        "idle press reloads the gun to the banked level and resumes charging");
    BankExpect(pl.m_timeUntilNextAttack == 0, "reload clears the post-shot fire lock");
    SetMove(pl, '0 0 0');
    BankExpect(Juliet_ChargePress(pl) && !pl.m_julietCharging && pl.m_julietChargeLevel == 0
        && Near(pl.m_timeUntilNextAttack, 1.45), "next primary fires the reloaded tier immediately");

    pl.m_timeUntilNextAttack = 0;
    BankTap(pl);
    BankExpect(!pl.m_julietCharging && pl.m_julietChargeLevel == 0, "empty bank does nothing when idle");

    pl.m_julietStoredCharge = 1.0;
    pl.m_timeUntilNextAttack = 1.7;
    pl.movement = '200 0 0';
    input_buttons = INPUT_HERO_TOOL;
    HeroActions_InputFrame(pl, INPUT_HERO_TOOL, 0);
    input_buttons = 0;
    HeroActions_InputFrame(pl, 0, INPUT_HERO_TOOL);
    BankExpect(pl.m_julietChargeLevel == 1 && pl.m_julietCharging && pl.m_timeUntilNextAttack == 0,
        "input-frame edge reads this frame's movement and reloads a full charge");
    pl.movement = '0 0 0';

    pl.m_julietCharging = 0;
    pl.m_julietChargeLevel = 0;
    pl.m_julietStoredCharge = 0.3;
    pl.health = 0;
    BankTap(pl);
    BankExpect(Near(pl.m_julietStoredCharge, 0.3) && !pl.m_julietCharging, "dead players cannot use the tool");
    pl.health = 4;

    Juliet_ChargeReset(pl);
    BankExpect(pl.m_julietStoredCharge == 0, "death/respawn/hero swap reset clears the bank");

    ncPlayer arch = BankPlayer("hero_archstiletto");
    BankExpect(arch.GetDefString("hero_tool") == "lunge", "other heroes keep their own tool");

    pl.Destroy();
    arch.Destroy();
    input_buttons = oldButtons;
    input_movevalues = oldMove;
    print(sprintf("JULIET_BANK_PASS: %i native assertions\n", julietBankChecks));
    localcmd("quit\n");
}
int bankTestStage;
__wrap void StartFrame(void) {
    prior();
    if (!bankTestStage && time > 2) { bankTestStage = 1; BankChecks(); }
}
