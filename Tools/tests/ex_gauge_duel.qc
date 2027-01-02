/* EX gauge over duel rounds (sokky 2027-01-02) with two live bots: the
 * meter carries into the next round, the loser gets +50 (after the +25
 * for the killing hit), and a new match starts empty. Run on bulwark-ded
 * with +set g_gametype duel +set bot_minClients 2 +set duel_setFirstTo 0 +set duel_roundLimit 2 +map duel_terraces
 * (compile base/src/rules first); prints EX_GAUGE_DUEL_PASS. */
ncPlayer gdA, gdB;
int gdStage, gdChecks, gdFails;
float gdAt;
void GDE(bool ok, string label) {
    gdChecks++;
    if (!ok) { gdFails++; print(strcat("EX_GAUGE_DUEL_FAIL: ", label, "\n")); }
}
bool GD_Live(void) {
    return (gdA.health > 0 && gdB.health > 0 && userinfo.GetInteger(gdA, "*exrounds") == 1i
        && userinfo.GetInteger(gdB, "*exrounds") == 1i && !gdA.IsFakeSpectator() && !gdB.IsFakeSpectator());
}
void GD_Kill(ncPlayer victim, ncPlayer killer) {
    ncDict d = spawn(ncDict);
    d.AddKey("damage", "99"); d.AddKey("noGod", "1"); d.AddKey("unblockable", "1"); d.AddKey("noArmor", "1");
    victim.Damage(killer, killer, d, 1.0, [1, 0, 0], victim.origin);
    remove(d);
}
__wrap void StartFrame(void)
{
    prior();
    if (gdStage < 0 || time < 5) return;
    if (!gdA || !gdB) {
        for (entity e = world; (e = next.Player(e));) {
            if (!gdA) gdA = (ncPlayer)e; else if (e != gdA) gdB = (ncPlayer)e;
        }
        return;
    }
    static float gdReady;
    if (gdStage == 0 && time > gdReady) { gdReady = time + 3; clientcommand(gdA, "ready"); clientcommand(gdB, "ready"); }
    if (time > 240) { print("EX_GAUGE_DUEL_FAILED: timed out at stage ", itos(gdStage), "\n"); gdStage = -1; return; }
    if (gdStage == 0 && GD_Live()) {
        /* round 1 live */
        gdAt = time; gdStage = 1;
        print(sprintf("GD round1 A %g B %g\n", gdA.m_ex, gdB.m_ex));
        GDE(gdA.m_ex < 10 && gdB.m_ex < 10, "round 1 starts (nearly) empty");
    }
    if (gdStage == 1 && time > gdAt + 1.0) {
        gdA.m_ex = 40; gdB.m_ex = 10;
        GD_Kill(gdB, gdA);
        print(sprintf("GD killed B: A %g B %g\n", gdA.m_ex, gdB.m_ex));
        GDE(gdB.m_ex == 35, "the killing hit gave B 25");
        gdStage = 2; gdAt = time;
    }
    if (gdStage == 2 && time > gdAt + 1.0 && GD_Live()) {
        print(sprintf("GD round2 A %g B %g\n", gdA.m_ex, gdB.m_ex));
        GDE(gdA.m_ex >= 40 && gdA.m_ex <= 60, "the winner keeps the meter (plus regen)");
        GDE(gdB.m_ex >= 85 && gdB.m_ex <= 100, "the loser keeps it and gets 50 on top");
        gdStage = 3; gdAt = time;
    }
    if (gdStage == 3 && time > gdAt + 1.0) {
        gdA.m_ex = 60; gdB.m_ex = 70;
        GD_Kill(gdB, gdA);
        gdStage = 4; gdAt = time;
    }
    if (gdStage == 4 && time > gdAt + 1.0 && GD_Live()) {
        print(sprintf("GD next match A %g B %g round %s\n", gdA.m_ex, gdB.m_ex, serverkey("arena_round")));
        GDE(gdA.m_ex < 15 && gdB.m_ex < 15, "a new match starts empty");
        gdStage = -1;
        if (gdFails == 0) print(sprintf("EX_GAUGE_DUEL_PASS: %i checks\n", gdChecks));
        else print(sprintf("EX_GAUGE_DUEL_FAILED: %i of %i\n", gdFails, gdChecks));
    }
}
