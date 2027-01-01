/* Phantom Dust Double Lasers: subtype 6, record 45.
 * Arc equations transcribed from 0012d860 / 0012dd70. See workflow provenance.
 * PD Y-up -> FTE Z-up, 0.4 Hammer units per original world unit. */
#define EX_LASER_SPEED (160.0f * 0.09259259f * 60.0f * 0.4f)
#define EX_LASER_RECOVERY (25.0f / 60.0f)
#define EX_LASER_CAST (30.0f / 60.0f)
#define EX_LASER_BEND (-25.0f * M_PI / 180.0f)
#define EX_LASER_STAGGER (15.0f / 60.0f)
#define EX_LASER_HOMING_WEIGHT 0.97f
#define EX_LASER_TURN_RATE 24.0f
#define EX_LASER_LOCK_DOT 0.9063f /* 25 degrees around the crosshair. */
#ifdef SERVER
class ncEXLaser:ncProjectile
{
 vector m_lastSweep;
 vector m_arcForward;
 vector m_arcSide;
 float m_arcStart;
 float m_arcRate;
 float m_arcDuration;
 float m_arcExpire;
 ncPlayer m_homingTarget;
 vector m_launchOrigin;
 vector m_launchDirection;
 nonvirtual void ArcThink(void);
 nonvirtual void Activate(void);
 virtual void Touch(entity target);
};
void ncEXLaser::Touch(entity target)
{
 if (target.classname == "projectile_ex_double_laser" && target.owner == owner) return;
 super::Touch(target);
}

void ncEXLaser::ArcThink(void)
{
 if (time >= m_arcExpire) { Destroy(); return; }
 /* Trigger movement does not sweep actors. Trace the travelled segment so
  * stationary targets and low server tick rates cannot be skipped. Other
  * lasers are triggers too, so they cannot obstruct this sweep. */
 tracebox(m_lastSweep, mins, maxs, origin, MOVE_NORMAL, owner);
 if (trace_fraction < 1 || trace_startsolid) {
  entity hit = trace_ent;
  SetOrigin(trace_endpos);
  Touch(hit);
  return;
 }
 m_lastSweep = origin;
 float age = bound(0, time - m_arcStart, m_arcDuration);
 float angle = EX_LASER_BEND + m_arcRate * age;
 vector arcDirection = m_arcForward * cos(angle) + m_arcSide * sin(angle);
 vector direction = arcDirection;
 if (m_homingTarget && !wasfreed(m_homingTarget) && m_homingTarget.health > 0
     && m_homingTarget.classname != "spectator" && PP_Compatible(this, m_homingTarget)) {
  vector toward = m_homingTarget.WorldSpaceCenter() - origin;
  if (vlen(toward) > 1) {
   float homing = EX_LASER_HOMING_WEIGHT * bound(0, age / 0.12f, 1);
   vector desired = normalize(arcDirection * (1 - homing) + normalize(toward) * homing);
   float steer = bound(0, EX_LASER_TURN_RATE / 60.0f, 1);
   direction = normalize(normalize(velocity) * (1 - steer) + desired * steer);
  }
 }
 SetVelocity(direction * EX_LASER_SPEED);
 SetAngles(vectoangles(direction));
 ScheduleThink(ArcThink, 1.0f / 60.0f);
}

void ncEXLaser::Activate(void)
{
 EntityDef_SwitchClass(this, "projectile_ex_double_laser");
 Launch(m_launchOrigin, vectoangles(m_launchDirection), 0, 1, 1);
 /* Fly/trigger sweeps brushes and actors without either laser blocking its pair. */
 SetMovetype(MOVETYPE_FLY);
 SetSolid(SOLID_TRIGGER);
 m_lastSweep = origin;
 m_arcStart = time;
 m_arcExpire = time + m_arcDuration + 0.5f;
 ScheduleThink(ArcThink, 1.0f / 60.0f);
}

static ncPlayer HeroDoubleLaser_FindTarget(ncPlayer pl, vector eye, vector forward)
{
 ncPlayer pick = __NULL__;
 float best = EX_LASER_LOCK_DOT;
 ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
 bool teamplay = rules && rules.IsTeamplay();
 for (entity candidate = world; (candidate = next.Player(candidate));) {
  if (candidate == pl || candidate.classname == "spectator" || candidate.health <= 0) continue;
  ncPlayer opponent = (ncPlayer)candidate;
  if (opponent.IsFakeSpectator() || opponent.IsRealSpectator()
      || (teamplay && opponent.team == pl.team) || !PP_Compatible(pl, opponent)) continue;
  vector toTarget = opponent.WorldSpaceCenter() - eye;
  float distance = vlen(toTarget);
  if (distance < 24 || distance > 1024) continue;
  float dot = normalize(toTarget) * forward;
  if (dot <= best) continue;
  traceline(eye, opponent.WorldSpaceCenter(), MOVE_NORMAL, pl);
  if (trace_fraction < 1 && trace_ent != opponent) continue;
  best = dot;
  pick = opponent;
 }
 return pick;
}

/* Release after the original 30-frame cast trigger. Crosshair aim replaces
 * PD's controller lock-on selection. */
static bool HeroDoubleLaser_Launch(entity player)
{
 ncPlayer pl = (ncPlayer)player;
 if (!pl || !pl._isPlayer || pl.classname == "spectator" || pl.health <= 0
     || pl.IsFakeSpectator()) return false;
 if (pl.m_heroGrooveType != HERO_GROOVE_EX || pl.m_exMax <= 0 || pl.m_ex < pl.m_exMax) return false;
 if (EntityDef_IDFromName("projectile_ex_double_laser") < 0) return false;
 vector eye = pl.GetEyePos();
 vector aim = pl.m_exLaserAim;
 makevectors(aim);
 vector forward = v_forward;
 vector right = v_right;
 vector up = v_up;
 traceline(eye, eye + forward * 1024, MOVE_NORMAL, pl);
 vector target = trace_endpos;
 ncPlayer homingTarget = HeroDoubleLaser_FindTarget(pl, eye, forward);
 if (homingTarget) target = homingTarget.WorldSpaceCenter();
 if (vlen(target - eye) < 24) target = eye + forward * 24;
 if (autocvar_hero_actions_debug) print(sprintf("[double_laser] eye=%v target=%v aim=%v\n",eye,target,aim));
 /* Allocate both before committing the charge. */
 ncEXLaser first = spawn(ncEXLaser);
 ncEXLaser second = spawn(ncEXLaser);
 if (!first || !second) {
  if (first) first.Destroy();
  if (second) second.Destroy();
  return false;
 }
 if (!HeroActions_SpendEX(pl, pl.m_exMax)) { first.Destroy(); second.Destroy(); return false; }
 for (int index = 0; index < 2; index++) {
  ncEXLaser laser = index == 0 ? first : second;
  laser.owner = pl;
  PP_Inherit(laser, pl);
  laser.SetWeaponOwner(pl.m_activeWeapon);
  laser.m_homingTarget = homingTarget;
  float roll = (-15.0f - 150.0f * index) * M_PI / 180.0f;
  vector side = right * cos(roll) + up * sin(roll);
  vector muzzle = eye + forward * 12 - side * 6;
  tracebox(eye, '-2 -2 -2', '2 2 2', muzzle, MOVE_NORMAL, pl);
  muzzle = trace_startsolid ? eye : trace_endpos;
  vector axis = normalize(target - muzzle);
  /* Orthogonalize the bend plane after eye-to-muzzle convergence. */
  side = normalize(side - axis * (side * axis));
  float distance = max(24, vlen(target - muzzle));
  float radius = distance / (2 * sin(EX_LASER_BEND));
  float rate = -EX_LASER_SPEED / radius;
  vector direction = axis * cos(EX_LASER_BEND) + side * sin(EX_LASER_BEND);
  laser.m_launchOrigin = muzzle;
  laser.m_launchDirection = direction;
  laser.m_arcForward = axis;
  laser.m_arcSide = side;
  laser.m_arcRate = rate;
  laser.m_arcDuration = 2 * fabs(EX_LASER_BEND / rate);
  if (index == 0) laser.Activate();
  else laser.ScheduleThink(ncEXLaser::Activate, EX_LASER_STAGGER);
 }
 pl.m_timeUntilNextAttack = EX_LASER_RECOVERY;
 pl.m_heroActionNextTime = time + EX_LASER_RECOVERY;
 pl.SendFlags |= PLAYER_HERO_ACTIONS;
 return true;
}

void HeroDoubleLaser_Reset(entity player)
{
 if (!player) return;
 ncPlayer pl = (ncPlayer)player;
 if (pl.m_exLaserCastEnd <= 0) return;
 pl.m_exLaserCastEnd = 0;
 /* the Magnum zoom never roots him: only put the view back */
 if (pl.m_exCastKind == EX_CAST_MAGNUM) {
  pl.m_exCastKind = EX_CAST_DOUBLE_LASER;
  pl.viewzoom = 1.0f;
  pl.StopSound(CHAN_WEAPON, true);
  return;
 }
 pl.m_exCastKind = EX_CAST_DOUBLE_LASER;
 if (pl.health > 0 && pl.classname != "spectator" && pl.GetMovetype() == MOVETYPE_NONE)
  pl.SetMovetype(pl.m_exLaserSavedMovetype);
 pl.m_exLaserSavedMovetype = 0;
 pl.StopSound(CHAN_WEAPON, true);
}

void HeroDoubleLaser_UpdateCast(entity player)
{
 if (!player) return;
 ncPlayer pl = (ncPlayer)player;
 if (pl.m_exLaserCastEnd <= 0) return;
 if (pl.health <= 0 || pl.classname == "spectator" || pl.IsFakeSpectator()) {
  HeroDoubleLaser_Reset(pl);
  return;
 }
 /* Magnum: a zoom window he moves in; it fires on primary (PreMove) */
 if (pl.m_exCastKind == EX_CAST_MAGNUM) {
  HeroEXMagnum_CastFrame(pl);
  return;
 }
 pl.SetVelocity([0, 0, 0]);
 if (time < pl.m_exLaserCastEnd) return;
 HeroDoubleLaser_Reset(pl);
 HeroDoubleLaser_Launch(pl);
}

bool HeroDoubleLaser_Fire(entity player)
{
 ncPlayer pl = (ncPlayer)player;
 if (!pl || !pl._isPlayer || pl.classname == "spectator" || pl.health <= 0
     || pl.IsFakeSpectator() || !HeroActions_CanAttack(pl)
     || pl.m_timeUntilNextAttack > 0 || pl.m_julietCharging
     || pl.m_heroMeleeCooldown > 0 || pl.GetMovetype() != MOVETYPE_WALK) return false;
 if (pl.m_heroGrooveType != HERO_GROOVE_EX || pl.m_exMax <= 0 || pl.m_ex < pl.m_exMax) return false;
 if (EntityDef_IDFromName("projectile_ex_double_laser") < 0) return false;
 pl.m_exLaserSavedMovetype = pl.GetMovetype();
 pl.m_exLaserAim = pl.GetViewAngle();
 pl.m_exLaserCastEnd = time + EX_LASER_CAST;
 pl.SetVelocity([0, 0, 0]);
 pl.SetMovetype(MOVETYPE_NONE);
 pl.m_timeUntilNextAttack = EX_LASER_CAST;
 pl.m_heroActionNextTime = pl.m_exLaserCastEnd + EX_LASER_RECOVERY;
 HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_DOUBLE_LASER);
 pl.StartSoundDef("weapon_ex_double_laser.windup", CHAN_WEAPON, true);
 makevectors(pl.GetViewAngle());
 pointparticles(particleeffectnum("ex_double_laser.cast"), pl.GetEyePos() + v_forward * 12, v_forward, 1);
 return true;
}
#endif
