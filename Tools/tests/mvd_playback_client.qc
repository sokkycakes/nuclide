/* Test-only replay camera and input ownership instrumentation. */
var string autocvar_mvd_test_actions = "";
bool mvdActionsStarted;
void MVD_RunTestActions(void)
{
    if (!mvdActionsStarted && autocvar_mvd_test_actions != "") {
        mvdActionsStarted = true;
        localcmd(sprintf("exec %s\n", autocvar_mvd_test_actions));
    }
}
float mvdProbeAt;
__wrap void CSQC_DrawDemoSeat(int seat, float w, float h)
{
    prior(seat, w, h);
    if (cltime < mvdProbeAt) return;
    mvdProbeAt = cltime + 0.5;
    int players = 0;
    for (entity e = world; (e = nextent(e));)
        if (is.Player(e)) {
            players++;
            print(sprintf("MVD_ENTITY number=%g origin=%v eye=%v angles=%v\n",
                e.entnum, e.origin, ((ncPlayer)e).GetEyePos(), ((ncPlayer)e).v_angle));
        }
    if (players > 0) MVD_RunTestActions();
    print(sprintf("MVD_PROBE local=%g tracked=%g owner=%g players=%i origin=%v angles=%v selector=%i\n",
        player_localnum, player_localentnum, pSeat->m_ePlayer.entnum, players,
        g_view.GetCameraOrigin(), g_view.GetCameraAngle(), (int)g_webcoreArenaSelectorOpen));
    entity target = findfloat(world, ::entnum, player_localentnum);
    if (target != world && is.Player(target))
        print(sprintf("MVD_EYE_ERROR %g\n", vlen(g_view.GetCameraOrigin() - ((ncPlayer)target).GetEyePos())));
}

float mvdLiveProbeAt;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w, h, focus);
    if (isdemo() || cltime < mvdLiveProbeAt) return;
    mvdLiveProbeAt = cltime + 1;
    entity me = g_seats[0].m_ePlayer;
    if (me != world && (me.classname == "ncPlayer" || me.classname == "spectator"))
        MVD_RunTestActions();
    print(sprintf("MVD_LIVE local=%g entity=%g class=%s origin=%v\n",
        player_localnum, me.entnum, me.classname, g_viewSeats[0].GetCameraOrigin()));
}
