int laserSeen;
int laserReadySeen;
float laserCaptureAt;
__wrap void CSQC_Update2D(float w,float h,bool focus){
 prior(w,h,focus);

 int ready=serverkeyfloat("laser_ready");
 if(ready!=laserReadySeen){
  laserReadySeen=ready;
  if(ready>0 && cvar_string("name")=="exLiveA") {
   localcmd("+groove_cast\n");
   localcmd("-groove_cast\n");
  }
 }

 int phase=serverkeyfloat("laser_phase");
 if(phase!=laserSeen){laserSeen=phase;laserCaptureAt=cltime+0.45;}
 if(laserCaptureAt && cltime>=laserCaptureAt){
  laserCaptureAt=0;
  int shots=0;
  int defID=EntityDef_NetIDFromName("projectile_ex_double_laser");
  for(entity e=world;(e=nextent(e));) {
   ncProjectile shot=(ncProjectile)e;
   if(shot.entityDefID==defID) shots++;
  }
  print(sprintf("LASER_LIVE_CLIENT phase=%i ex=%g shots=%i\n",phase,cvar("webcore_hud_ex"),shots));
  localcmd(sprintf("screenshot laser_%s_%i.png\n",cvar_string("name"),phase));
 }
}

__wrap void VGUI_ShowClassSelectionMenu(int wishTeam) { if(wishTeam < -9999) prior(wishTeam); }

