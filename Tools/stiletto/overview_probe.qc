/* Runtime regression: the production Duel entry, spectate and hero paths. */
#includelist
../../src/rules.src
../../base/src/rules/shared.qc
../../base/src/rules/arena.qc
../../base/src/rules/arena_session.qc
#endlist
#define CodeCallback_FrameStart Overview_DuelFrame
#define CodeCallback_StartGameType Overview_DuelStart
#includelist
../../base/src/rules/duel.qc
#endlist
#undef CodeCallback_FrameStart
#undef CodeCallback_StartGameType

void CodeCallback_StartGameType(void)
{
    Overview_DuelStart();
    serverinfo.SetString("mode", "duel");
}

var int overviewStage;
var float overviewDeadline;

void Overview_Check(bool passed, string label)
{
    print(sprintf("OVERVIEW_CHECK %s %s\n", passed ? "PASS" : "FAIL", label));
}

void Overview_Pose(entity pl, string label)
{
    entity camera = find(world, classname, "info_intermission");
    vector expected = camera.origin;
    if (userinfo.GetInteger(pl,"*arena_id") == 1)
        expected += find(world,classname,"parallel_arena_geometry").origin;
    print(sprintf("OVERVIEW_POSE %s origin=%v expected=%v angles=%v expected_angles=%v\n", label, pl.origin, expected, pl.v_angle, camera.angles));
    Overview_Check(camera && vlen(pl.origin - expected) < 0.05, strcat(label, "_position"));
    /* Incoming usercmd angles can lag signon; the client probe checks the
     * rendered angle after EV_ANGLE and prediction have both run. */
}

void CodeCallback_FrameStart(void)
{
    Overview_DuelFrame();
    if (time < 8 || time < overviewDeadline || overviewStage > 5) return;
    entity pl = world;
    for (entity p = world; (p = next.Player(p));) if (p.netname == "OverviewProbe") pl = p;
    if (!pl) return;
    switch (overviewStage) {
    case 0:
        Overview_Pose(pl,"entry");
        userinfo.SetString(pl,"*overview_phase","entry");
        stuffcmd(pl,"in 1 screenshot overview-entry.png\n");
        break;
    case 1:
        CodeCallback_ClientCommand(pl,"spectate");
        userinfo.SetString(pl,"*overview_phase","spectate");
        break;
    case 2:
        Overview_Check(Arena_GetPlayerState(0,pl) == ARENASTATE_SPECTATOR && vlen(pl.origin-find(world,classname,"info_intermission").origin)>64,"spectate_leaves_camera");
        CodeCallback_ClientCommand(pl,"play");
        userinfo.SetString(pl,"*overview_phase","rejoin");
        break;
    case 3:
        Overview_Pose(pl,"rejoin");
        CodeCallback_ClientCommand(pl,"selecthero hero_collier");
        userinfo.SetString(pl,"*overview_phase","hero");
        break;
    case 4:
        Overview_Check(pl.health>0 && (pl.flags & FL_ONGROUND) && vlen(pl.origin-find(world,classname,"info_intermission").origin)>64,"hero_ground_spawn");
        if (g_parallelPlay) {
            Overview_Check(parallel.Acquire(1),"acquire_copy");
            parallel.Assign(pl,1);
            Arena_SpawnWaitingView(1,pl);
            userinfo.SetString(pl,"*overview_phase","translated");
        }
        break;
    case 5:
        if (g_parallelPlay) Overview_Pose(pl,"translated");
        print("OVERVIEW_DONE\n");
        stuffcmd(pl,"in 1 quit\n");
        localcmd("in 2 quit\n");
        break;
    }
    overviewStage++;
    overviewDeadline=time+3;
}
