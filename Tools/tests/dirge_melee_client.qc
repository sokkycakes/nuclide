int miReceived,miDraws,miDone,miShot;
bool miDiagnostic;
float miLast;
vector miContact;
int MI_Count(void) {
    entity e=world;int n=0;
    while ((e=find(e,::classname,"dirge_melee_impact"))) n++;
    return n;
}
__wrap float MeleeImpact_Draw(void) { if (!miDiagnostic) miDraws++;return prior(); }
__wrap void MeleeImpact_Spawn(vector p,vector d,float v) {
    miReceived++;miLast=cltime;miContact=p;
    if ((miReceived==1 && v!=0) || (miReceived==2 && v!=1))
        error("MELEE_IMPACT_CLIENT_FAIL: wrong replicated variant");
    prior(p,d,v);
}
__wrap void CSQC_UpdateView(float w,float h,float focus) {
    prior(w,h,focus);
    if (!miReceived) return;
    drawfill('0 0 0',[w,h],'0.09 0.11 0.14',1,DRAWFLAG_NORMAL);
    clearscene();setproperty(VF_MIN,'0 0 0');setproperty(VF_SIZE,[w,h]);
    setproperty(VF_DRAWWORLD,0.0);setproperty(VF_VIEWENTITY,0.0);
    setproperty(VF_ORIGIN,miContact+'130 0 0');setproperty(VF_ANGLES,'0 180 0');setproperty(VF_AFOV,55.0);
    entity fx=world,saved=self;
    miDiagnostic=true;
    while ((fx=find(fx,::classname,"dirge_melee_impact"))) { self=fx;MeleeImpact_Draw(); }
    miDiagnostic=false;
    self=saved;renderscene();
    float age=cltime-miLast;
    if (miReceived<=2 && miShot<(miReceived*4i) && age>=(float)(miShot%4i)*.15+.02) {
        localcmd(sprintf("screenshot dirge_melee_native_%i.png\n",miShot));miShot++;
    }
    if (miReceived==6 && age>3 && !miDone) {
        if (!miDraws || MI_Count()) error("MELEE_IMPACT_CLIENT_FAIL: predraw/lifetime");
        for (int i=0;i<40;i++) MeleeImpact_Spawn(miContact,'1 0 0',i%2i);
        if (MI_Count()!=32) error("MELEE_IMPACT_CLIENT_FAIL: cap");
        miDone=1;return;
    }
    if (miDone==1 && age>3) {
        if (MI_Count()) error("MELEE_IMPACT_CLIENT_FAIL: capped cleanup");
        print("MELEE_IMPACT_CLIENT_PASS: six network events, both variants rendered, 32-instance cap, finite cleanup\n");
        miDone=2;localcmd("quit\n");
    }
}
