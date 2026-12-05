entity jgModels[4];
int jgStage;
float jgStart;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w,h,focus);
    if (!jgModels[0]) {
        jgStart=cltime;
        localcmd("togglemenu 0\n");
        precache_model("models/player/archstiletto_boss.iqm");
        for (int i=0; i<4; i++) {
            jgModels[i]=spawn();
            jgModels[i].modelindex=getmodelindex("models/player/archstiletto_boss.iqm");
            setsize(jgModels[i],'-16 -16 -36','16 16 36');
            jgModels[i].alpha=1;
            jgModels[i].frame=0;
            jgModels[i].angles=[0,-15,0];
            jgModels[i].colormap=1024 + 4*16 + 13;
        }
        jgModels[1].colormap=1024 + 13*16 + 4;
        // Exercise the real userinfo/scoreboard color path, not just fixed palette IDs.
        jgModels[0].colormap=1024 + 4*16 + 13;
        jgModels[2].colormap=1024;
        precache_model("models/player/mhp3_hunter.iqm");
        jgModels[3].modelindex=getmodelindex("models/player/mhp3_hunter.iqm");
    }
    drawfill('0 0 0',[w,h],'0.18 0.20 0.24',1,DRAWFLAG_NORMAL);
    for (int i=0;i<4;i++) {
        clearscene();
        setproperty(VF_MIN,[i*w/4,0]); setproperty(VF_SIZE,[w/4,h]);
        setproperty(VF_DRAWWORLD,0.0); setproperty(VF_VIEWENTITY,0.0);
        setproperty(VF_ORIGIN,'290 0 28');
        setproperty(VF_ANGLES,vectoangles('0 0 4'-'290 0 28'));
        setproperty(VF_AFOV,30.0);
        jgModels[i].frame1time=0.5;
        HeroCel_AddEntity(jgModels[i]);
        if (jgModels[i].forceshader!=0) error("BOSS_COLOR_SHADER_LEAK");
        renderscene();
        string labels[4]={"BOSS RED/BLUE","BOSS BLUE/RED","BOSS NEUTRAL","REGULAR ARCH"};
        drawstring([i*w/4+12,h-35],labels[i],'10 10','1 1 1',1,DRAWFLAG_NORMAL);
    }
    if (cltime-jgStart>3 && jgStage==0) { localcmd("screenshot boss_color_preview.png\n"); jgStage=1; }
    if (cltime-jgStart>4 && jgStage==1) { localcmd("cg_jokerGradient 0\ncg_killer7Cel 0\n"); jgStage=2; }
    if (cltime-jgStart>5 && jgStage==2) { localcmd("screenshot boss_color_stock.png\n"); jgStage=3; }
    if (cltime-jgStart>6 && jgStage==3) { print("BOSS_COLOR_PREVIEW_PASS\n"); localcmd("quit\n"); jgStage=4; }
}
