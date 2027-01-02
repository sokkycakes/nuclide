/* Drive charges over duel rounds (sokky 2027-01-02) with two live bots:
 * A picks Drive, B stays EX. A's charges carry from round to round with no
 * regen, and a new match (sets off) starts full. Run on bulwark-ded with
 * +set g_gametype duel +set bot_minClients 2 +set duel_setFirstTo 0 +set duel_roundLimit 2 +map duel_terraces
 * (compile base/src/rules first); prints GROOVE_TYPE_DUEL_PASS. */
ncPlayer gtdA, gtdB;
int gtdStage, gtdChecks, gtdFails;
float gtdAt;
void GTDE(bool ok, string label) {
    gtdChecks++;
    if (!ok) { gtdFails++; print(strcat("GROOVE_TYPE_DUEL_FAIL: ", label, "\n")); }
}
/* arena_round reads "Round 2 / 2" */
float GTD_Round(void) { tokenize(serverkey("arena_round")); return stof(argv(1)); }
bool GTD_Live(void) {
    return (gtdA.health > 0 && gtdB.health > 0 && !gtdA.IsFakeSpectator() && !gtdB.IsFakeSpectator()
        && serverkey("arena_state") == "LIVE");
}
void GTD_Kill(ncPlayer victim, ncPlayer killer) {
    ncDict d = spawn(ncDict);
    d.AddKey("damage", "99"); d.AddKey("noGod", "1"); d.AddKey("unblockable", "1"); d.AddKey("noArmor", "1");
    victim.Damage(killer, killer, d, 1.0, [1, 0, 0], victim.origin);
    remove(d);
}
__wrap void StartFrame(void)
{
    prior();
    if (gtdStage < 0 || time < 5) return;
    if (!gtdA || !gtdB) {
        for (entity e = world; (e = next.Player(e));) {
            if (!gtdA) gtdA = (ncPlayer)e; else if (e != gtdA) gtdB = (ncPlayer)e;
        }
        /* what "cmd groove_type drive" does (clientcommand() skips the game) */
        if (gtdA) HeroActions_SetGrooveType(gtdA, "drive");
        return;
    }
    static float gtdReady;
    if (gtdStage == 0 && time > gtdReady) { gtdReady = time + 3; clientcommand(gtdA, "ready"); clientcommand(gtdB, "ready"); }
    if (time > 240) { print("GROOVE_TYPE_DUEL_FAILED: timed out at stage ", itos(gtdStage), "\n"); gtdStage = -1; return; }
    if (gtdStage == 0 && GTD_Live()) {
        gtdAt = time; gtdStage = 1;
        print(sprintf("GTD round1 A type %i drive %i B type %i\n", gtdA.m_heroGrooveType, gtdA.m_drive, gtdB.m_heroGrooveType));
        GTDE(gtdA.m_heroGrooveType == HERO_GROOVE_DRIVE, "A spawned on Drive");
        GTDE(HeroActions_DriveCharges(gtdA) == 5, "with all 5 charges");
        GTDE(gtdB.m_heroGrooveType == HERO_GROOVE_EX, "B stays EX");
        GTDE(userinfo.GetString(gtdA, "*groove") == "drive", "the pick is userinfo *groove");
    }
    if (gtdStage == 1 && time > gtdAt + 1.0) {
        HeroActions_SpendGroove(gtdA);
        HeroActions_SpendGroove(gtdA);
        GTDE(HeroActions_DriveCharges(gtdA) == 3, "two EX moves leave 3");
        GTD_Kill(gtdB, gtdA);
        gtdStage = 2; gtdAt = time;
    }
    if (gtdStage == 2 && time > gtdAt + 1.0 && GTD_Live()) {
        print(sprintf("GTD round2 A drive %i round %s\n", gtdA.m_drive, serverkey("arena_round")));
        GTDE(HeroActions_DriveCharges(gtdA) == 3, "the next round keeps the 3 (no refill, no regen)");
        HeroActions_SpendGroove(gtdA);
        gtdStage = 3; gtdAt = time;
    }
    if (gtdStage == 3 && time > gtdAt + 1.0) {
        GTD_Kill(gtdA, gtdB);	/* A dies: still no refill */
        gtdStage = 4; gtdAt = time;
    }
    if (gtdStage == 4 && time > gtdAt + 1.0 && GTD_Live()) {
        print(sprintf("GTD round3 A drive %i round %s\n", gtdA.m_drive, serverkey("arena_round")));
        if (GTD_Round() > 1) {
            GTDE(HeroActions_DriveCharges(gtdA) == 2, "dying doesn't refill Drive");
            GTD_Kill(gtdB, gtdA);
            gtdStage = 5; gtdAt = time;
        } else {
            GTDE(HeroActions_DriveCharges(gtdA) == 5, "a new match starts full");
            gtdStage = 6;
        }
    }
    if (gtdStage == 5 && time > gtdAt + 1.0 && GTD_Live()) {
        print(sprintf("GTD next A drive %i round %s\n", gtdA.m_drive, serverkey("arena_round")));
        GTDE(GTD_Round() <= 1 && HeroActions_DriveCharges(gtdA) == 5, "a new match starts full");
        gtdStage = 6;
    }
    if (gtdStage == 6) {
        gtdStage = -1;
        if (gtdFails == 0) print(sprintf("GROOVE_TYPE_DUEL_PASS: %i checks\n", gtdChecks));
        else print(sprintf("GROOVE_TYPE_DUEL_FAILED: %i of %i\n", gtdFails, gtdChecks));
        localcmd("quit\n");
    }
}
