/* Disposable native camera-placement regression and screenshots. */
float sgStart;
int sgShots;
int sgChecks;
bool sgForce, sgCapture;
bool sgDebug;
vector sgMin, sgMax;
int sgVertices;

void SG_Expect(bool result, string label) {
    if (!result) error(strcat("SENKO_GUARD_FAIL: ",label));
    sgChecks++;
}
__wrap bool HeroActions_IsGuardActive(entity pl) {
    if (sgForce && pl.entnum==1) return true;
    return prior(pl);
}
__wrap void R_PolygonVertex(vector org, vector texcoords, vector rgb, float alpha) {
    if (sgCapture) {
        vector pos=project(org);
        sgMin[0]=min(sgMin[0],pos[0]);sgMin[1]=min(sgMin[1],pos[1]);
        sgMax[0]=max(sgMax[0],pos[0]);sgMax[1]=max(sgMax[1],pos[1]);
        sgVertices++;
    }
    prior(org,texcoords,rgb,alpha);
}
__wrap void SenkoGuardFX_DrawPlayer(ncPlayer pl,vector origin) {
    sgCapture=sgForce && pl.entnum==1;
    if (sgCapture && !sgDebug) {
        print(sprintf("SENKO_GUARD_DEBUG: viewer=%g pl=%g drawLocal=%g eye=%v origin=%v viewofs=%v\n",pSeat->m_ePlayer.entnum,pl.entnum,(float)g_view.m_bDrawLocalPlayer,getproperty(VF_ORIGIN),origin,pl.view_ofs));
        makevectors(getproperty(VF_ANGLES));
        vector vm=getproperty(VF_MIN),vs=getproperty(VF_SIZE);
        print(sprintf("SENKO_GUARD_DEBUG: min=%v size=%v corner=%v forward=%v right=%v up=%v\n",vm,vs,unproject([vm[0]+vs[0],vm[1]+vs[1],0.5]),v_forward,v_right,v_up));
    }
    prior(pl,origin);
    if (sgCapture && !sgDebug) {print(sprintf("SENKO_GUARD_DEBUG: bounds=%v,%v\n",sgMin,sgMax));sgDebug=true;}
    sgCapture=false;
}
__wrap void CSQC_UpdateView(float w,float h,float focus) {
    prior(w,h,focus);
    if (cltime<4) return;
    ncPlayer pl=(ncPlayer)findfloat(world,::entnum,1);
    if (!pl || !pl.modelindex) return;
    pSeat=&g_seats[0];pSeatLocal=&g_seatslocal[0];g_view=g_viewSeats[0];
    if (!sgStart) sgStart=cltime;
    float age=cltime-sgStart;
    int phase=(int)floor(age);
    if (phase>=6) {
        SG_Expect(sgShots==6,"missing camera screenshots");
        print(sprintf("SENKO_GUARD_PASS: %i checks; level, up, down, zoom, inset, third-person\n",sgChecks));
        localcmd("quit\n");return;
    }
    drawfill('0 0 0',[w,h],'0.025 0.03 0.045',1,DRAWFLAG_NORMAL);
    clearscene();
    SG_Expect(senkoGuardCount==0,"clearscene left a stale guard");
    float savedHP=pl.m_heroGuardHP,savedHealth=pl.health;
    pl.health=100;pl.m_heroGuardHP=2;
    pl.senkoGuardSeen=1;pl.senkoGuardTick=floor(cltime*60);
    pl.senkoGuardScale=1;pl.senkoGuardAlpha=255;
    autocvar_cg_guardFX=1;autocvar_cg_guardFX_style=1;
    sgForce=true;
    bool savedDrawLocal=g_view.m_bDrawLocalPlayer;
    g_view.SetDrawLocalPlayer(phase==5);
    // Exercise the real ordering: player submission precedes final camera setup.
    HeroGuardFX_Draw(pl,pl.origin);
    HeroGuardFX_Draw(pl,pl.origin);
    SG_Expect(senkoGuardCount==1,"guard queue failed to deduplicate");
    vector viewMin=phase==4 ? [w*0.1,h*0.1] : '0 0 0';
    vector viewSize=phase==4 ? [w*0.8,h*0.55] : [w,h];
    setproperty(VF_MIN,viewMin);setproperty(VF_SIZE,viewSize);
    setproperty(VF_DRAWWORLD,phase==5 ? 0.0 : 1.0);
    setproperty(VF_VIEWENTITY,phase==5 ? 0.0 : pl.entnum);
    vector eye=pl.origin+pl.view_ofs;
    vector angles=phase==1 ? '-40 90 0' : (phase==2 ? '40 180 15' : '0 0 0');
    if (phase==5) {
        vector center=pl.origin+[0,0,pl.view_ofs[2]-14];
        eye=center+'140 -140 25';angles='7 135 0';
        float savedFlags=pl.renderflags,savedEffects=pl.effects;
        pl.renderflags &= ~RF_EXTERNALMODEL;pl.effects |= EF_FULLBRIGHT;
        addentity(pl);pl.renderflags=savedFlags;pl.effects=savedEffects;
    }
    setproperty(VF_ORIGIN,eye);setproperty(VF_ANGLES,angles);
    setproperty(VF_AFOV,phase==3 ? 40.0 : (phase==5 ? 48.0 : 90.0));
    sgMin=[99999,99999,0];sgMax='-99999 -99999 0';sgVertices=0;
    renderscene();
    SG_Expect(senkoGuardCount==0,"renderscene left a stale guard");
    SG_Expect(sgVertices==384,"guard mesh was not submitted exactly once");
    if (phase<5) {
        SG_Expect(sgMax[0]<viewMin[0]+viewSize[0]*0.5,"shield crosses aim horizontally");
        SG_Expect(sgMin[1]>viewMin[1]+viewSize[1]*0.5,"shield crosses aim vertically");
        SG_Expect(sgMax[0]>viewMin[0]+viewSize[0]*0.2,"shield too small/offscreen");
        SG_Expect(sgMin[1]<viewMin[1]+viewSize[1]*0.85,"shield too low/offscreen");
        vector mid=viewMin+viewSize*0.5;
        drawfill(mid-'6 1 0','12 2 0','1 1 1',1,DRAWFLAG_NORMAL);
        drawfill(mid-'1 6 0','2 12 0','1 1 1',1,DRAWFLAG_NORMAL);
    }
    sgForce=false;pl.health=savedHealth;pl.m_heroGuardHP=savedHP;
    g_view.SetDrawLocalPlayer(savedDrawLocal);
    pSeat=__NULL__;pSeatLocal=__NULL__;
    if (phase==sgShots && age-phase>0.5) {
        localcmd(sprintf("screenshot senko_guard_first_person_%i.png\n",phase));
        print(sprintf("SENKO_GUARD_STAGE: %i screen bounds %v to %v\n",phase,sgMin,sgMax));
        sgShots++;
    }
}
