int grooveReadySeen;
bool grooveActive;
float grooveShownAt;
float grooveCaptureAt;
float grooveDrawnAt;
__wrap bool HeroGrooveLabel_Draw(ncPlayer pl){
 bool drawn=prior(pl);
 if(drawn) grooveDrawnAt=cltime;
 if(drawn && grooveCaptureAt && cltime+0.1>=grooveCaptureAt)
  print(sprintf("GROOVE_LABEL_PASS viewer=%s cltime=%g cam=%v camang=%v screen=%v\n",cvar_string("name"),cltime,
   g_view.GetCameraOrigin(),g_view.GetCameraAngle(),project(pl.m_grooveLabelOrigin+[0,0,26])));
 if(!drawn && grooveCaptureAt && cltime>=grooveCaptureAt && cltime<pl.m_grooveLabelUntil)
  print(sprintf("GROOVE_LABEL_SKIP viewer=%s ent=%g local=%g queued=%g visible=%g health=%g fakespec=%g render=%g third=%i\n",
   cvar_string("name"),pl.entnum,player_localnum+1,(float)(pl.m_grooveLabelDrawTime==cltime),
   (float)pl.m_grooveLabelVisible,pl.health,(float)pl.HasVFlags(VFL_FAKESPEC),(float)pl.GetRenderMode(),
   autocvar_pm_thirdPerson));
 return drawn;
}
__wrap void CSQC_Update2D(float w,float h,bool focus){
 prior(w,h,focus);

 int ready=serverkeyfloat("laser_ready");
 if(ready!=grooveReadySeen){
  grooveReadySeen=ready;
  if(ready>0 && cvar_string("name")=="exLiveA") {
   localcmd("+groove_cast\n");
   localcmd("-groove_cast\n");
  }
 }

 /* Saved configs and spawn timing must not decide what the cameras see. */
 if(cvar("pm_thirdPerson")!=1) cvar_set("pm_thirdPerson","1");
 for(int slot=0;slot<32;slot++){
  if(getplayerkeyvalue(slot,"name")!="exLiveA") continue;
  ncPlayer caster=(ncPlayer)findfloat(world,::entnum,slot+1);
  if(!caster) continue;
  if(cvar_string("name")=="exLiveB" && pSeat->m_ePlayer){
   vector facing=vectoangles(caster.origin-pSeat->m_ePlayer.origin);
   setproperty(VF_CL_VIEWANGLES,[0,facing[1],0]);
  }
  bool active=caster.m_grooveLabelUntil>cltime;
  bool drawn=grooveDrawnAt==cltime;
  if(active && !grooveActive){
   grooveShownAt=cltime;grooveCaptureAt=cltime+0.3;
   print(sprintf("GROOVE_LABEL_SHOW viewer=%s phase=%i text=%s\n",cvar_string("name"),ready,
    HeroGrooveLabel_Text(caster.m_grooveLabelKind)));
  }
  if(!active && grooveActive)
   print(sprintf("GROOVE_LABEL_HIDE viewer=%s phase=%i duration=%g\n",cvar_string("name"),ready,
    cltime-grooveShownAt));
  grooveActive=active;
  if(grooveCaptureAt && cltime>=grooveCaptureAt){
   grooveCaptureAt=0;
   print(sprintf("GROOVE_LABEL_DRAWN viewer=%s phase=%i drawn=%g\n",cvar_string("name"),ready,(float)drawn));
   print(sprintf("GROOVE_LABEL_GEOM viewer=%s origin=%v mins=%v maxs=%v scale=%g cam=%v camang=%v\n",cvar_string("name"),
    caster.origin,caster.mins,caster.maxs,caster.scale,g_view.GetCameraOrigin(),g_view.GetCameraAngle()));
   localcmd(sprintf("screenshot groove_label_%s_%i.png\n",cvar_string("name"),ready));
  }
 }
}

__wrap void VGUI_ShowClassSelectionMenu(int wishTeam) { if(wishTeam < -9999) prior(wishTeam); }
