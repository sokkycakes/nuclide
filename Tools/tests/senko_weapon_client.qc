ncPlayer swFixture;
int swChecks,swLiveCollier,swLiveVagrant,swShots,swPolygons;
bool swRan,swInspect;
void SW_Check(bool okay,string label)
{
    if (!okay) error(strcat("SENKO_WEAPON_FAIL: ",label));
    swChecks++;
}
__wrap void R_BeginPolygon(string material, float flags, float draw2d)
{
    if (swInspect && material=="textures/vfx/senko_weapon/trail") swPolygons++;
    prior(material,flags,draw2d);
}
__wrap void DirgeAxeTrail_Update(ncPlayer pl,entity mdl,vector org,bool first,bool visible)
{
    prior(pl,mdl,org,first,visible);
    if (!swInspect && pl.entnum==1 && pl.senkoWeaponTrail) {
        if (pl.declclass=="hero_collier") swLiveCollier++;
        if (pl.declclass=="hero_vagrant") swLiveVagrant++;
    }
}
void SW_Pose(float elapsed)
{
    string attack=swFixture.GetDefString("hero_melee_weapon");
    swFixture.m_heroMeleeHolster=stof(EntityDef_GetKeyValue(attack,"fireRate"))-elapsed;
    DirgeAxeTrail_Update(swFixture,swFixture,swFixture.origin,false,true);
}
void SW_Test(void)
{
    float savedClock=cltime;
    swInspect=true;
    swFixture=spawn(ncPlayer);
    swFixture.drawmask=0;swFixture.health=100;swFixture.view_ofs='0 0 28';
    swFixture.scale=1;swFixture.alpha=1;
    SW_Check(vlen(SenkoWeaponTrail_Blade(1,0,false)-[1.733454246,0,-0.796396051])<0.0001,"recovered first arc point");
    SW_Check(vlen(SenkoWeaponTrail_Midpoint('0 0 0','1 2 0','0 0 0','4 3 0',true,false)-[0.375,1.0625,0])<0.0001,"independent Hermite midpoint");
    for (int hero=0;hero<2;hero++) {
        swFixture.declclass=hero ? "hero_vagrant" : "hero_collier";
        float start=hero ? 0 : 0.04;
        for (int fps=30;fps<=144;fps=fps==30?60:fps==60?144:145) {
            DirgeAxeTrail_Clear(swFixture);
            for (int frame=0;frame<=(int)ceil(0.18*fps);frame++) {
                float elapsed=start+0.001+min(0.18,(float)frame/fps);
                cltime=100+elapsed;SW_Pose(elapsed);
            }
            SenkoWeaponHistory fx=(SenkoWeaponHistory)swFixture.senkoWeaponTrail;
            SW_Check(fx && fx.count==7,"seven samples at 30/60/144 FPS");
            SW_Check(swPolygons>8,"original arc and afterimage submitted");
            int tick=fx.tick,count=fx.count;
            vector head=fx.points[0],tail=fx.points[54];
            SW_Pose(start+0.181);
            SW_Check(fx.tick==tick && fx.count==count && fx.points[0]==head && fx.points[54]==tail,"extra scene cannot advance history");
            int polygons=swPolygons;
            DirgeAxeTrail_Update(swFixture,swFixture,swFixture.origin,true,true);
            SW_Check(swPolygons==polygons,"viewmodel does not duplicate local trail");
            print(sprintf("SENKO_WEAPON_HISTORY: hero=%i fps=%i tick=%i count=%i head=%v tail=%v\n",hero,fps,fx.tick,fx.count,head,tail));
            SW_Check(vlen(head-tail)>1,"history captures changing blade arc");
            SW_Check(vlen(fx.points[8]-fx.points[62])>8,"stationary swing moves blade base, not only tip");
            SW_Check(vlen(fx.points[4]-fx.points[58])>8,"stationary swing moves blade middle");
            cltime+=0.3;SW_Pose(start+0.37);
            SW_Check(!swFixture.senkoWeaponTrail,"finite recovery cleanup");
        }
        cltime=200;SW_Pose(start+0.1);
        swFixture.m_heroGuardState=HERO_GUARD_HELD;SW_Pose(start+0.1);
        SW_Check(!swFixture.senkoWeaponTrail,"guard cancels trail");
        swFixture.m_heroGuardState=HERO_GUARD_OFF;
        cltime+=0.01;SW_Pose(start+0.1);swFixture.health=0;SW_Pose(start+0.1);
        SW_Check(!swFixture.senkoWeaponTrail,"death cancels trail");swFixture.health=100;
        cltime+=0.01;SW_Pose(start+0.1);swFixture.AddVFlags(VFL_INCAPACITATED);SW_Pose(start+0.1);
        SW_Check(!swFixture.senkoWeaponTrail,"freeze cancels trail");swFixture.RemoveVFlags(VFL_INCAPACITATED);
        cltime+=0.01;SW_Pose(start+0.1);swFixture.AddVFlags(VFL_FAKESPEC);SW_Pose(start+0.1);
        SW_Check(!swFixture.senkoWeaponTrail,"spectator cancels trail");swFixture.RemoveVFlags(VFL_FAKESPEC);
        cltime+=0.01;SW_Pose(start+0.1);autocvar_cg_axeTrail=0;SW_Pose(start+0.1);
        SW_Check(!swFixture.senkoWeaponTrail,"master switch cancels trail");autocvar_cg_axeTrail=1;
        cltime+=0.01;SW_Pose(start+0.1);autocvar_cg_senkoWeaponTrail_style=0;SW_Pose(start+0.1);
        SW_Check(!swFixture.senkoWeaponTrail && swFixture.dirgeAxeWorld,"legacy sweep retained");autocvar_cg_senkoWeaponTrail_style=1;
        cltime+=0.01;SW_Pose(start+0.1);
        SW_Check(swFixture.senkoWeaponTrail && !swFixture.dirgeAxeWorld,"style switch retires legacy history");
        cltime+=0.01;swFixture.origin='500 0 0';SW_Pose(start+0.12);
        SW_Check(((SenkoWeaponHistory)swFixture.senkoWeaponTrail).count<=1,"teleport resets distant history");
        swFixture.origin='0 0 0';DirgeAxeTrail_Clear(swFixture);
        cltime+=0.01;SW_Pose(start+0.3);
        SW_Check(!swFixture.senkoWeaponTrail,"late visibility cannot fabricate finished swing");
    }
    DirgeAxeTrail_Clear(swFixture);
    swFixture.declclass="hero_vagrant";
    ncWeapon knife=spawn(ncWeapon);knife._isWeapon=true;knife.declclass="weapon_vagrant_knife";
    swFixture.m_activeWeapon=knife;swFixture.m_heroMeleeHolster=0;
    precache_model("models/v_coldsteel.mdl");
    float knifeModel=getmodelindex("models/v_coldsteel.mdl");
    swFixture.m_weaponAnimSequence=frameforname(knifeModel,"midslash1");
    swFixture.m_weaponAnimTime=0.1;
    SW_Check(fabs(SenkoWeaponTrail_AttackElapsed(swFixture,"hero_vagrant_melee")-0.1)<0.001,"visible knife slash clock");
    swFixture.m_weaponAnimSequence=frameforname(knifeModel,"stab");
    SW_Check(fabs(SenkoWeaponTrail_AttackElapsed(swFixture,"hero_vagrant_melee")-0.1)<0.001,"visible knife backstab clock");
    swFixture.m_weaponAnimSequence=frameforname(knifeModel,"throw");
    SW_Check(SenkoWeaponTrail_AttackElapsed(swFixture,"hero_vagrant_melee")<0,"knife throw cannot emit melee trail");
    remove(knife);swFixture.m_activeWeapon=__NULL__;
    swFixture.declclass="hero_archstiletto";
    cltime+=0.01;SW_Pose(0.1);
    SW_Check(!swFixture.senkoWeaponTrail,"Arch does not select Senko trail");
    cltime=savedClock;swInspect=false;
    print(sprintf("SENKO_WEAPON_FIXTURE_PASS: %i checks\n",swChecks));
}
void SW_Preview(float w,float h,float phase)
{
    swInspect=true;
    float savedClock=cltime;
    drawfill('0 0 0',[w,h],'0.025 0.03 0.045',1,0);
    for (int hero=0;hero<2;hero++) for (int view=0;view<2;view++) {
        swFixture.declclass=hero ? "hero_vagrant" : "hero_collier";
        swFixture.origin='0 0 0';swFixture.v_angle='0 0 0';
        swFixture.effects=EF_FULLBRIGHT|EF_NOSHADOW;
        setmodel(swFixture,swFixture.GetDefString("model"));
        swFixture.frame=hero?1:0;swFixture.frame1time=0.1;
        clearscene();
        setproperty(VF_VIEWPORT,[hero*w/2,view*h/2+24],[w/2-2,h/2-26]);
        setproperty(VF_DRAWWORLD,false);setproperty(VF_VIEWENTITY,0.0);
        vector eye=swFixture.GetEyePos();
        vector camera=view ? eye : eye+'120 -100 55';
        setproperty(VF_ORIGIN,camera);
        setproperty(VF_ANGLES,view?'0 0 0':vectoangles(eye+'35 0 -6'-camera));
        setproperty(VF_AFOV,view?90:50);
        DirgeAxeTrail_Clear(swFixture);
        float start=hero?0:0.04;
        float finalTime=start+phase;
        for (int i=0;i<=7;i++) {
            // Prime historical rows without rendering them into this scene.
            cltime=300+finalTime-(7i-i)/60.0;
            swFixture.m_heroMeleeHolster=stof(EntityDef_GetKeyValue(swFixture.GetDefString("hero_melee_weapon"),"fireRate"))-(cltime-300);
            SenkoWeaponTrail_Update(swFixture,swFixture.origin,swFixture.GetDefString("hero_melee_weapon"));
            if(i<7) clearscene();
        }
        setproperty(VF_VIEWPORT,[hero*w/2,view*h/2+24],[w/2-2,h/2-26]);
        setproperty(VF_DRAWWORLD,false);setproperty(VF_VIEWENTITY,0.0);
        setproperty(VF_ORIGIN,camera);
        setproperty(VF_ANGLES,view?'0 0 0':vectoangles(eye+'35 0 -6'-camera));
        setproperty(VF_AFOV,view?90:50);
        if (!view) addentity(swFixture);
        renderscene();
        drawstring([hero*w/2+10,view*h/2+5],strcat(hero?"VAGRANT":"COLLIER",view?" / FIRST PERSON":" / WORLD"),'12 12','1 1 1',1,0);
    }
    DirgeAxeTrail_Clear(swFixture);cltime=savedClock;swInspect=false;
}
__wrap void CSQC_UpdateView(float w,float h,float focus)
{
    prior(w,h,focus);
    if (!swRan) { swRan=true;SW_Test(); }
    if (cltime>5 && cltime<6) {
        SW_Preview(w,h,0.18);
        swShots++;
        if (swShots==3) localcmd("screenshot senko_weapon_preview.png\n");
    }
    if (cltime>11.5) {
        SW_Check(swLiveCollier>2 && swLiveVagrant>2,"actual networked melee drives both heroes' trails");
        print(sprintf("SENKO_WEAPON_PASS: %i checks; live Collier=%i Vagrant=%i\n",swChecks,swLiveCollier,swLiveVagrant));
        localcmd("quit\n");
    }
}
