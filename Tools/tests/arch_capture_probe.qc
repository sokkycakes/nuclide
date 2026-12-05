#includelist
../../src/rules.src
../../base/src/rules/shared.qc
../../base/src/rules/arena.qc
../../base/src/rules/arena_session.qc
../../base/src/rules/arena_bots.qc
#endlist
#define CodeCallback_FrameStart ArchCapture_ProductionFrame
#includelist
../../base/src/rules/archstiletto.qc
../../base/src/rules/arena_heroes.qc
#endlist
#undef CodeCallback_FrameStart
int captureChecks;
bool captureDone;
void CaptureCheck(bool ok, string label)
{
    if (!ok) error(strcat("ARCH_CAPTURE_FAIL: ", label));
    captureChecks++;
    print(strcat("ARCH_CAPTURE_PASS: ", label, "\n"));
}
void CapturePlace(entity pl, vector delta)
{
    setorigin(pl, g_archCaptureOrigin + [0,0,36] + delta);
    pl.velocity = [0,0,0];
    pl.flags |= FL_ONGROUND;
}
int CaptureTestTick(void)
{
    g_archCaptureLastTick = time - 0.1;
    return Arch_RoundWinTest(0);
}
void CodeCallback_FrameStart(void)
{
    ArchCapture_ProductionFrame();
    if (captureDone || Arena_GetState(0) != ARENA_LIVE) return;
    captureDone = true;
    entity boss = Arena_CompetitorAt(0,0);
    entity challenger = Arena_CompetitorAt(0,1);
    CaptureCheck(boss && challenger, "real competitors");
    CaptureCheck(vlen(g_archCaptureOrigin - [16,48,-368]) < 1, "center platform floor");
    CaptureCheck(g_arena[0].SuddenNoTimer, "old round deadline disabled");
    CaptureCheck(g_archDeadline - time > 79 && g_archDeadline - time <= 80, "80 second unlock");
    CapturePlace(boss, [0,0,0]); CapturePlace(challenger, [400,0,0]);
    CaptureCheck(CaptureTestTick() == 0 && g_archCaptureProgress == 0, "locked point cannot capture");
    g_archDeadline = time - 1;
    CaptureCheck(CaptureTestTick() == 0 && g_archCaptureOpen, "unlock does not award timeout win");
    CaptureCheck(g_archCaptureSide == 1 && g_archCaptureProgress > 0, "boss starts capture");
    Arch_PublishHud();
    CaptureCheck(serverinfo.GetInteger("arch_capture_open") == 1 && serverinfo.GetInteger("arch_capture_contested") == 0, "HUD shows unlocked uncontested point");
    float saved = g_archCaptureProgress;
    CapturePlace(challenger, [48,0,0]);
    CaptureCheck(CaptureTestTick() == 0 && g_archCaptureContested && g_archCaptureProgress == saved, "contested capture pauses");
    Arch_PublishHud();
    CaptureCheck(serverinfo.GetInteger("arch_capture_contested") == 1, "HUD shows contest");
    CapturePlace(boss, [400,0,0]);
    CaptureTestTick();
    CaptureCheck(g_archCaptureSide == 2 && g_archCaptureProgress <= 0.101, "opponent starts fresh capture");
    CapturePlace(challenger, [400,0,0]); CaptureTestTick();
    CaptureCheck(g_archCaptureProgress == 0 && g_archCaptureSide == 0, "empty point resets");
    CapturePlace(challenger, [0,0,-80]);
    CaptureCheck(!Arch_InCapture(challenger), "under platform excluded");
    CapturePlace(challenger, [0,0,32]);
    CaptureCheck(!Arch_InCapture(challenger), "above platform excluded");
    CapturePlace(challenger, [0,0,0]); challenger.flags &= ~FL_ONGROUND;
    CaptureCheck(!Arch_InCapture(challenger), "airborne excluded");
    CapturePlace(challenger, [113,0,0]);
    CaptureCheck(!Arch_InCapture(challenger), "outside wall excluded");
    CapturePlace(challenger, [112,0,0]);
    CaptureCheck(Arch_InCapture(challenger), "boundary included");
    g_archCaptureSide = 2; g_archCaptureProgress = autocvar_arch_captureTime;
    CaptureCheck(CaptureTestTick() == 2, "challenger capture wins");
    CapturePlace(challenger, [400,0,0]); CapturePlace(boss, [0,0,0]);
    g_archCaptureSide = 1; g_archCaptureProgress = autocvar_arch_captureTime;
    CaptureCheck(CaptureTestTick() == 1, "boss capture wins");
    g_archCaptureProgress = 0;
    int timedResult = 0;
    for (int tick = 0; tick < 40; tick++) timedResult = CaptureTestTick();
    CaptureCheck(timedResult == 0 && g_archCaptureProgress > 3.9, "four seconds is not enough");
    for (int tick = 0; tick < 20; tick++) timedResult = CaptureTestTick();
    CaptureCheck(timedResult == 1, "sustained hold reaches capture duration");
    boss.health = 0;
    CaptureCheck(CaptureTestTick() == 2, "boss death still wins for challengers");
    boss.health = 100; challenger.health = 0;
    CaptureCheck(CaptureTestTick() == 1, "challenger wipe still wins for boss");
    Arch_RoundStart(0);
    CaptureCheck(g_archCaptureProgress == 0 && !g_archCaptureOpen && !g_archCaptureContested && g_archCaptureSide == 0, "new round resets objective");
    print(sprintf("ARCH_CAPTURE_DONE %i assertions\n", captureChecks));
    localcmd("quit\n");
}
