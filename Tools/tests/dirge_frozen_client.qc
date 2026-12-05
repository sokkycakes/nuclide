int fgTestOn, fgTestOff, fgTestQuads, fgTestNormal, fgTestShot, fgTestDone;
bool fgTestDiagnostic;
float fgTestFirst;
int fgTestBirthChecks;

__wrap void FrozenGlints_Queue(ncPlayer pl, vector org) {
    bool before = pl.m_frozenGlintsActive;
    prior(pl,org);
    if (before != pl.m_frozenGlintsActive) {
        if (pl.m_frozenGlintsActive) {
            fgTestOn++;
            if (!fgTestFirst) fgTestFirst=cltime;
        } else fgTestOff++;
    }
}
__wrap void DirgeSparkle_DrawTinted(vector center, vector right, vector up, float ticks, vector tint) {
    if (ticks<0 || ticks>=32) error("FROZEN_GLINTS_CLIENT_FAIL: invalid sprite age");
    if (fabs(normalize(right)*normalize(up)) > 0.001) error("FROZEN_GLINTS_CLIENT_FAIL: billboard axes");
    if (tint != '1 1 1.25') error("FROZEN_GLINTS_CLIENT_FAIL: Blizzard tint");
    fgTestQuads++;
    prior(center,right,up,ticks,tint);
}
__wrap void FrozenGlints_DrawPlayer(ncPlayer pl, vector org, vector right, vector up) {
    int before=fgTestQuads;
    if (!fgTestBirthChecks) {
        vector previous=FrozenGlints_Offset(pl,0);
        float low=previous[2], high=previous[2];
        for (int n=1;n<64;n++) {
            vector pos=FrozenGlints_Offset(pl,n);
            if (vlen(pos-previous)<0.5) error("FROZEN_GLINTS_CLIENT_FAIL: repeated birth position");
            vector horizontal=pos;horizontal[2]=0;
            if (vlen(horizontal)<24) error("FROZEN_GLINTS_CLIENT_FAIL: birth inside body");
            low=min(low,pos[2]);high=max(high,pos[2]);previous=pos;
        }
        if (high-low<24) error("FROZEN_GLINTS_CLIENT_FAIL: insufficient vertical spread");
        int savedSeed=pl.m_frozenGlintsSeed;
        previous=FrozenGlints_Offset(pl,0);
        pl.m_frozenGlintsSeed++;
        vector nextFreeze=FrozenGlints_Offset(pl,0);
        pl.m_frozenGlintsSeed=savedSeed;
        if (vlen(nextFreeze-previous)<0.5) error("FROZEN_GLINTS_CLIENT_FAIL: freeze repeats same layout");
        fgTestBirthChecks=64;
    }
    prior(pl,org,right,up);
    if (fgTestQuads-before > 10) error("FROZEN_GLINTS_CLIENT_FAIL: ten-glint bound");
    if (!fgTestDiagnostic) fgTestNormal++;
}
__wrap void CSQC_UpdateView(float w, float h, float focus) {
    prior(w,h,focus);
    ncPlayer pl=(ncPlayer)findfloat(world,::entnum,1);
    if (!pl || !fgTestFirst) return;
    fgTestDiagnostic=true;
    drawfill('0 0 0',[w,h],'0.025 0.03 0.045',1,DRAWFLAG_NORMAL);
    clearscene();
    vector target=pl.origin+[0,0,(pl.mins[2]+pl.maxs[2])*0.5];
    vector camera=target+'0 -180 0';
    setproperty(VF_MIN,'0 0 0');
    setproperty(VF_SIZE,[w,h]);
    setproperty(VF_DRAWWORLD,0.0);
    setproperty(VF_VIEWENTITY,0.0);
    setproperty(VF_ORIGIN,camera);
    setproperty(VF_ANGLES,'0 90 0');
    setproperty(VF_AFOV,40.0);
    float savedFlags=pl.renderflags, savedEffects=pl.effects;
    pl.renderflags &= ~RF_EXTERNALMODEL;
    pl.effects |= EF_FULLBRIGHT;
    addentity(pl);
    HeroGuardFX_DrawModel(pl,pl);
    pl.renderflags=savedFlags;pl.effects=savedEffects;
    FrozenGlints_Queue(pl,pl.origin);
    int queued=fgCount;
    FrozenGlints_Queue(pl,pl.origin);
    if (fgCount != queued) error("FROZEN_GLINTS_CLIENT_FAIL: duplicate scene queue");
    renderscene();
    int before=fgTestQuads;
    FrozenGlints_Render();
    if (fgCount || before != fgTestQuads) error("FROZEN_GLINTS_CLIENT_FAIL: stale scene queue");
    if (!FrozenGlints_Active(pl) && queued) error("FROZEN_GLINTS_CLIENT_FAIL: glints after thaw/mode change");
    float age=cltime-fgTestFirst;
    if (fgTestShot==0 && age>1.4) { localcmd("screenshot dirge_frozen_native.png\n");fgTestShot++; }
    if (fgTestShot==1 && age>2.4) { localcmd("screenshot dirge_frozen_later_native.png\n");fgTestShot++; }
    if (fgTestShot==2 && fgTestOff==1) { localcmd("screenshot dirge_thawed_native.png\n");fgTestShot++; }
    fgTestDiagnostic=false;
    if (time>18 && !fgTestDone) {
        if (fgTestOn != 3 || fgTestOff != 3 || fgTestNormal<=0 || fgTestQuads<=0)
            error(sprintf("FROZEN_GLINTS_CLIENT_FAIL: on=%i off=%i render=%i sprites=%i",fgTestOn,fgTestOff,fgTestNormal,fgTestQuads));
        print(sprintf("FROZEN_GLINTS_CLIENT_PASS: on=%i off=%i normal_views=%i sprites=%i random_birth_checks=%i; bounded ages/count, correct tint and axes, no duplicates/stale queue\n",fgTestOn,fgTestOff,fgTestNormal,fgTestQuads,fgTestBirthChecks));
        fgTestDone=1;
        localcmd("quit\n");
    }
}
