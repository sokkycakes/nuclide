int laserChecks;
void LaserExpect(bool ok, string label) {
 if (!ok) error(strcat("EX_DOUBLE_LASER_FAIL: ",label));
 laserChecks++;
}
void LaserRun(void) {
 ncPlayer pl = spawn(ncPlayer);
 /* Collier has his own EX move now (Piercing Magnum); Beaumont keeps the shared one. */
 pl.classname = "hero_beaumont"; pl.declclass = "hero_beaumont"; pl._isPlayer = true;
 pl.health = pl.max_health = 100; pl.v_angle = '0 0 0'; pl.origin = '0 0 128';
 pl.SetMovetype(MOVETYPE_WALK);
 HeroActions_InitResources(pl);
 LaserExpect(pl.GetDefString("groove_action_z") == "double_laser", "hero inherits shared EX move");
 pl.m_ex = 99.9;
 LaserExpect(!HeroDoubleLaser_Fire(pl) && pl.m_ex == 99.9, "partial meter rejected without spending");
 HeroActions_RequestGrooveRelease(pl);
 LaserExpect(pl.m_exLaserCastEnd == 0 && pl.m_ex == 99.9,
  "Shift release does nothing below full charge");
 LaserExpect(pl.m_heroGrooveActionSequence == 0, "rejected casts do not announce a Groove Action");
 pl.m_ex = 100; pl.m_heroGuardHP = 2;
 HeroActions_SetGuardHeld(pl,true);
 LaserExpect(!HeroDoubleLaser_Fire(pl) && pl.m_ex == 100, "guard blocks cast");
 HeroActions_RequestGrooveRelease(pl);
 LaserExpect(pl.m_exLaserCastEnd == 0, "guard blocks Shift release");
 HeroActions_ClearGuard(pl);
 pl.m_timeUntilNextAttack = 0;
 HeroActions_RequestGrooveRelease(pl);
 LaserExpect(pl.m_ex == 100 && pl.GetMovetype() == MOVETYPE_NONE,
  "full Shift release starts the hovering windup");
 LaserExpect(pl.m_heroGrooveActionSequence == 1
  && pl.m_heroGrooveActionKind == HERO_GROOVE_ACTION_DOUBLE_LASER,
  "cast start announces the Groove Action once");
 float firstCastEnd = pl.m_exLaserCastEnd;
 HeroActions_RequestGrooveRelease(pl);
 LaserExpect(pl.m_exLaserCastEnd == firstCastEnd,
  "repeated Shift release cannot start a second cast");
 LaserExpect(pl.m_heroGrooveActionSequence == 1, "rejected repeat does not re-announce");
 LaserExpect(fabs(pl.m_exLaserCastEnd - time - 30.0/60.0) < 0.0001,
  "source 30-frame casting period");
 LaserExpect(pl.velocity == '0 0 0', "windup removes momentum");
 float castStart = time;
 time = castStart + 29.0/60.0;
 HeroDoubleLaser_UpdateCast(pl);
 LaserExpect(pl.m_ex == 100, "lasers do not release before frame 30");
 time = castStart + 30.0/60.0;
 HeroDoubleLaser_UpdateCast(pl);
 LaserExpect(pl.m_ex == 0 && pl.GetMovetype() == MOVETYPE_WALK,
  "release spends meter and restores movement");
 LaserExpect(fabs(pl.m_timeUntilNextAttack - 25.0/60.0) < 0.0001, "source recovery timing");
 int count = 0;
 ncEXLaser shots[2];
 for(entity e=world;(e=nextent(e));){
  if (e.owner != pl) continue;
  LaserExpect(count<2,"exactly two projectiles"); shots[count++]=(ncEXLaser)e;
 }
 LaserExpect(count==2,"two allocated projectiles for one EX charge");
 LaserExpect(shots[0].velocity != '0 0 0' && shots[1].velocity == '0 0 0',
  "only the first laser moves on release");
 LaserExpect(fabs(shots[1].nextthink - time - 0.25) < 0.0001,
  "second launch scheduled a quarter second later");
 float releaseTime = time;
 time = shots[1].nextthink;
 shots[1].Activate();
 LaserExpect(fabs(shots[1].m_arcStart - shots[0].m_arcStart - 0.25) < 0.0001,
  "stagger preserves separate flight clocks");
 time = releaseTime;
 LaserExpect(shots[0].owner==pl && shots[1].owner==pl,"damage ownership");
 LaserExpect(fabs(vlen(shots[0].velocity)-355.55556)<0.01,"source speed with world-unit conversion");
 LaserExpect(shots[0].velocity[1]*shots[1].velocity[1]<0,"opposing arcs");
 float savedTime = time;
 time = shots[0].m_arcStart + shots[0].m_arcDuration*0.5;
 shots[0].ArcThink();
 LaserExpect(normalize(shots[0].velocity)*shots[0].m_arcForward>0.999,"arc rotates continuously toward aim axis");
 time = savedTime;
 pl.m_ex=100;
 LaserExpect(!HeroDoubleLaser_Fire(pl) && pl.m_ex==100,"recovery rejects repeated cast");
 ncPlayer victim=spawn(ncPlayer);victim.health=victim.max_health=10;victim.MakeVulnerable();
 victim.SetOrigin(shots[0].origin + '0 300 0');
 shots[0].m_homingTarget = victim;
 shots[0].SetVelocity('355.55556 0 0');
 time = shots[0].m_arcStart + 0.2;
 shots[0].ArcThink();
 vector homingDirection = normalize(shots[0].velocity);
 LaserExpect(homingDirection[1] > 0.5,
  "strong homing turns sharply toward a displaced target");
 LaserExpect(fabs(vlen(shots[0].velocity)-355.55556)<0.01,
  "homing retains projectile speed");
 time = savedTime;
 for(int i=0;i<2;i++){
  shots[i].m_eMultiTarget=victim;shots[i].m_iMultiValue=1;shots[i]._ApplyDamage();
 }
 LaserExpect(victim.health==8,"both lasers deal damage despite same-frame hit invulnerability");
 shots[0].Destroy();shots[1].Destroy();victim.Destroy();pl.Destroy();
 print(sprintf("EX_DOUBLE_LASER_PASS: %i assertions\n",laserChecks));localcmd("quit\n");
}
bool laserRan;
__wrap void StartFrame(void){prior();if(!laserRan&&time>2){laserRan=true;LaserRun();}}
