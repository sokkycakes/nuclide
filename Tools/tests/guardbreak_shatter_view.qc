/* Guard Break shatter view check (insert before #endlist in
 * base/src/server/progs.src, run with a cfg that takes screenshots near t=8): a bot stands in front of the local player
 * and gets its guard broken at t>8, so the burst faces the camera. */
int gbsStage;
__wrap void StartFrame(void) {
    prior();
    ncPlayer me = __NULL__, bot = __NULL__;
    for (entity e = world; (e = nextent(e));) {
        if (!(e.flags & FL_CLIENT)) continue;
        if (clienttype(e) == CLIENTTYPE_REAL) { if (!me) me = (ncPlayer)e; }
        else if (!bot) bot = (ncPlayer)e;
    }
    if (gbsStage == 0 && time > 3) { localcmd("sv addBot\n"); gbsStage++; }
    if (!me || !bot || bot.health <= 0) return;
    if (gbsStage == 1) {
        makevectors([0, me.v_angle[1], 0]);
        setorigin(bot, me.origin + v_forward * 110);
        bot.velocity = '0 0 0';
        bot.angles = bot.v_angle = [0, me.v_angle[1] + 180, 0];
        bot.fixangle = 1;
        if (time > 8) {
            Stiletto_Combat_GuardBreak(bot);
            print(sprintf("GBSHAT break bot at %f\n", time));
            gbsStage++;
        }
    }
}
