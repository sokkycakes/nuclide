/* Guard Break stun animation check (pair with a client cfg that goes third
 * person and turns the camera around). Breaks the local player's guard twice
 * so Stun_Begin / Stun_Loop / Stun_End can be watched and screenshotted.
 * Insert before #endlist in base/src/server/progs.src. */
int gbsTestStage;
__wrap void StartFrame(void) {
    prior();
    ncPlayer pl = __NULL__;
    for (entity e = world; (e = nextent(e));) {
        if (e.flags & FL_CLIENT) { pl = (ncPlayer)e; break; }
    }
    if (!pl || pl.health <= 0) return;
    if (gbsTestStage == 0 && time > 6) {
        Stiletto_Combat_GuardBreak(pl);
        print(sprintf("GBSTUN break at %f state %d time %f\n", time, pl.m_stilettoPunishState, pl.m_stilettoPunishTime));
        gbsTestStage++;
    } else if (gbsTestStage == 1 && pl.m_stilettoPunishState == 0) {
        print(sprintf("GBSTUN over at %f\n", time));
        gbsTestStage++;
    } else if (gbsTestStage == 2 && time > 14) {
        Stiletto_Combat_GuardBreak(pl);
        print(sprintf("GBSTUN break2 at %f time %f\n", time, pl.m_stilettoPunishTime));
        gbsTestStage++;
    } else if (gbsTestStage == 3 && pl.m_stilettoPunishState == 0) {
        print(sprintf("GBSTUN_PASS over2 at %f\n", time));
        gbsTestStage++;
    }
}
