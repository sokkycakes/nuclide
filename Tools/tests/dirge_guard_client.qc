/* Real network event, native shader rendering and lifetime regression. */
int giReceived, giShot, giDone;
int giPredraws;
bool giDiagnostic;
float giLast, giFirst;
vector giContact, giNormal;
vector giPlayerRenderOrigin;
__wrap void HeroGuardFX_Draw(ncPlayer pl, vector renderOrigin) {
    if (pl.entnum==1) giPlayerRenderOrigin=renderOrigin;
    prior(pl,renderOrigin);
}
float giHeight;
float giStandingHeight;
__wrap float GuardImpact_Draw(void) {
    if (!giDiagnostic) giPredraws++;
    return prior();
}
__wrap void GuardImpact_Spawn(vector contact, vector outward, float bodyHeight) {
    giReceived++;
    giLast = cltime;
    if (giReceived == 1) giFirst = cltime;
    giContact = contact;
    giNormal = outward;
    giHeight = bodyHeight;
    if (giReceived==1) giStandingHeight=bodyHeight;
    prior(contact, outward, bodyHeight);
    entity fx=world;
    while ((fx=find(fx,::classname,"dirge_guard_impact"))) {
        if (fabs(vlen(fx.guardImpactY)*55.43104-bodyHeight)>0.01)
            error("GUARD_IMPACT_CLIENT_FAIL: diameter does not match body height");
        if (normalize(fx.guardImpactZ)*outward > -0.999)
            error("GUARD_IMPACT_CLIENT_FAIL: authored front faces away from attacker");
        if (crossproduct(normalize(fx.guardImpactX),normalize(fx.guardImpactY))*normalize(fx.guardImpactZ)<0.999)
            error("GUARD_IMPACT_CLIENT_FAIL: mirrored basis");
    }
    if (giReceived<=5 && bodyHeight != (giReceived==3 ? giStandingHeight*0.5 : giStandingHeight))
        error("GUARD_IMPACT_CLIENT_FAIL: standing/crouch height not replicated");
}
int GI_Count(void) {
    int count = 0;
    entity fx = world;
    while ((fx = find(fx, ::classname, "dirge_guard_impact"))) count++;
    return count;
}
__wrap void CSQC_UpdateView(float w, float h, float focus) {
    prior(w,h,focus);
    if (!giReceived) return;
    // A fixed diagnostic camera makes the native effect layers easy to inspect.
    drawfill('0 0 0', [w,h], '0.025 0.03 0.045', 1, DRAWFLAG_NORMAL);
    clearscene();
    setproperty(VF_MIN, '0 0 0');
    setproperty(VF_SIZE, [w,h]);
    setproperty(VF_DRAWWORLD, 0.0);
    setproperty(VF_VIEWENTITY,0.0);
    setproperty(VF_ORIGIN, giContact + '140 -140 0');
    setproperty(VF_ANGLES, '0 135 0');
    setproperty(VF_AFOV, 40.0);
    ncPlayer pl=(ncPlayer)findfloat(world,::entnum,1);
    if (pl) {
        // The normal view has already rolled prediction back. Use the actual
        // body origin recorded during predraw, not its unpredicted snapshot.
        vector savedOrigin=pl.origin;
        float savedFlags=pl.renderflags, savedEffects=pl.effects;
        pl.origin=giPlayerRenderOrigin;
        pl.renderflags &= ~RF_EXTERNALMODEL;
        pl.effects |= EF_FULLBRIGHT;
        addentity(pl);
        pl.renderflags=savedFlags;pl.effects=savedEffects;
        pl.origin=savedOrigin;
    }
    entity fx = world;
    entity savedSelf = self;
    giDiagnostic = true;
    while ((fx = find(fx, ::classname, "dirge_guard_impact"))) {
        self = fx;
        GuardImpact_Draw();
    }
    self = savedSelf;
    giDiagnostic = false;
    renderscene();
    float age = cltime-giFirst;
    if (giReceived == 1 && giShot < 4 && age >= giShot*0.17+0.03) {
        if (giShot==1 && pl) print(sprintf("GUARD_IMPACT_ALIGNMENT: player=%v mins=%v maxs=%v shield=%v\n",pl.origin,pl.mins,pl.maxs,giContact));
        localcmd(sprintf("screenshot dirge_guard_native_%i.png\n",giShot));
        giShot++;
    }
    if (giReceived == 5 && cltime-giLast > 2 && !giDone) {
        if (giPredraws == 0) error("GUARD_IMPACT_CLIENT_FAIL: engine did not call transient predraw");
        if (GI_Count() != 0) error("GUARD_IMPACT_CLIENT_FAIL: expired entities retained");
        for (int n=0;n<40;n++) GuardImpact_Spawn(giContact,giNormal,giHeight);
        if (GI_Count() != 32) error("GUARD_IMPACT_CLIENT_FAIL: overlap cap");
        giDone = 1;
    }
    if (giDone == 1 && cltime-giLast > 2) {
        if (GI_Count() != 0) error("GUARD_IMPACT_CLIENT_FAIL: capped entities failed cleanup");
        print("GUARD_IMPACT_CLIENT_PASS: 5 network events, attacker-facing front, body-height diameter (standing/crouched), proper rotation, 32-instance cap and cleanup\n");
        giDone = 2;
        localcmd("quit\n");
    }
}
