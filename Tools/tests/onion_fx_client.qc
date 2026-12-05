/* Native client regression: real movement triggers and independent bone storage. */
int onionChecks;
bool onionTestsRan;
ncPlayer onionFixture;
float onionFixtureStart;
int onionFixtureShot;
static void OnionExpect(bool result, string label) {
    if (!result) error(strcat("ONION_TEST_FAIL: ", label));
    onionChecks++;
}
static int OnionCount(ncPlayer pl) {
    int count = 0;
    for (int i = 0; i < 6; i++) if (pl.m_onionGhosts[i]) count++;
    return count;
}
static void OnionTests(void) {
    float savedTime = cltime;
    float savedSequence = input_sequence;
    vector savedAngles = input_angles;
    ncPlayer pl = spawn(ncPlayer);
    setmodel(pl, "models/player/joker.iqm");
    pl.health = 100;
    pl.scale = 1;
    pl.frame = 9;
    pl.frame1time = 0.12;
    pl.skeletonindex = skel_create(pl.modelindex);
    skel_build(pl.skeletonindex, pl, pl.modelindex, 0, 0, 0, 1);
    OnionExpect(skel_get_numbones(pl.skeletonindex) > 0, "real IQM skeleton loaded");
    StilettoOnionFX_Draw(pl, pl.origin, false);
    pl.flags = 0;
    pl.waterlevel = WATERLEVEL_OUTSIDE;
    pl.m_nuclideFlags = 0;
    pl.m_stilettoPrevButtons = 0;
    pl.m_pmoveHookVelocity = [0,0,0];
    pl.m_stilettoAirDodgeCharges = 1;
    pl.m_stilettoAirStallCharges = 1;
    input_sequence = 100;
    input_angles = [0,0,0];
    Stiletto_PmGunjumpAir(pl, INPUT_JUMP, [200,0,0]);
    OnionExpect(pl.m_stilettoEchoSequence == 100 && pl.m_stilettoEchoKind == 1, "dash uses input command ID");
    StilettoOnionFX_Draw(pl, pl.origin, false);
    entity ghost = pl.m_onionGhosts[0];
    OnionExpect(OnionCount(pl) == 1, "dash starts with one pose");
    OnionExpect(ghost.skeletonindex != pl.skeletonindex, "ghost owns its skeleton");
    vector bone = skel_get_bonerel(ghost.skeletonindex, 1);
    skel_set_bone(pl.skeletonindex, 1, bone + [10,0,0]);
    OnionExpect(skel_get_bonerel(ghost.skeletonindex, 1) == bone, "live bone mutation cannot move saved pose");
    StilettoOnionFX_Draw(pl, pl.origin, false);
    OnionExpect(OnionCount(pl) == 1, "second view does not sample twice");
    pl.m_stilettoEchoSequence = 0;
    StilettoOnionFX_Draw(pl, pl.origin, false);
    pl.m_stilettoAirDodgeCharges = 1;
    Stiletto_PmGunjumpAir(pl, INPUT_JUMP, [200,0,0]);
    StilettoOnionFX_Draw(pl, pl.origin, false);
    OnionExpect(OnionCount(pl) == 1 && pl.m_onionSeenSequence == 100, "rollback and replay do not restart event");
    for (int i = 1; i < 14; i++) {
        cltime = savedTime + (float)i * 0.031;
        StilettoOnionFX_Draw(pl, [(float)i * 6,0,0], false);
    }
    OnionExpect(OnionCount(pl) <= 6 && pl.m_onionNextSample < savedTime + 0.22, "bounded pool and finite burst");
    StilettoOnionFX_Clear(pl);
    OnionExpect(OnionCount(pl) == 0, "clear frees all ghost entities");
    input_sequence = 200;
    pl.m_stilettoAirStallCharges = 1;
    Stiletto_PmGunjumpAir(pl, INPUT_JUMP, [0,0,0]);
    StilettoOnionFX_Draw(pl, pl.origin, false);
    OnionExpect(pl.m_stilettoEchoKind == 2 && OnionCount(pl) == 1 && pl.m_onionEmitUntil == 0, "stall freezes one pose without travelling emission");
    pl.health = 0;
    StilettoOnionFX_Draw(pl, pl.origin, false);
    OnionExpect(OnionCount(pl) == 0, "death releases ghosts");
    pl.health = 100;
    input_sequence = 300;
    pl.m_stilettoAirStallCharges = 1;
    Stiletto_PmGunjumpAir(pl, INPUT_JUMP | INPUT_STILETTO_DASH, [0,0,0]);
    StilettoOnionFX_Draw(pl, pl.origin, false);
    OnionExpect(pl.m_stilettoEchoKind == 1 && OnionCount(pl) == 1, "acro drop uses dash trail");
    cltime += 0.01;
    StilettoOnionFX_Draw(pl, [1000,0,0], false);
    OnionExpect(OnionCount(pl) == 0, "teleport clears history");
    pl.m_stilettoEchoSequence = 400;
    StilettoOnionFX_Draw(pl, [1000,0,0], false);
    pl.AddVFlags(VFL_FAKESPEC);
    StilettoOnionFX_Draw(pl, [1000,0,0], false);
    OnionExpect(OnionCount(pl) == 0, "spectator clears history");
    pl.RemoveVFlags(VFL_FAKESPEC);
    pl.m_stilettoEchoSequence = 500;
    StilettoOnionFX_Draw(pl, [1000,0,0], false);
    pl.m_heroWarpTime = 1.6;
    pl.m_stilettoEchoKind = 3;
    pl.m_stilettoEchoSequence = 600;
    for (int step = 0; step < 40; step++) {
        cltime += 0.04;
        StilettoOnionFX_Draw(pl, [1000 + (float)step * 200,0,0], false);
    }
    OnionExpect(OnionCount(pl) == 6 && pl.m_onionNextSample > cltime,
        "warp emits continuously for full transit, including large distance steps");
    OnionExpect(pl.m_onionGhosts[0].onionKind == 3,
        "warp reuses the owned render-only onion history");
    pl.m_heroWarpTime = 0;
    cltime += 0.1;
    StilettoOnionFX_Draw(pl, pl.m_onionLastOrigin, false);
    float lastWarpSample = pl.m_onionNextSample;
    cltime += 0.1;
    StilettoOnionFX_Draw(pl, pl.m_onionLastOrigin, false);
    OnionExpect(pl.m_onionNextSample == lastWarpSample, "warp stops emitting on arrival");
    pl.OnRemoveEntity();
    OnionExpect(OnionCount(pl) == 0, "entity removal releases history");
    skel_delete(pl.skeletonindex);
    remove(pl);
    input_sequence = savedSequence;
    input_angles = savedAngles;
    cltime = savedTime;
    print(sprintf("ONION_TEST_PASS: %i native assertions\n", onionChecks));
}
__wrap void CSQC_UpdateView(float w, float h, float focus) {
    if (!onionTestsRan) {
        prior(w,h,focus);
        onionTestsRan = true;
        OnionTests();
        onionFixture = spawn(ncPlayer);
        setmodel(onionFixture, "models/player/joker.iqm");
        onionFixture.scale = 1;
        onionFixture.health = 100;
        onionFixture.frame = 9;
        onionFixture.frame1time = 0.12;
        onionFixture.skeletonindex = skel_create(onionFixture.modelindex);
        skel_build(onionFixture.skeletonindex, onionFixture, onionFixture.modelindex, 0, 0, 0, 1);
        onionFixtureStart = cltime;
    }
    bool stall = cltime - onionFixtureStart >= 3;
    clearscene();
    setproperty(VF_DRAWWORLD, 0);
    setproperty(VF_DRAWENGINESBAR, 0);
    setproperty(VF_MIN, [0,0,0]);
    setproperty(VF_SIZE, [w,h,0]);
    setproperty(VF_ORIGIN, [0,-230,65]);
    setproperty(VF_ANGLES, [12,90,0]);
    setproperty(VF_FOV, [65,40,0]);
    onionFixture.m_onionInitialized = true;
    onionFixture.m_onionKind = stall ? 2 : 1;
    onionFixture.m_onionLastDraw = cltime;
    onionFixture.m_onionLastOrigin = [0,0,0];
    StilettoOnionFX_Clear(onionFixture);
    if (stall) {
        StilettoOnionFX_Capture(onionFixture, [0,0,0]);
        onionFixture.m_onionGhosts[0].onionBorn = cltime - 0.055;
        onionFixture.origin = [0,0,0];
    } else {
        for (int i = 0; i < 6; i++) {
            StilettoOnionFX_Capture(onionFixture, [-70 + (float)i*23,0,0]);
            onionFixture.m_onionGhosts[i].onionBorn = cltime - (float)(5-i)*0.027;
        }
        onionFixture.origin = [68,0,0];
    }
    StilettoOnionFX_Draw(onionFixture, [0,0,0], true);
    addentity(onionFixture);
    renderscene();
    if (cltime - onionFixtureStart > 1.5 && onionFixtureShot == 0) {
        localcmd("screenshot onion_dash_test.png\n");
        onionFixtureShot = 1;
    }
    if (cltime - onionFixtureStart > 4.5 && onionFixtureShot == 1) {
        localcmd("screenshot onion_stall_test.png\n");
        onionFixtureShot = 2;
    }
    if (cltime - onionFixtureStart > 5) localcmd("quit\n");
}
