int datChecks, datPreviewFrames, datLiveWorld, datLiveView;
bool datTestRan, datInFixture;
ncPlayer datPlayer;
entity datView;
void DAT_Expect(bool condition,string label) {
    if (!condition) error(strcat("AXE_TRAIL_FAIL: ",label));
    datChecks++;
}
__wrap void DirgeAxeTrail_Update(ncPlayer pl,entity mdl,vector org,bool first,bool visible) {
    prior(pl,mdl,org,first,visible);
    if (!datInFixture && pl.entnum==1 && (first?pl.dirgeAxeView:pl.dirgeAxeWorld)) {
        if (first) datLiveView++; else datLiveWorld++;
    }
}
void DAT_Pose(float at) {
    datPlayer.anim_top_time=at;
    datPlayer.frame=2;
    datPlayer.frame1time=at;
    skel_build(datPlayer.skeletonindex,datPlayer,datPlayer.modelindex,0,0,0,1);
    vector off,rot;
    datView.frame=2;
    datView.frame1time=View_MeleePose("weapon_archstiletto",at,off,rot);
    datView.origin=off;
    datView.angles=rot;
}
void DAT_Setup(void) {
    datPlayer=spawn(ncPlayer);
    ncWeapon weapon=spawn(ncWeapon);
    weapon.declclass="weapon_archstiletto";
    weapon._isWeapon=true;
    datPlayer.m_activeWeapon=weapon;
    datPlayer.declclass="hero_archstiletto";
    datPlayer.health=20;
    datPlayer.drawmask=0;
    datPlayer.anim_top=2;
    datPlayer.anim_top_delay=1.75;
    setmodel(datPlayer,"models/player/mhp3_hunter.iqm");
    datPlayer.skeletonindex=skel_create(datPlayer.modelindex);
    datPlayer.effects=EF_FULLBRIGHT|EF_NOSHADOW;
    datPlayer.scale=1;
    datView=spawn();
    setmodel(datView,"models/v_skullaxe.mdl");
    datView.effects=EF_FULLBRIGHT|EF_NOSHADOW;
    datView.renderflags=RF_DEPTHHACK|RF_FIRSTPERSON;
    datView.scale=1;
    datView.alpha=1;
}
void DAT_Run(void) {
    datInFixture=true;
    DAT_Setup();
    DAT_Expect(View_MeleeAttackDef(datPlayer)=="weapon_archstiletto","primary gesture selected");
    DAT_Expect(DirgeAxeTrail_Alpha(0)==128 && DirgeAxeTrail_Alpha(7)==128 && DirgeAxeTrail_Alpha(19)==0,"source finite envelope");
    DAT_Expect(fabs(DirgeAxeTrail_Alpha(13)-43.172863)<0.001,"source quadratic fade");
    // Nonlinear knots: expected values are independently solved with NumPy.
    for (int i=0; i<8; i++) datKnots[i]=[(float)i,(float)(i*i),sin((float)i)];
    DirgeAxeTrail_Spline();
    DAT_Expect(vlen(datSmooth[0]-datKnots[0])<0.001 && vlen(datSmooth[21]-datKnots[7])<0.001,"spline endpoints");
    for (int i=0; i<8; i++) DAT_Expect(vlen(datSmooth[i*3]-datKnots[i])<0.001,"spline passes through every knot");
    DAT_Expect(vlen(datDerivative[0])+vlen(datDerivative[7])<0.001,"source zero endpoint derivatives");
    DAT_Expect(vlen(datSmooth[1]-[0.16536255,0.11146736,0.15868221])<0.0001,"independent spline solve near head");
    DAT_Expect(vlen(datSmooth[10]-[3.33437663,11.08047381,-0.18773574])<0.0001,"independent spline solve interior");
    DAT_Expect(vlen(datSmooth[20]-[6.83463745,46.79639172,0.49973917])<0.0001,"independent spline solve near tail");
    float savedClock=cltime;
    cltime=100;
    DAT_Pose(0.3);
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld,"no windup ribbon");
    for (int i=0; i<=27; i++) {
        float at=26.0/60+(float)i/120;
        cltime=100+at;
        DAT_Pose(at);
        DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
        DirgeAxeTrail_Update(datPlayer,datView,datView.origin,true,false);
    }
    DirgeAxeHistory fx=(DirgeAxeHistory)datPlayer.dirgeAxeWorld;
    DirgeAxeHistory vm=(DirgeAxeHistory)datPlayer.dirgeAxeView;
    DAT_Expect(fx && vm,"both blade attachments produce histories");
    DAT_Expect(fx.tick==6 && vm.tick==6,"fixed 30Hz history at 120Hz rendering");
    vector saveForward=v_forward,saveRight=v_right,saveUp=v_up;
    vector socket=gettaginfo(datPlayer,gettagindex(datPlayer,"axe_head_a"));
    DAT_Expect(vlen(socket-fx.previousA)<0.001,"world edge follows real animated socket");
    v_forward=saveForward;v_right=saveRight;v_up=saveUp;
    float tick=fx.tick;
    vector tail=fx.a[7];
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(fx.tick==tick && vlen(fx.a[7]-tail)==0,"second view cannot advance history");
    DAT_Expect(vlen(v_forward-saveForward)+vlen(v_right-saveRight)+vlen(v_up-saveUp)==0,"attachment preserves camera basis");
    DAT_Expect(vlen(fx.a[0]-fx.a[7])>10,"ribbon follows swing arc rather than a stationary quad");
    DAT_Expect(vlen(vm.a[0]-vm.a[7])>1,"first-person blade moves independently");
    DAT_Pose(1.1);cltime+=0.4;
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld,"source lifetime expires during recovery");
    DAT_Pose(0.5);cltime+=0.1;
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(datPlayer.dirgeAxeWorld!=world,"new swing can start");
    datPlayer.m_heroGuardState=HERO_GUARD_HELD;
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld,"guard cancels immediately");
    datPlayer.m_heroGuardState=HERO_GUARD_OFF;
    cltime+=0.1;DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    datPlayer.health=0;
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld,"death cancels immediately");
    datPlayer.health=20;
    datPlayer.AddVFlags(VFL_INCAPACITATED);
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld && !datPlayer.dirgeAxeView,"frozen state clears both histories");
    datPlayer.RemoveVFlags(VFL_INCAPACITATED);
    cltime+=0.1;DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DirgeAxeTrail_Update(datPlayer,datPlayer,[500,0,0],false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld,"teleport cannot bridge a ribbon");
    cltime+=0.1;DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    datPlayer.anim_top=3;
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld,"pommel ALT does not emit blade ribbon");
    datPlayer.anim_top=2;
    cltime+=0.1;DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    datPlayer.m_activeWeapon.declclass="weapon_axe";
    DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
    DAT_Expect(!datPlayer.dirgeAxeWorld,"holster/switch cancels");
    datPlayer.m_activeWeapon.declclass="weapon_archstiletto";
    DirgeAxeTrail_Clear(datPlayer);
    cltime=savedClock;
    print(sprintf("AXE_TRAIL_FIXTURE_PASS: %i native checks\n",datChecks));
    datInFixture=false;
}
void DAT_Preview(float w,float h) {
    datInFixture=true;
    float savedClock=cltime;
    drawfill([0,0],[w,h],[0.035,0.045,0.065],1,0);
    for (int col=0; col<3; col++) {
        DirgeAxeTrail_Clear(datPlayer);
        float finalTime=26.0/60+0.1+(float)col*0.1;
        for (int j=0; j<=ceil((finalTime-26.0/60)*120); j++) {
            float at=min(finalTime,26.0/60+(float)j/120);
            cltime=200+at;
            DAT_Pose(at);
            DirgeAxeTrail_Update(datPlayer,datPlayer,datPlayer.origin,false,false);
            DirgeAxeTrail_Update(datPlayer,datView,datView.origin,true,false);
        }
        for (int row=0; row<2; row++) {
            vector pos=[col*w/3,row*h/2];
            clearscene();
            setproperty(VF_VIEWPORT,pos+[0,24],[w/3-2,h/2-26]);
            setproperty(VF_DRAWWORLD,false);
            setproperty(VF_VIEWENTITY,0.0);
            setproperty(VF_FOV,[75,75]);
            setproperty(VF_ORIGIN,row?[0,0,0]:[160,-150,80]);
            setproperty(VF_ANGLES,row?[0,0,0]:[15,137,0]);
            addentity(row?datView:datPlayer);
            DirgeAxeTrail_Update(datPlayer,row?datView:datPlayer,row?datView.origin:datPlayer.origin,row!=0,true);
            renderscene();
            drawstring(pos+[5,4],sprintf("%s %.3fs",row?"Axe view":"World",finalTime),[12,12],[1,1,1],1,0);
        }
    }
    DirgeAxeTrail_Clear(datPlayer);
    cltime=savedClock;
    datInFixture=false;
    datPreviewFrames++;
    if (datPreviewFrames==3) localcmd("screenshot dirge_axe_preview.png\n");
}
__wrap void CSQC_UpdateView(float w,float h,float focus) {
    prior(w,h,focus);
    if (!datTestRan) { datTestRan=true;DAT_Run(); }
    if (cltime>5 && cltime<6) DAT_Preview(w,h);
    if (cltime>12) {
        DAT_Expect(datLiveWorld>2 && datLiveView>2,"real networked primary drives both render hooks");
        print(sprintf("AXE_TRAIL_PASS: %i checks; live world=%i view=%i\n",datChecks,datLiveWorld,datLiveView));
        localcmd("quit\n");
    }
}
