/* Disposable native integration/visual regression. */
float sgStart;
int sgShots;
int sgChecks;
vector sgRenderOrigin;
bool sgInspect;
void SG_Expect(bool result, string label) {
    if (!result) error(strcat("SENKO_GUARD_FAIL: ",label));
    sgChecks++;
}
int SG_Phase(void) {
    float age=cltime-sgStart;
    if (age<2) return 0;
    if (age<3) return 1;
    if (age<5) return 2;
    if (age<6) return 3;
    if (age<7) return 4;
    if (age<9) return 5;
    if (age<10) return 6;
    if (age<11) return 7;
    return 8;
}
// Keep fixture state consistent in every normal model/scene pass, too.
__wrap bool HeroActions_IsGuardActive(entity pl) {
    if (pl.entnum==1 && cltime>=4) {
        if (!sgStart) sgStart=cltime;
        return SG_Phase()!=1 && SG_Phase()!=7;
    }
    return prior(pl);
}
__wrap void HeroGuardFX_Draw(ncPlayer pl, vector drawOrigin) {
    if (pl.entnum!=1 || cltime<4) { prior(pl,drawOrigin); return; }
    if (!sgStart) sgStart=cltime;
    sgRenderOrigin=drawOrigin;
    int phase=SG_Phase();
    int savedState=pl.m_heroGuardState;
    int savedHP=pl.m_heroGuardHP;
    int savedMaxHP=pl.m_heroGuardHPMax;
    float savedHealth=pl.health;
    vector savedAngle=pl.v_angle;
    pl.m_heroGuardState=phase==1 ? HERO_GUARD_OFF : HERO_GUARD_HELD;
    pl.m_heroGuardHP=phase==3 ? 0 : 2;
    pl.m_heroGuardHPMax=2;
    pl.v_angle=phase==2 ? '0 90 0' : '0 0 0';
    pl.health=phase==7 ? 0 : 100;
    if (phase==6) pl.AddVFlags(VFL_INCAPACITATED);
    autocvar_cg_guardFX=phase==4 ? 0 : 1;
    autocvar_cg_guardFX_style=phase==5 ? 0 : 1;
    prior(pl,drawOrigin);
    if (sgInspect && (phase==5 || phase==6)) HeroGuardFX_DrawModel(pl,pl);
    if (phase==6) pl.RemoveVFlags(VFL_INCAPACITATED);
    pl.health=savedHealth; pl.m_heroGuardState=savedState;
    pl.m_heroGuardHP=savedHP; pl.v_angle=savedAngle;
    pl.m_heroGuardHPMax=savedMaxHP;
}
__wrap void CSQC_UpdateView(float w,float h,float focus) {
    prior(w,h,focus);
    if (!sgStart) return;
    ncPlayer pl=(ncPlayer)findfloat(world,::entnum,1);
    if (!pl || !pl.modelindex) return;
    int phase=SG_Phase();
    drawfill('0 0 0',[w,h],'0.025 0.03 0.045',1,DRAWFLAG_NORMAL);
    clearscene();
    setproperty(VF_MIN,'0 0 0');setproperty(VF_SIZE,[w,h]);
    setproperty(VF_DRAWWORLD,0.0);setproperty(VF_VIEWENTITY,0.0);
    vector center=sgRenderOrigin+[0,0,pl.view_ofs[2]-14];
    setproperty(VF_ORIGIN,center+'140 -140 25');
    setproperty(VF_ANGLES,'7 135 0');setproperty(VF_AFOV,48.0);
    vector savedOrigin=pl.origin;
    float savedFlags=pl.renderflags,savedEffects=pl.effects;
    pl.origin=sgRenderOrigin;pl.renderflags &= ~RF_EXTERNALMODEL;
    pl.effects |= EF_FULLBRIGHT;addentity(pl);
    entity state=pl;
    float beforeAlpha=state.senkoGuardAlpha;
    float beforeScale=state.senkoGuardScale;
    sgInspect=true;HeroGuardFX_Draw(pl,sgRenderOrigin);sgInspect=false;
    SG_Expect(beforeAlpha==state.senkoGuardAlpha && beforeScale==state.senkoGuardScale,"extra view advanced animation");
    pl.origin=savedOrigin;pl.renderflags=savedFlags;pl.effects=savedEffects;
    renderscene();
    float age=cltime-sgStart;
    float threshold=phase==0 ? 1 : (phase==1 ? 2.8 : (phase==2 ? 4 : (phase==3 ? 5.5 : (phase==4 ? 6.5 : (phase==5 ? 8 : (phase==6 ? 9.5 : 10.5))))));
    if (phase==sgShots && age>threshold && phase<8) {
        if (phase==0 || phase==2 || phase==3) SG_Expect(state.senkoGuardAlpha==255 && state.senkoGuardScale==1,"held barrier did not reach full size");
        if (phase==1 || phase==4 || phase==6 || phase==7) SG_Expect(state.senkoGuardAlpha==0 && state.senkoGuardScale==0,"hidden barrier retained state");
        if (phase==5) SG_Expect(pl.m_guardFXModel!=world,"legacy guard did not restore orbiting model");
        localcmd(sprintf("screenshot senko_guard_native_%i.png\n",phase));
        print(sprintf("SENKO_GUARD_STAGE: %i alpha=%g scale=%g\n",phase,state.senkoGuardAlpha,state.senkoGuardScale));
        sgShots++;
    }
    if (phase==8) {
        SG_Expect(sgShots==8,"missing native visual stages");
        print(sprintf("SENKO_GUARD_PASS: %i checks; held, release, facing, empty, disabled, legacy, frozen, dead\n",sgChecks));
        localcmd("quit\n");
    }
}
