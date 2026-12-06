float jlStart;
int jlStep;
entity jlActor;
// The test chooses a hero by the normal server command; suppress its selection UI.
__wrap void VGUI_ShowClassSelectionMenu(int wishTeam) {
    if (cvar("hero_test_show_ui")) prior(wishTeam);
}
__wrap void HeroCel_AddEntity(entity actor)
{
    if (actor.entnum == player_localnum+1 && modelnameforindex(actor.modelindex)==cvar_string("hero_color_test_model"))
        jlActor=actor;
    if (actor==jlActor && cltime-jlStart>2 && jlStep==1) {
        print(sprintf("HERO_LIVE_COLOR ent=%g colormap=%g model=%s top=%s bottom=%s\n",
            actor.entnum,actor.colormap,modelnameforindex(actor.modelindex),
            getplayerkeyvalue(player_localnum,"topcolor"),getplayerkeyvalue(player_localnum,"bottomcolor")));
        jlStep=2;
    }
    prior(actor);
}
__wrap void CSQC_UpdateView(float w,float h,float focus)
{
    prior(w,h,focus);
    if (!jlStep) {
        print(sprintf("HERO_LIVE_STARTUP top=%s bottom=%s\n",cvar_string("topcolor"),cvar_string("bottomcolor")));
        jlStart=cltime; jlStep=1;
        localcmd(strcat("togglemenu 0\ncmd selecthero ",cvar_string("hero_color_test_hero"),"\npm_thirdPerson 1\ntopcolor 0xff2b00\nbottomcolor 0x00a7ff\n"));
    }
    if (cltime-jlStart>3 && jlStep==2) { localcmd("screenshot hero_live_gameplay.png\n"); jlStep=3; }
    if (cltime-jlStart>4 && jlActor) {
        drawfill('0 0 0',[w,h],'0.18 0.20 0.24',1,DRAWFLAG_NORMAL);
        vector savedOrigin=jlActor.origin, savedAngles=jlActor.angles;
        float savedFrame=jlActor.frame, savedTime=jlActor.frame1time, savedColormap=jlActor.colormap;
        float savedLerp=jlActor.lerpfrac, savedRender=jlActor.renderflags;
        float savedSkeleton=jlActor.skeletonindex;
        // Freeze only this inspection draw; leave the live gameplay skeleton intact.
        jlActor.skeletonindex=0;
        jlActor.origin='0 0 0'; jlActor.frame=cvar("hero_color_test_frame"); jlActor.frame1time=0.5; jlActor.lerpfrac=0;
        jlActor.renderflags=0;
        for (int i=0;i<3;i++) {
            clearscene();
            setproperty(VF_MIN,[i*w/3,0]); setproperty(VF_SIZE,[w/3,h]);
            setproperty(VF_DRAWWORLD,0.0); setproperty(VF_VIEWENTITY,0.0);
            vector camera=[cvar("hero_color_test_distance"),0,28];
            setproperty(VF_ORIGIN,camera);
            setproperty(VF_ANGLES,vectoangles('0 0 4'-camera));
            setproperty(VF_AFOV,30.0);
            jlActor.angles=[0,i==2?165:-15,0];
            jlActor.colormap=i==1?1024:savedColormap;
            HeroCel_AddEntity(jlActor);
            renderscene();
            string labels[3]={"LIVE PLAYER COLORS","NEUTRAL GRADIENT + CEL","OUTER CLOTHING / ARMOR"};
            drawstring([i*w/3+16,h-35],labels[i],'10 10','1 1 1',1,DRAWFLAG_NORMAL);
        }
        jlActor.origin=savedOrigin; jlActor.angles=savedAngles; jlActor.frame=savedFrame;
        jlActor.frame1time=savedTime; jlActor.colormap=savedColormap;
        jlActor.lerpfrac=savedLerp; jlActor.renderflags=savedRender;
        jlActor.skeletonindex=savedSkeleton;
    }
    if(cltime-jlStart>5 && jlStep==3) { localcmd("screenshot hero_live_colors.png\n"); jlStep=4; }
    if(cltime-jlStart>6 && jlStep==4) { localcmd("topcolor 0x00a7ff\nbottomcolor 0xff2b00\n"); jlStep=5; }
    if(cltime-jlStart>8 && jlStep==5) {
        print(sprintf("HERO_LIVE_SWAPPED colormap=%g top=%s bottom=%s\n",jlActor.colormap,
            getplayerkeyvalue(player_localnum,"topcolor"),getplayerkeyvalue(player_localnum,"bottomcolor")));
        localcmd("screenshot hero_live_swapped.png\n"); jlStep=6;
    }
    if(cltime-jlStart>9 && jlStep==6) { localcmd("cg_killer7Cel 0\n"); jlStep=7; }
    if(cltime-jlStart>10 && jlStep==7) { localcmd("screenshot hero_live_uncel.png\n"); jlStep=8; }
    if(cltime-jlStart>11 && jlStep==8) { print("HERO_LIVE_DONE\n"); localcmd("quit\n"); jlStep=9; }
    if(cltime-jlStart>20) { print("HERO_LIVE_FAILED: hero did not spawn\n"); localcmd("quit\n"); }
}
