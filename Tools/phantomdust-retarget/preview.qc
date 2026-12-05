entity pdActor;
float pdStart;
int pdStage;
__wrap void CSQC_UpdateView(float w,float h,float focus) {
    prior(w,h,focus);
    if(!pdActor) {
        pdStart=cltime;pdActor=spawn();
        precache_model("models/player/damus.iqm");
        setmodel(pdActor,"models/player/damus.iqm");
        pdActor.alpha=1;pdActor.colormap=player_localnum+1;
        setsize(pdActor,'-16 -16 -36','16 16 36');
        localcmd("togglemenu 0\ntopcolor 0x38557f\nbottomcolor 0x77bcda\n");
        if(frameforname(pdActor.modelindex,"pd_psycho_knife")!=36 || frameforname(pdActor.modelindex,"pd_psycho_blade")!=37)
            error("PD clip lookup failed");
    }
    drawfill('0 0 0',[w,h],'0.12 0.15 0.19',1,DRAWFLAG_NORMAL);
    int columns=cvar("pd_preview_animate")?1:5;
    for(int row=0;row<2;row++) for(int col=0;col<columns;col++) {
        clearscene();setproperty(VF_MIN,[col*w/columns,row*h/2]);setproperty(VF_SIZE,[w/columns,h/2]);
        setproperty(VF_DRAWWORLD,0.0);setproperty(VF_VIEWENTITY,0.0);
        vector cam='170 -140 65';
        if(!cvar("pd_preview_animate") && pdStage==1)cam='220 0 40';
        if(!cvar("pd_preview_animate") && pdStage>=2)cam='0 -220 40';
        setproperty(VF_ORIGIN,cam);
        setproperty(VF_ANGLES,vectoangles('0 0 12'-cam));setproperty(VF_AFOV,35.0);
        pdActor.frame=row?37:36;pdActor.frame1time=(row?53:39)*col/4/60;
        if(cvar("pd_preview_animate"))pdActor.frame1time=(((cltime-pdStart)*cvar("pd_preview_speed")) % (row?1.4:1.1));
        addentity(pdActor);renderscene();
        drawstring([col*w/columns+8,(row+1)*h/2-26],sprintf("%s / %.0f",row?"BLADE":"KNIFE",pdActor.frame1time*60),'9 9','1 1 1',1,DRAWFLAG_NORMAL);
    }
    if(cltime-pdStart>3 && !pdStage) {localcmd("screenshot juliet_phantomdust_preview.png\n");pdStage=1;}
    if(!cvar("pd_preview_animate")) {
        if(cltime-pdStart>4 && pdStage==1) {localcmd("screenshot juliet_phantomdust_front.png\n");pdStage=2;}
        if(cltime-pdStart>5 && pdStage==2) {localcmd("screenshot juliet_phantomdust_side.png\n");pdStage=3;}
        if(cltime-pdStart>6 && pdStage==3) {print("PD_PREVIEW_PASS\n");localcmd("quit\n");pdStage=4;}
    }
}

