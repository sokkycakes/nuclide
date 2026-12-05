/* Native client test paired with the existing real melee-damage server fixture. */
int smReceived,smDraws,smPhase,smShot,smChecks;
float smLast,smPhaseStart;
vector smContact;
bool smDiagnostic;
void SM_Check(bool okay,string label) {
    if (!okay) error(strcat("SENKO_MELEE_FAIL: ",label));
    smChecks++;
}
int SM_Count(string name) {
    entity e=world;int n=0;
    while ((e=find(e,::classname,name))) n++;
    return n;
}
__wrap float SenkoMelee_Draw(void) { if (!smDiagnostic) smDraws++;return prior(); }
__wrap void MeleeImpact_Spawn(vector p,vector d,float v) {
    if (!smPhase) {
        smReceived++;smLast=cltime;smContact=p;
        SM_Check((smReceived!=1 || v==0) && (smReceived!=2 || v==1),"network variants");
    }
    prior(p,d,v);
}
__wrap void CSQC_UpdateView(float w,float h,float focus) {
    prior(w,h,focus);
    if (!smReceived) return;
    drawfill('0 0 0',[w,h],'0.09 0.11 0.14',1,DRAWFLAG_NORMAL);
    clearscene();setproperty(VF_MIN,'0 0 0');setproperty(VF_SIZE,[w,h]);
    setproperty(VF_DRAWWORLD,0.0);setproperty(VF_VIEWENTITY,0.0);
    setproperty(VF_ORIGIN,smContact+'130 0 0');setproperty(VF_ANGLES,'0 180 0');setproperty(VF_AFOV,55.0);
    entity e=world,saved=self;
    smDiagnostic=true;
    while ((e=find(e,::classname,"senko_melee_impact"))) {
        self=e;
        SenkoMeleeEffect fx=(SenkoMeleeEffect)e;
        int seedBefore=fx.seed;vector vertexBefore=fx.cornerA[0];
        SenkoMelee_Draw();
        SM_Check(fx.seed==seedBefore && fx.cornerA[0]==vertexBefore,"repeated views do not advance animation/RNG");
    }
    e=world;
    while ((e=find(e,::classname,"dirge_melee_impact"))) { self=e;MeleeImpact_Draw(); }
    smDiagnostic=false;self=saved;renderscene();
    float age=cltime-smLast;
    if (!smPhase && smReceived<=2 && smShot<smReceived*3i && age>=(float)(smShot%3i)*0.1+0.065) {
        localcmd(sprintf("screenshot senko_melee_native_%i.png\n",smShot));smShot++;
    }
    if (!smPhase && smReceived==6 && age>1) {
        SM_Check(smDraws>0 && SM_Count("senko_melee_impact")==0,"replicated effects draw and expire");
        smPhase=1;smPhaseStart=cltime;
        autocvar_cg_meleeImpact=0;
        MeleeImpact_Spawn(smContact,'1 0 0',0);
        SM_Check(SM_Count("senko_melee_impact")==0,"master switch disables spawning");
        autocvar_cg_meleeImpact=1;
        for (int i=0;i<40;i++) MeleeImpact_Spawn(smContact,i%2i?'0 0 1':'0 0 0',i%2i);
        SM_Check(SM_Count("senko_melee_impact")==32,"32-instance limit");
        return;
    }
    if (smPhase==1 && cltime-smPhaseStart>1) {
        SM_Check(SM_Count("senko_melee_impact")==0,"capped effects clean up");
        autocvar_cg_meleeImpact_style=0;
        MeleeImpact_Spawn(smContact,'1 0 0',0);
        SM_Check(SM_Count("dirge_melee_impact")==1 && SM_Count("senko_melee_impact")==0,"old visual remains selectable");
        smPhase=2;smPhaseStart=cltime;return;
    }
    if (smPhase==2 && cltime-smPhaseStart>0.2) {
        localcmd("screenshot senko_melee_legacy.png\n");smPhase=3;
    }
    if (smPhase==3 && cltime-smPhaseStart>2.5) {
        SM_Check(SM_Count("dirge_melee_impact")==0,"legacy lifetime retained");
        print(sprintf("SENKO_MELEE_PASS: %i checks; six network events, both variants, repeated views, disable, cap, cleanup, legacy\n",smChecks));
        smPhase=4;localcmd("quit\n");
    }
}
