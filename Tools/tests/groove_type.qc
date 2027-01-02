/* Groove Type: EX or Drive (sokky 2027-01-02). Drive starts with
 * groove_drive_charges (5) charges, never regains one, and pays one per use
 * of the hero's EX move; Guard is free. Insert before #endlist in
 * base/src/server/progs.src; prints GROOVE_TYPE_PASS. */
int gtChecks, gtFails;
float gtLane;
void GTE(bool ok, string label) {
    gtChecks++;
    if (!ok) { gtFails++; print(strcat("GROOVE_TYPE_FAIL: ", label, "\n")); }
}
ncPlayer GTPlayer(string hero, vector at, float yaw) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = "player";
    pl.declclass = hero;
    pl._isPlayer = true;
    pl.flags |= FL_CLIENT;
    pl.health = pl.max_health = 4;
    pl.SetMovetype(MOVETYPE_WALK);
    pl.SetSolid(SOLID_SLIDEBOX);
    pl.MakeVulnerable();
    setsize(pl, '-16 -16 -24', '16 16 32');
    setorigin(pl, at);
    pl.v_angle = pl.angles = [0, yaw, 0];
    pl.velocity = '0 0 0';
    pl.flags |= FL_ONGROUND;
    HeroActions_InitResources(pl);
    pl.nextthink = 0;
    return pl;
}
vector GTLane(void) { gtLane++; return [1500, -5000 + gtLane * 600, 6000]; }
/* what InitResources does for a player whose *groove is "drive" */
void GTMakeDrive(ncPlayer pl) {
    pl.m_heroGrooveType = HERO_GROOVE_DRIVE;
    pl.m_drive = pl.m_driveMax;
    pl.m_ex = 0;
}

void GTDefaults(void) {
    ncPlayer pl = GTPlayer("hero_beaumont", GTLane(), 0);
    GTE(pl.m_heroGrooveType == HERO_GROOVE_EX, "EX unless Drive is picked");
    GTE(pl.m_driveMax == 5 * HERO_DRIVE_PIP_COST, "Drive holds 5 charges");
    GTE(HeroActions_DriveCharges(pl) == 0, "an EX player has no Drive charges");
    pl.Destroy();
}

void GTDriveSpends(void) {
    float start = time;
    ncPlayer jul = GTPlayer("hero_juliet", GTLane(), 0);
    GTMakeDrive(jul);
    GTE(HeroActions_DriveCharges(jul) == 5, "Drive starts with all 5 charges");
    GTE(HeroActions_GrooveReady(jul), "EX move ready on a Drive charge");
    GTE(HeroActions_CanUseAction(jul, "psycho_nova"), "Drive can use the hero's EX move");
    for (int i = 0; i < 5; i++) {
        time = start + 1.0 * (i + 1);
        int before = jul.m_heroGrooveActionSequence;
        HeroActions_RequestSlot(jul, 0, "groove");
        GTE(jul.m_heroGrooveActionSequence == before + 1, sprintf("use %i fires the EX move", i + 1));
        GTE(HeroActions_DriveCharges(jul) == 4 - i, sprintf("use %i costs one charge", i + 1));
    }
    time = start + 7.0;
    GTE(!HeroActions_GrooveReady(jul), "no charges, no EX move");
    int seq = jul.m_heroGrooveActionSequence;
    HeroActions_RequestSlot(jul, 0, "groove");
    GTE(jul.m_heroGrooveActionSequence == seq, "a sixth use does nothing");
    /* no regen, in any range of an enemy */
    ncPlayer foe = GTPlayer("hero_vagrant", jul.origin + [100, 0, 0], 180);
    foe.team = 2; jul.team = 1;
    for (int t = 0; t < 100; t++) HeroActions_UpdateGauge(jul, 0.1f);
    GTE(jul.m_drive == 0 && jul.m_ex == 0, "Drive never regains a charge");
    time = start;
    jul.Destroy(); foe.Destroy();
}

void GTDriveRelease(void) {
    float start = time;
    ncPlayer jul = GTPlayer("hero_juliet", GTLane(), 0);
    GTMakeDrive(jul);
    jul.m_drive = HERO_DRIVE_PIP_COST;	/* the last charge */
    time = start + 1.0;
    int before = jul.m_heroGrooveActionSequence;
    HeroActions_RequestGrooveRelease(jul);
    GTE(jul.m_heroGrooveActionSequence == before + 1, "Shift release spends the last charge");
    GTE(jul.m_drive == 0, "and it is gone");
    time = start;
    jul.Destroy();
}

void GTGuardFree(void) {
    ncPlayer pl = GTPlayer("hero_beaumont", GTLane(), 0);
    ncPlayer atk = GTPlayer("hero_vagrant", pl.origin + [100, 0, 0], 180);
    GTMakeDrive(pl);
    pl.m_heroGuardHP = 2;
    HeroActions_SetGuardHeld(pl, true);
    pl.m_heroGuardParryEnd = 0;	/* not a perfect parry */
    float left = HeroActions_ApplyGuardDamageRules(pl, atk, 1, false);
    GTE(left == 0, "Guard blocks for a Drive player");
    GTE(pl.m_heroGuardHP == 1, "the block costs Guard HP");
    GTE(HeroActions_DriveCharges(pl) == 5, "and no Drive charge");
    pl.Destroy(); atk.Destroy();
}

void GTEXUnchanged(void) {
    float start = time;
    ncPlayer jul = GTPlayer("hero_juliet", GTLane(), 0);
    jul.m_ex = jul.m_exMax - 1;
    GTE(!HeroActions_GrooveReady(jul), "EX needs a full bar");
    jul.m_ex = jul.m_exMax;
    time = start + 1.0;
    HeroActions_RequestSlot(jul, 0, "groove");
    GTE(jul.m_ex == 0, "EX spends the whole bar");
    GTE(jul.m_drive == 0, "an EX player never has Drive");
    time = start;
    jul.Destroy();
}

void GTMagnumCancel(void) {
    float start = time;
    ncPlayer col = GTPlayer("hero_collier", GTLane(), 0);
    GTMakeDrive(col);
    time = start + 1.0;
    HeroActions_RequestSlot(col, 0, "groove");
    GTE(HeroEXMagnum_Zoomed(col) && HeroActions_DriveCharges(col) == 4, "Magnum zoom costs a Drive charge");
    HeroEXMagnum_Cancel(col, autocvar_ex_magnum_cancelKeep);
    GTE(HeroActions_DriveCharges(col) == 4, "backing out keeps no part of a charge");
    time = start;
    col.Destroy();
}

void GTRun(void) {
    GTDefaults();
    GTDriveSpends();
    GTDriveRelease();
    GTGuardFree();
    GTEXUnchanged();
    GTMagnumCancel();
    if (gtFails == 0) print(sprintf("GROOVE_TYPE_PASS: %i assertions\n", gtChecks));
    else print(sprintf("GROOVE_TYPE_FAILED: %i of %i\n", gtFails, gtChecks));
    localcmd("quit\n");
}
bool gtRan;
__wrap void StartFrame(void){prior();if(!gtRan&&time>2){gtRan=true;GTRun();}}
