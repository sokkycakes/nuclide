/* Isolated movement/replication regression, no duel round transitions. */
var float motionStart;
var float motionReport;
var int motionPhase = -1;
var ncPlayer motionTarget;
var ncPlayer motionFake;
var ncSpectator motionReal;
var vector motionSpawn;
__wrap void StartFrame(void)
{
    prior();
    if (!motionStart) {
        motionTarget = (ncPlayer)find(world, ::netname, "motionTarget");
        motionFake = (ncPlayer)find(world, ::netname, "motionFake");
        motionReal = (ncSpectator)find(world, ::netname, "motionReal");
        if (time < 12 || !motionTarget._isPlayer || !motionFake._isPlayer || !motionReal) return;
        changeClass(motionTarget, "hero_vagrant");
        motionTarget.MakePlayer();
        motionFake.MakeTempSpectator();
        motionTarget.MakeInvulnerable();
        motionTarget.SetTeam(1);
        motionSpawn = motionTarget.origin + [0,0,180];
        motionStart = time;
    }
    int phase = (int)((time - motionStart) / 4);
    if (phase > 8) return;
    if (phase != motionPhase) {
        motionPhase = phase;
        motionFake.Unspectate();
        motionReal.Unspectate();
        setorigin(motionFake, motionSpawn + [400,400,0]);
        setorigin(motionReal, motionSpawn + [400,-400,0]);
        setorigin(motionTarget, motionSpawn);
        motionTarget.velocity = [0,0,0];
        motionTarget.flags &= ~FL_ONGROUND;
        motionTarget.SendFlags |= PLAYER_ORIGIN | PLAYER_VELOCITY | PLAYER_FLAGS;
        ncSpectator observer = phase < 4 ? (ncSpectator)motionFake : motionReal;
        if (phase == 1 || phase == 5) observer.m_spectatingMode = SPECMODE_THIRDPERSON;
        if (phase == 2 || phase == 6) observer.m_spectatingMode = SPECMODE_FIRSTPERSON;
        if (phase == 3 || phase == 7) observer.m_spectatingMode = SPECMODE_LOCKEDCHASE;
        if (phase != 0 && phase != 4 && phase != 8) {
            observer.m_spectatingEntity = num_for_edict(motionTarget);
            observer.WarpToTarget();
            print(sprintf("MOTION_OBSERVER phase=%i id=%g target=%g valid=%i mode=%i org=%v solid=%g\n", phase, num_for_edict(observer), observer.m_spectatingEntity, (int)observer.IsValidChaseTarget(motionTarget), (int)observer.m_spectatingMode, observer.origin, observer.solid));
        }
        motionFake.SendFlags = UPDATE_ALL;
        motionReal.SendFlags = UPDATE_ALL;
        forceinfokey(world, "motion_phase", itos(phase));
        print(sprintf("MOTION_PHASE %i start=%v\n", phase, motionTarget.origin));
    }
    if (time < motionReport) return;
    motionReport = time + 0.5;
    tracebox(motionTarget.origin, motionTarget.mins, motionTarget.maxs, motionTarget.origin, MOVE_NORMAL, motionTarget);
    print(sprintf("MOTION_SERVER phase=%i t=%g org=%v vel=%v solid=%g move=%g stuck=%g\n",
        phase, time-motionStart, motionTarget.origin, motionTarget.velocity, motionTarget.solid, motionTarget.movetype,
        trace_startsolid));
}
