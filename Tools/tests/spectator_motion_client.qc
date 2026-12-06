var int motionRemotePredictions;
var float motionReport;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    ncPlayer beforeTarget = (ncPlayer)Spectator_EntityForPlayerSlot(1);
    vector beforeOrigin = beforeTarget.origin;
    prior(w,h,focus);
    if (beforeTarget && player_localnum+1 != 1 && beforeTarget.origin != beforeOrigin)
        print("MOTION_REMOTE_RENDER_MUTATION\n");
    if (time < motionReport) return;
    motionReport = time + 0.5;
    ncPlayer target = (ncPlayer)Spectator_EntityForPlayerSlot(1);
    ncSpectator owner = (ncSpectator)Spectator_EntityForPlayerSlot(player_localnum + 1);
    print(sprintf("MOTION_ID local=%g viewed=%g phase=%s predictions=%i\n", player_localnum+1, player_localentnum, serverkey("motion_phase"), motionRemotePredictions));
    if (owner)
        print(sprintf("MOTION_OWNER phase=%s mode=%i target=%g\n", serverkey("motion_phase"), (int)owner.m_spectatingMode, owner.m_spectatingEntity));
    if (!target) return;
    print(sprintf("MOTION_CLIENT phase=%s t=%g org=%v vel=%v solid=%g move=%g\n",
        serverkey("motion_phase"), time, target.origin, target.velocity, target.solid, target.movetype));
}

__wrap void ncPlayer::Physics_Run(void)
{
    if (entnum != player_localnum + 1 && entnum > 0) {
        motionRemotePredictions++;
        if (motionRemotePredictions == 1)
            print(sprintf("MOTION_REMOTE_PREDICTION local=%g entity=%g viewed=%g\n", player_localnum+1, entnum, player_localentnum));
    }
    prior();
}
