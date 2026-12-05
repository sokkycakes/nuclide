/* Two live matches and both spectator entry paths. */
#includelist
../../src/rules.src
../../base/src/rules/shared.qc
../../base/src/rules/arena.qc
../../base/src/rules/arena_session.qc
#endlist
#define CodeCallback_FrameStart Cycle_DuelFrame
#define CodeCallback_StartGameType Cycle_DuelStart
#includelist
../../base/src/rules/duel.qc
#endlist
#undef CodeCallback_FrameStart
#undef CodeCallback_StartGameType

void CodeCallback_StartGameType(void)
{
    Cycle_DuelStart();
    serverinfo.SetString("mode", "duel");
}

var bool cycleStarted;
var float cycleReport;
void CodeCallback_FrameStart(void)
{
    Cycle_DuelFrame();
    if (cycleStarted || time < 10) return;
    int count = 0;
    for (entity p = world; (p = nextent(p));)
        if (is.Client(p) && substring(p.netname, 0, 5) == "cycle") count++;
    if (time > cycleReport) {
        cycleReport = time + 5;
        print(sprintf("CYCLE_WAIT count=%i parallel=%i\n", count, (int)g_parallelPlay));
        for (entity p = world; (p = nextent(p));)
            if (substring(p.netname, 0, 5) == "cycle") print(sprintf("CYCLE_CONNECTED %s class=%s flags=%g\n", p.netname, p.classname, p.flags));
    }
    if (count != 6) return;
    cycleStarted = true;
    entity listTarget = world;
    for (entity p = world; (p = nextent(p));) {
        if (!is.Player(p) || substring(p.netname, 0, 6) != "cycleP") continue;
        userinfo.SetString(p, "*hero", "hero_collier");
        ents.Input(p, "SetTeam", "1", p);
        Arena_SetReady(Arena_PlayerMatch(p), p);
        listTarget = p;
    }
    for (entity p = world; (p = nextent(p));) {
        if (p.netname != "cycleFake" && p.netname != "cycleReal") continue;
        print(sprintf("CYCLE_SCHEDULE %s\n", p.netname));
        stuffcmd(p, "echo CYCLE_SCHEDULED\n");
        if (p.netname == "cycleFake") Arena_SetSpectator(0, p);
        for (int step = 1; step <= 10; step++)
            stuffcmd(p, sprintf("in %i set cycle_step %i\n", 6i + step * 2i, step));
        stuffcmd(p, sprintf("in 28 cmd specTarget %g\nin 28 set cycle_step 11\n", num_for_edict(listTarget)));
        stuffcmd(p, sprintf("in 30 screenshot %s.png\nin 31 echo CYCLE_DONE\n", p.netname));
    }
    print("CYCLE_STARTED\n");
}
