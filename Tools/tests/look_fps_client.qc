/* Diagnostic-only client: no edits to the playable client or saved settings. */
float lfStart,lfPrevious,lfEvents,lfInputMs;
int lfCount;
var int lfPhase=-1;
vector lfRows[16000],lfExtra[16000];
float lfYaw[16000];
float lfHealth[16000];
bool lfDone;
bool lfSetup;
__wrap void CSQC_RenderScene(void){
    if((cvar("look_fps_isolate")==1 && (lfPhase==3 || lfPhase==4)) ||
       (cvar("look_fps_isolate")==2 && lfPhase==5))setproperty(VF_DRAWWORLD,0);
    prior();
}
__wrap float CSQC_InputEvent(float kind,float x,float y,float device){
    float begin=gettime(1);
    float result=prior(kind,x,y,device);
    if(kind==IE_MOUSEDELTA){lfEvents++;lfInputMs+=(gettime(1)-begin)*1000;}
    return result;
}
__wrap void CSQC_UpdateView(float w,float h,float focus){
    float begin=gettime(1);
    bool isolate=cvar("look_fps_isolate")!=0;
    if(!cvar("look_fps_physical") && lfStart && (isolate || lfPhase==2 || lfPhase==3))
        setproperty(VF_CL_VIEWANGLES,[0,(begin-lfStart)*120,0]);
    prior(w,h,focus);
    float drawMs=(gettime(1)-begin)*1000;
    if(lfDone)return;
    if(cvar("look_fps_bot") && !lfSetup && cltime>3){
        lfSetup=true;
        localcmd("cmd play\nin 1 cmd selecthero hero_juliet\nin 2 hideArenaSelectionMenu\nin 2 webcore_closemenu\nin 11 hideArenaSelectionMenu\nin 11 webcore_closemenu\n");
        if(cvar_string("g_gametype")!="look_fps_arch")localcmd("in 3 cmd ready\n");
    }
    ncPlayer p=(ncPlayer)findfloat(world,::entnum,player_localnum+1);
    if(!p || !p._isPlayer || cltime<(cvar("look_fps_bot")?20:8))return;
    if(!lfStart && p.health<=0)return;
    bool physical=cvar("look_fps_physical")!=0;
    float phaseLength=isolate?6:(physical?8:4);
    if(!lfStart){lfStart=begin;lfPrevious=begin;if(cvar("look_fps_engine"))localcmd("profile_csqc\nhost_speeds 2\n");}
    int phase=(int)((begin-lfStart)/phaseLength);
    if(phase>=(isolate?7:(physical?3:5)) || lfCount>=16000){
        float f=fopen("look-fps.csv",FILE_WRITE);
        fputs(f,"phase,frame_ms,draw_ms,input_ms,mouse_events,focus,yaw,health\n");
        for(int i=0;i<lfCount;i++)fputs(f,strcat(sprintf("%g,%g,%g,%g,%g,%g,%g,",lfRows[i][0],lfRows[i][1],lfRows[i][2],lfExtra[i][0],lfExtra[i][1],lfExtra[i][2],lfYaw[i]),ftos(lfHealth[i]),"\n"));
        fclose(f);print("LOOK_FPS_CAPTURE_DONE\n");localcmd("host_speeds 0\n-left\n");
        if(cvar("look_fps_engine"))localcmd("in 0.2 profile_csqc\n");
        localcmd("in 2 quit\n");lfDone=true;return;
    }
    if(phase!=lfPhase){
        lfPhase=phase;
        if(cvar("look_fps_isolate")==2){
            localcmd(sprintf("bot_pause 0\ncg_onionFX %i\nr_drawentities %i\n",phase!=1,phase!=3));
        }else if(isolate){
            localcmd(sprintf("bot_pause %i\nr_drawentities %i\n",phase>0 && phase<6,phase!=2 && phase!=4));
        }else if(!physical)localcmd(phase==2||phase==3?"+left\n":"-left\n");
        print(sprintf("LOOK_FPS_PHASE %i widgets=%g hero=%s health=%g\n",phase,g_vguiWidgetCount,p.classname,p.health));
    }
    if(!physical && !isolate && (phase==1 || phase==3))CSQC_InputEvent(IE_MOUSEDELTA,1,0,0);
    if(physical){
        string prompt=phase==1?"MOVE THE MOUSE: look left/right continuously":"HOLD THE MOUSE STILL";
        drawfill([12,12],[w-24,72],[0,0,0],.85,0);
        drawstring([24,22],prompt,[16,16],[1,1,1],1,0);
        drawstring([24,48],sprintf("%i seconds remaining | Keep this game window focused",(int)ceil(phaseLength-((begin-lfStart)-phase*phaseLength))),[12,12],[1,1,0],1,0);
    }
    lfRows[lfCount]=[phase,(begin-lfPrevious)*1000,drawMs];
    lfExtra[lfCount]=[lfInputMs,lfEvents,focus];lfYaw[lfCount]=view_angles[1];
    lfHealth[lfCount]=p.health;
    lfInputMs=lfEvents=0;lfCount++;lfPrevious=begin;
}
