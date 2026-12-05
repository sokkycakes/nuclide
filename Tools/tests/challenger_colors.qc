float ccStart;
int ccStage;
entity ccActors[4];
float ccReferenceSkins[4];
float ccNormalSkins[4];
bool ccLiveChecked;
bool ccRemoteChecked;
bool ccTeamReference;
__wrap void VGUI_ShowClassSelectionMenu(int teamNum) {
    if (cvar("hero_test_show_ui")) prior(teamNum);
}
__wrap void HeroCel_AddEntity(entity actor) {
    if (!ccRemoteChecked && actor.entnum>0 && actor.entnum!=player_localnum+1
        && getplayerkeyfloat(actor.entnum-1,"*team")==2) {
        if (!HeroCel_IsChallenger(actor,modelnameforindex(actor.modelindex))) error("CHALLENGER_REMOTE_ROLE_MISSING");
        print("CHALLENGER_REMOTE_PASS\n");
        ccRemoteChecked=true;
    }
    if (!ccLiveChecked && cltime-ccStart>2 && actor.entnum==player_localnum+1
        && modelnameforindex(actor.modelindex)=="models/player/damus.iqm") {
        if (!HeroCel_IsChallenger(actor,"models/player/damus.iqm")) error("CHALLENGER_LIVE_ROLE_MISSING");
        if (HeroCel_IsChallenger(actor,"models/player/archstiletto_boss.iqm")) error("CHALLENGER_BOSS_TINTED");
        if (vlen(serverinfo.GetVector("teamcolor_2") - [47,63,183] / 255) > 0.0001) error("CHALLENGER_TEAM_COLOR_WRONG");
        print("CHALLENGER_TEAM_COLOR_PASS\n");
        print(sprintf("CHALLENGER_LIVE_PASS team=%s mode=%s top=%s bottom=%s\n",
            getplayerkeyvalue(player_localnum,"*team"),serverinfo.GetString("mode"),
            getplayerkeyvalue(player_localnum,"topcolor"),getplayerkeyvalue(player_localnum,"bottomcolor")));
        ccLiveChecked=true;
    }
    prior(actor);
}
__wrap void CSQC_UpdateView(float w,float h,float focus) {
    prior(w,h,focus);
    if (!ccStage) {
        ccStart=cltime;ccStage=1;
        localcmd("togglemenu 0\ncmd play\ncmd selecthero hero_juliet\npm_thirdPerson 1\ntopcolor 0xff2b00\nbottomcolor 0x00a7ff\n");
        string paths[4]={"models/player/jennifer2/jennifer2.mdl","models/player/joker.iqm","models/player/mhp3_hunter.iqm","models/player/damus.iqm"};
        for(int i=0;i<4;i++) {
            ccActors[i]=spawn();precache_model(paths[i]);ccActors[i].modelindex=getmodelindex(paths[i]);
            ccActors[i].alpha=1;
            setsize(ccActors[i],'-16 -16 -36','16 16 36');
            ccActors[i].colormap=player_localnum+1;
            ccActors[i].angles=[0,-15,0];ccActors[i].frame=i==2?0:i==3?2:1;
            ccActors[i].frame1time=0.5;
            string skinData=HeroPlayerSkinData(ccActors[i].modelindex,0i);
            ccNormalSkins[i]=loadcustomskin("",skinData);
            ccReferenceSkins[i]=loadcustomskin("",strcat(skinData,"q1lower 0x2f3fb7\n"));
        }
        setcustomskin(ccActors[0],"","replace common/hlmodel_masked models/player/hero_colors/collier\n");
    }
    float elapsed=cltime-ccStart;
    if (elapsed>3 && ccStage==1 && ccLiveChecked) {localcmd("screenshot challenger_gameplay.png\n");ccStage=2;}
    if(elapsed>4 && (ccStage<9 || ccStage==30)) {
        drawfill('0 0 0',[w,h],'0.18 0.20 0.24',1,DRAWFLAG_NORMAL);
        for(int row=0;row<2;row++) for(int i=0;i<4;i++) {
            entity actor=ccActors[i];
            // Independent ordinary-render reference with only Secondary forced.
            applycustomskin(actor,row==0?ccReferenceSkins[i]:ccNormalSkins[i]);
            clearscene();setproperty(VF_MIN,[i*w/4,row*h/2]);setproperty(VF_SIZE,[w/4,h/2]);
            setproperty(VF_DRAWWORLD,0.0);setproperty(VF_VIEWENTITY,0.0);
            vector camera=[i==2?290:215,0,28];setproperty(VF_ORIGIN,camera);
            setproperty(VF_ANGLES,vectoangles('0 0 4'-camera));setproperty(VF_AFOV,30.0);
            actor.forceshader=0;
            if(row==0) {
                if(i==1 && autocvar_cg_jokerGradient) actor.forceshader=shaderforname("models/player/joker_gradient");
                else if(autocvar_cg_killer7Cel) actor.forceshader=shaderforname("models/player/killer7_cel");
                // Stock baseline must bypass the role selector too.
                if(actor.forceshader) HeroCel_AddEntity(actor); else addentity(actor);
            } else {
                // Do not leave a duplicate network entnum on a preview entity:
                // packet reception uses that field to find the actual player.
                actor.entnum=player_localnum+1;
                HeroCel_AddEntity(actor);
                actor.entnum=0;
            }
            if(row==1 && actor.forceshader) error("CHALLENGER_SHADER_LEAK");
            renderscene();actor.forceshader=0;
            string names[4]={"COLLIER","VAGRANT","ARCHSTILETTO","JULIET"};
            drawstring([i*w/4+12,(row+1)*h/2-24],strcat(names[i],row?" / CHALLENGER":" / TEAM REF"),'7 7','1 1 1',1,DRAWFLAG_NORMAL);
        }
    }
    if(elapsed>5 && ccStage==2) {localcmd("screenshot challenger_colors.png\n");ccStage=3;}
    if(elapsed>5.3 && ccStage==3 && !ccTeamReference) {localcmd("bottomcolor 0x2f3fb7\n");ccTeamReference=true;}
    if(elapsed>6 && ccStage==3) {localcmd("screenshot challenger_actual_team.png\n");ccStage=30;}
    if(elapsed>6.5 && ccStage==30) {localcmd("topcolor 0x00a7ff\nbottomcolor 0xff2b00\n");ccStage=4;}
    if(elapsed>8 && ccStage==4) {localcmd("screenshot challenger_swapped.png\n");ccStage=5;}
    if(elapsed>9 && ccStage==5) {localcmd("cg_killer7Cel 0\n");ccStage=6;}
    if(elapsed>10 && ccStage==6) {localcmd("screenshot challenger_stock.png\ncg_killer7Cel 1\ncg_jokerGradient 1\n");ccStage=7;}
    if(elapsed>12 && ccStage==7) {localcmd("screenshot challenger_gradient.png\ncmd spectate\n");ccStage=8;}
    if(elapsed>14 && ccStage==8) {
        ccActors[3].entnum=player_localnum+1;
        if(HeroCel_IsChallenger(ccActors[3],"models/player/damus.iqm")) error("CHALLENGER_ROLE_STUCK");
        ccActors[3].entnum=0;
        print(sprintf("CHALLENGER_EXIT_PASS team=%s top=%s bottom=%s\n",getplayerkeyvalue(player_localnum,"*team"),
            getplayerkeyvalue(player_localnum,"topcolor"),getplayerkeyvalue(player_localnum,"bottomcolor")));
        print("CHALLENGER_PREVIEW_PASS\n");localcmd("quit\n");ccStage=9;
    }
    if(elapsed>22) {print("CHALLENGER_TEST_TIMEOUT\n");localcmd("quit\n");}
}
