/* Bullet clashes and melee reflects (rules by sokky, 2026-12-30).
 *
 * Ordinary bullets trade one for one through ncProjectile::Touch. Juliet's
 * shots carry a "clash_size":
 *   1 pea shot    trades one for one, like a bullet
 *   2 25% ball    destroys "clash_absorb" 1 smaller shot and keeps going
 *   3 55% ball    destroys 2
 *   4 death ball  destroys every bullet; hitscan passes through it
 * Equal sizes cancel out. A ball with no absorbs left trades one for one.
 * Hitscan bullets count as one shot against sizes 1 to 3. */
#ifdef SERVER

/* degrees per second a reflected shot bends toward its target */
var float autocvar_projectile_reflectHoming = 20.0f;
/* the shot stops bending once its target is outside this cone (25 degrees) */
#define REFLECT_HOMING_CONE 0.9063f
#define REFLECT_SPEED_SCALE 1.1f

bool
Projectile_Is(entity e)
{
	return (e && e != world && !wasfreed(e) && !e.removed
		&& substring(e.classname, 0, 11) == "projectile_");
}

/* 0 for anything that isn't one of the sized shots */
float
Projectile_ClashSize(entity e)
{
	if (!Projectile_Is(e)) {
		return (0);
	}
	return (((ncProjectile)e).m_clashSize);
}

/* This shot lost a clash against `other`. */
void
ncProjectile::ClashDestroyed(entity shot)
{
	m_vecImpactPos = origin;
	m_lastPlaneNormal = normalize(velocity) * -1.0f;
	_Explode(shot);
}

/* Spend one absorb. False when there is none left. */
bool
ncProjectile::ClashAbsorb(void)
{
	if (m_clashSize >= 4) {
		return (true);
	}
	if (m_clashAbsorb < 1) {
		return (false);
	}
	m_clashAbsorb -= 1;
	return (true);
}

/* Resolves both sides at once. Returns false when neither side is a ball, so
 * ordinary impacts keep their own handling. */
bool
ncProjectile::ClashWith(entity eOther)
{
	if (removed) {
		return (true);
	}
	if (!Projectile_Is(eOther)) {
		return (false);
	}

	ncProjectile shot = (ncProjectile)eOther;
	float otherSize = shot.m_clashSize;
	if (owner != shot.owner) HeroActions_ClashEX(owner, shot.owner);

	if (max(m_clashSize, otherSize) < 2) {
		return (false);
	}

	/* the death ball leaves its own side's shots alone */
	if (owner == shot.owner && max(m_clashSize, otherSize) >= 4) {
		return (true);
	}

	if (m_clashSize == otherSize) {
		shot.ClashDestroyed(this);
		ClashDestroyed(world);
		return (true);
	}

	ncProjectile big = (m_clashSize > otherSize) ? this : shot;
	ncProjectile small = (m_clashSize > otherSize) ? shot : this;
	bool survives = big.ClashAbsorb();

	small.ClashDestroyed(big);
	if (survives) {
		/* the contact clipped its velocity; carry on as if nothing was there */
		big.SetVelocity(big.m_flightVelocity);
	} else {
		big.ClashDestroyed(world);
	}
	return (true);
}

/* A hitscan bullet stopped on this shot. */
void
ncProjectile::ClashHitscan(entity bullet)
{
	if (bullet) HeroActions_ClashEX(bullet.owner, owner);
	if (!ClashAbsorb()) {
		ClashDestroyed(bullet);
	}
}

/* The death ball is a trigger volume: shots fly through it without touching,
 * so it looks for them itself. */
void
ncProjectile::_VolumeClash(void)
{
	if (m_clashSize < 4) {
		return;
	}

	vector volumeMin = origin + mins;
	vector volumeMax = origin + maxs;
	entity nextShot = __NULL__;

	for (entity e = nextent(world); e; e = nextShot) {
		nextShot = nextent(e);
		if (e == this || e.solid == SOLID_NOT || e.movetype == MOVETYPE_NONE
			|| e.owner == owner || !Projectile_Is(e) || !PP_Compatible(e, this)) {
			continue;
		}
		if (e.origin[0] + e.mins[0] > volumeMax[0] || e.origin[0] + e.maxs[0] < volumeMin[0]
			|| e.origin[1] + e.mins[1] > volumeMax[1] || e.origin[1] + e.maxs[1] < volumeMin[1]
			|| e.origin[2] + e.mins[2] > volumeMax[2] || e.origin[2] + e.maxs[2] < volumeMin[2]) {
			continue;
		}
		ClashWith(e);
		if (wasfreed(this) || removed) {
			return;
		}
	}
}

/* ---- melee ---- */

bool
ncProjectile::CanBeReflected(void)
{
	return (m_clashSize <= 2 && solid == SOLID_BBOX && movetype != MOVETYPE_NONE
		&& !GetDefBool("no_reflect"));
}

/* strength 1 cuts up to the 25% ball, strength 2 the 55% ball too */
bool
ncProjectile::CanBeCut(float strength)
{
	return (strength > 0 && m_clashSize <= strength + 1 && solid == SOLID_BBOX);
}

/* Send the shot back at whoever owns it. It now belongs to `reflector`. Every
 * reflect adds 1 damage and 10% speed. */
void
ncProjectile::ReflectBy(entity reflector, ncWeapon weapon)
{
	entity shooter = owner;
	float speed = vlen(velocity);
	vector dir;

	if (speed < 1.0f) {
		speed = vlen(m_flightVelocity);
	}
	speed *= REFLECT_SPEED_SCALE;

	if (shooter && shooter != world && !wasfreed(shooter) && shooter.health > 0) {
		m_reflectTarget = shooter;
		dir = normalize(shooter.origin + (shooter.mins + shooter.maxs) * 0.5f - origin);
	} else {
		m_reflectTarget = __NULL__;
		dir = normalize(velocity) * -1.0f;
	}

	owner = reflector;
	SetWeaponOwner(weapon);
	m_reflectCount++;

	/* thrown shots fly straight once reflected */
	SetMovetype(MOVETYPE_FLYMISSILE);
	SetAngles(vectoangles(dir));
	UpdateRotatedCollisionBounds();
	m_flightVelocity = dir * speed;
	SetVelocity(m_flightVelocity);

	/* a fresh fuse, so a shot reflected late still gets back */
	if (m_flFuse > 0.0f) {
		ScheduleThink(_FuseEnded, m_flFuse);
	}
	if (!m_reflectTimer) {
		m_reflectTimer = ncTimer::TemporaryTimer(this, _ReflectHomingThink, 0.0f, true);
	}
	SendFlags = (-1);
}

void
ncProjectile::_ReflectHomingThink(void)
{
	if (wasfreed(this) || removed || !m_reflectTarget || autocvar_projectile_reflectHoming <= 0) {
		return;
	}
	if (wasfreed(m_reflectTarget) || m_reflectTarget.health <= 0
		|| m_reflectTarget.classname == "spectator" || !PP_Compatible(this, m_reflectTarget)) {
		m_reflectTarget = __NULL__;
		return;
	}

	vector toward = normalize(m_reflectTarget.origin
		+ (m_reflectTarget.mins + m_reflectTarget.maxs) * 0.5f - origin);
	vector dir = normalize(m_flightVelocity);
	float facing = dir * toward;

	if (facing < REFLECT_HOMING_CONE) {
		m_reflectTarget = __NULL__;
		return;
	}

	/* turn at a fixed rate within the plane of both directions */
	vector side = toward - dir * facing;
	float sine = vlen(side);
	if (sine < 0.0001f) {
		return;
	}
	float turn = min(autocvar_projectile_reflectHoming * frametime * (M_PI / 180.0f), sine);
	dir = normalize(dir * cos(turn) + (side * (1.0f / sine)) * sin(turn));

	m_flightVelocity = dir * vlen(m_flightVelocity);
	SetVelocity(m_flightVelocity);
	SetAngles(vectoangles(dir));
	UpdateRotatedCollisionBounds();
}
#endif
