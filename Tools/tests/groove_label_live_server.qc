float grooveNext;
int groovePhase;
bool grooveAwaiting;
__wrap void StartFrame(void) {
 prior();
 ncPlayer a=(ncPlayer)find(world,::netname,"exLiveA");
 ncPlayer b=(ncPlayer)find(world,::netname,"exLiveB");
 if(time<10 || !a || !b || !a._isPlayer || !b._isPlayer || a.health<=0 || b.health<=0) return;
 if(!grooveNext){
  a.MakeInvulnerable();b.MakeInvulnerable();
  grooveNext=time+2;
 }
 /* Hold both heroes still; the observer keeps the caster in frame. */
 if(a.m_exLaserCastEnd<=0){a.SetOrigin('0 0 64');a.velocity='0 0 0';}
 b.SetOrigin('400 0 64');b.velocity='0 0 0';
 if(grooveAwaiting && a.m_exLaserCastEnd>0){
  grooveAwaiting=false;
  print(sprintf("GROOVE_LABEL_SERVER phase=%i sequence=%i kind=%i\n",groovePhase,
   a.m_heroGrooveActionSequence,a.m_heroGrooveActionKind));
 }
 if(time<grooveNext)return;
 grooveNext=time+3;
 /* Aim the lasers past the observer so nothing interrupts the callout. */
 a.v_angle='0 90 0';b.v_angle='0 180 0';a.fixangle=b.fixangle=true;
 a.m_ex=100;a.m_timeUntilNextAttack=0;a.m_heroActionNextTime=0;
 groovePhase++;
 grooveAwaiting=true;
 forceinfokey(world,"laser_ready",itos(groovePhase));
}
