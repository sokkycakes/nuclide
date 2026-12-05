float laserNext;
int laserPhase;
bool laserPending;
bool laserAwaiting;
bool laserDamageLogged;
float laserReleaseTime;
__wrap void StartFrame(void) {
 prior();
 ncPlayer a=(ncPlayer)find(world,::netname,"exLiveA");
 ncPlayer b=(ncPlayer)find(world,::netname,"exLiveB");
 if(time<10 || !a || !b || !a._isPlayer || !b._isPlayer || a.health<=0 || b.health<=0) return;
 if(!laserNext){
  a.SetOrigin('0 0 64');b.SetOrigin('400 0 64');
  a.movetype=MOVETYPE_WALK;b.movetype=MOVETYPE_NONE;
  a.velocity=b.velocity='0 0 0';
  a.MakeInvulnerable();b.MakeVulnerable();b.health=b.max_health=100;
  a.v_angle='0 0 0';b.v_angle='0 180 0';a.fixangle=b.fixangle=true;
  laserNext=time+2;
 }
 if(laserAwaiting && a.m_exLaserCastEnd > 0) {
  laserAwaiting=false;laserPending=true;
  print(sprintf("LASER_WINDUP phase=%i frozen=%i ex=%g\n",laserPhase,a.movetype==MOVETYPE_NONE,a.m_ex));
 }
 if(laserPending && a.m_exLaserCastEnd <= 0) {
  laserPending=false;
  laserReleaseTime=time;
  int count=0;for(entity e=world;(e=find(e,::classname,"projectile_ex_double_laser"));)count++;
  print(sprintf("LASER_LIVE_SERVER phase=%i count=%i ex=%g victim=%g\n",laserPhase,count,a.m_ex,b.health));
  forceinfokey(world,"laser_phase",itos(laserPhase));
 }
 if(!laserPending && !laserAwaiting && !laserDamageLogged && b.health < 100) {
  laserDamageLogged=true;
  print(sprintf("LASER_DAMAGE victim=%g\n",b.health));
 }
 if(!laserPending) { a.SetOrigin('0 0 64');a.velocity='0 0 0'; }
 vector targetPosition='400 0 64';
 if(laserPhase > 1 && laserReleaseTime > 0)
  targetPosition[1]=min(180, max(0, time-laserReleaseTime)*120);
 b.SetOrigin(targetPosition);b.velocity='0 0 0';
 if(time<laserNext)return;
 laserNext=time+3;
 a.v_angle=vectoangles(b.WorldSpaceCenter()-a.GetEyePos());a.fixangle=true;
 print(sprintf("LASER_AIM eye=%v target=%v angle=%v\n",a.GetEyePos(),b.WorldSpaceCenter(),a.v_angle));
 a.m_ex=100;a.m_timeUntilNextAttack=0;a.m_heroActionNextTime=0;
 laserPhase++;
 laserAwaiting=true;
 laserReleaseTime=0;
 laserDamageLogged=false;
 forceinfokey(world,"laser_ready",itos(laserPhase));
}

__wrap void ncEXLaser::Activate(void) {
 prior();
 print(sprintf("LASER_LAUNCH phase=%i time=%g target=%s\n",laserPhase,time,m_homingTarget.netname));
}

__wrap void ncProjectile::Touch(entity target) {
 bool laser=classname=="projectile_ex_double_laser";
 float before=target.health;
 prior(target);
 if(laser && target.netname=="exLiveB" && target.health < before)
  print(sprintf("LASER_HIT phase=%i time=%g hp=%g pos=%v\n",laserPhase,time,target.health,target.origin));
}
