var int jcSeenPhase = -1;
float jcPhaseAt;
bool jcCaptured;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w,h,focus);
    string phaseText = serverkey("jc_phase");
    if (!STRING_SET(phaseText)) return;
    int phase = stoi(phaseText);
    if (phase != jcSeenPhase) {
        jcSeenPhase=phase; jcPhaseAt=cltime; jcCaptured=false;
        if (cvar_string("name") == "chargeOwner")
            localcmd(sprintf("setang \"%g 0 0\"\n",cvar("jc_test_pitch")));
    }
    if (jcCaptured || cltime-jcPhaseAt < 1) return;
    ncPlayer target = (ncPlayer)findfloat(world,::entnum,1);
    if (!target || target.declclass != "hero_juliet") return;
    bool observer = cvar_string("name") == "chargeObserver";
    float expected = phase < 3 ? (float)phase/2 : 0;
    bool ok = !observer || (fabs(target.m_julietChargeLevel-expected)<0.08
        && target.m_julietCharging == (phase<3));
    print(sprintf("JC_REMOTE %s phase=%i level=%g size=%g observer=%i\n",
        ok ? "PASS" : "FAIL",phase,target.m_julietChargeLevel,
        JulietChargeFX_Size(target.m_julietChargeLevel,false),(int)observer));
    if (!observer) print(sprintf("JC_SETTINGS scale=%g gun=%g,%g,%g fov=%g meshpitch=%g meshroll=%g\n",
        cvar("cg_viewmodelScale"),cvar("cg_gunX"),cvar("cg_gunY"),cvar("cg_gunZ"),
        cvar("fov"),cvar("r_meshpitch"),cvar("r_meshroll")));
    if (!observer) print(sprintf("JC_CAMERA angles=%v\n",g_view.GetCameraAngle()));
    localcmd(sprintf("screenshot jc_%s_%i.png\n",observer ? "observer" : "owner",phase));
    jcCaptured=true;
    if (phase==3) localcmd("in 0.5 quit\n");
}

