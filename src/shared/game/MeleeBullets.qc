/* Melee against bullets: Collier and Beaumont reflect ("reflect_bullets"),
 * Vagrant and Arch destroy ("can_cut"). Which shots are affected is decided by
 * ncProjectile::CanBeReflected / CanBeCut in ProjectileClash.qc. */
#ifdef SERVER

/* Does a box moving from `from` to `to` touch e's bounds? The box is
 * vecMins/vecMaxs around the moving point. */
static bool
MeleeBullets_BoxHits(vector from, vector to, vector vecMins, vector vecMaxs, entity e)
{
	vector lo = e.origin + e.mins - vecMaxs;
	vector hi = e.origin + e.maxs - vecMins;
	vector delta = to - from;
	float enter = 0.0f;
	float leave = 1.0f;

	for (int i = 0; i < 3; i++) {
		if (fabs(delta[i]) < 0.0001f) {
			if (from[i] < lo[i] || from[i] > hi[i]) {
				return (false);
			}
			continue;
		}
		float a = (lo[i] - from[i]) / delta[i];
		float b = (hi[i] - from[i]) / delta[i];
		enter = max(enter, min(a, b));
		leave = min(leave, max(a, b));
		if (enter > leave) {
			return (false);
		}
	}
	return (true);
}

/* An enemy shot this weapon can do something to, with no wall between. */
bool
ncWeaponBaseMelee::_MeleeBulletEligible(entity e)
{
	ncPlayer p = (ncPlayer)GetOwner();

	if (!p || !Projectile_Is(e) || e.owner == p || !PP_Compatible(e, p)) {
		return (false);
	}

	ncProjectile proj = (ncProjectile)e;
	if (proj.m_warpAttachedPlayer) {
		return (false);
	}
	if (!(m_bReflectBullets && proj.CanBeReflected()) && !proj.CanBeCut(m_flCutStrength)) {
		return (false);
	}

	if (is.Player(e.owner)) {
		ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
		if (rules && rules.IsTeamplay() && e.owner.team == p.team) {
			return (false);
		}
	}

	traceline(p.GetEyePos(), e.origin, MOVE_NOMONSTERS, p);
	return (trace_fraction >= 1.0f);
}

/* Reflect or destroy one eligible shot and lock the swing. */
bool
ncWeaponBaseMelee::_MeleeBulletHit(entity e)
{
	ncProjectile proj = (ncProjectile)e;
	ncPlayer p = (ncPlayer)GetOwner();

	if (autocvar_hero_actions_debug) {
		print(sprintf("[melee_bullets] %s %s %s of player %d\n", classname,
			m_bReflectBullets ? "reflects" : "cuts", proj.classname, num_for_edict(proj.owner)));
	}
	if (m_bReflectBullets) {
		proj.ReflectBy(p, this);
	} else {
		proj.Destroy();
	}
	_MeleeBulletLock();
	return (true);
}

void
ncWeaponBaseMelee::_MeleeBulletLock(void)
{
	ncPlayer p = (ncPlayer)GetOwner();
	string sndCut = GetDefString("snd_cut");

	/* Arch's flurry cuts everything in its way and carries on. */
	if (_AttackFloat("melee_no_bullet_lock")) {
		if (STRING_SET(sndCut)) {
			p.StartSoundDef(sndCut, CHAN_WEAPON, true);
		}
		return;
	}

	m_flDeflectCooldownEnd = time + m_flDeflectCooldown;
	if (m_bReflectBullets) {
		/* networked and predicted, so the client doesn't show a refused swing */
		p.m_heroMeleeCooldown = max(p.m_heroMeleeCooldown, m_flDeflectCooldown);
	} else if (p.m_activeWeapon == this) {
		/* the held weapon is the swing (Arch's axe) */
		p.m_timeUntilNextAttack = max(p.m_timeUntilNextAttack, m_flDeflectCooldown);
	}
	if (STRING_SET(sndCut)) {
		p.StartSoundDef(sndCut, CHAN_WEAPON, true);
	}
}

/* Every eligible shot in the box the swing covers. True if there was any. */
bool
ncWeaponBaseMelee::_MeleeBulletsInSwing(void)
{
	ncPlayer p = (ncPlayer)GetOwner();
	bool any = false;

	if (!p) {
		return (false);
	}

	vector vecMins = GetDefVector("melee_bounds_mins");
	vector vecMaxs = GetDefVector("melee_bounds_maxs");
	vector from = p.GetEyePos();
	vector to = from + anglesToForward(p.v_angle) * GetMeleeRange();
	entity nextShot = __NULL__;

	for (entity e = nextent(world); e; e = nextShot) {
		nextShot = nextent(e);
		if (e.solid == SOLID_BBOX && MeleeBullets_BoxHits(from, to, vecMins, vecMaxs, e)
			&& _MeleeBulletEligible(e)) {
			_MeleeBulletHit(e);
			any = true;
		}
	}
	return (any);
}

/* The same for one sample of an animated blade: segment pa-pb moving to a-b,
 * covered by the overlapping boxes the damage sweep uses. */
void
ncWeaponBaseMelee::_MeleeBulletsInSweep(vector pa, vector pb, vector a, vector b, float radius)
{
	if (!m_bReflectBullets && m_flCutStrength <= 0) {
		return;
	}

	vector extent = [1,1,1] * radius;
	float steps = max(1, ceil(vlen(b - a) / radius));
	entity nextShot = __NULL__;

	for (entity e = nextent(world); e; e = nextShot) {
		nextShot = nextent(e);
		if (e.solid != SOLID_BBOX || !Projectile_Is(e)) {
			continue;
		}
		for (float i = 0; i <= steps; i++) {
			float u = i / steps;
			if (MeleeBullets_BoxHits(pa + (pb - pa) * u, a + (b - a) * u, -extent, extent, e)) {
				if (_MeleeBulletEligible(e)) {
					_MeleeBulletHit(e);
				}
				break;
			}
		}
	}
}

/* Keeps the reflect open for "reflect_window" seconds after the hit frame. */
void
ncWeaponBaseMelee::_MeleeBulletWindowThink(void)
{
	ncPlayer p = (ncPlayer)GetOwner();

	if (time > m_bulletWindowEnd || !p || p.health <= 0 || !HeroActions_CanAttack(p)) {
		/* a timer that stops repeating removes itself */
		m_bulletWindowTimer.m_bRepeats = false;
		m_bulletWindowTimer = __NULL__;
		return;
	}
	_MeleeBulletsInSwing();
}
#endif
