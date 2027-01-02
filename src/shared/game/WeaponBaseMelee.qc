/*
 * Copyright (c) 2026 Nuclide / Bulwark Protofunny.
 *
 * Base melee weapon class — TF2 CTFWeaponBaseMelee line+hull swing.
 *
 * Mirrors source-sdk-2013 tf_weaponbase_melee.cpp DoSwingTraceInternal:
 *   1. Line trace from eye along look (precision)
 *   2. If miss, UTIL_TraceHull with ±18 AABB (forgiveness vs entity BBOX,
 *      not mesh hitboxes — MASK_SOLID / MOVE_NORMAL equivalent)
 * Cleave (melee_cleave 1) then hits additional targets in the swing volume.
 *
 * testDistance must be 0: a negative testDistance required a LINE hit in
 * UseAmmo before FiredWeaponAttack ran, so the hull phase never executed.
 *
 * EntityDef keys added on top of ncWeapon:
 *   "melee_range"          swing distance (default 64)
 *   "melee_bounds_mins"    hull min for trace (default -18 -18 -18)
 *   "melee_bounds_maxs"    hull max for trace (default 18 18 18)
 *   "melee_cleave"         enable multi-target (default 0)
 *   "melee_damage"         damage per hit (may use skill: prefix)
 *   "melee_push"           push / knockback force
 *   "melee_hit_delay"      seconds before DoSwingTrace (default 0)
 *   "melee_cancel_on_interrupt" own the delayed hit and cancel on death/guard/gesture change
 *   "melee_socket_sweep"   use timed animated sockets instead of a forward trace
 *   "melee_active_end"     seconds when socket damage stops
 *   "melee_sweep_tag_a/b"  IQM bones spanning the striking surface
 *   "melee_sweep_radius"   half-extent of the overlapping swept hulls
 *   "melee_sweep_length"   optional blade length beyond tag B, along A -> B
 *   "melee_sweep_tip_offset" distance beyond tag B where that blade begins
 *   "melee_shaft_tip_offset" extension of the sour segment beyond its tag B
 *   "melee_shaft_tag_a/b"  optional second segment (shaft/sour spot); the
 *                          head segment is traced first each sample, so a
 *                          target touched by both takes the head hit
 *   "melee_shaft_radius"   half-extent for the shaft hulls (default: sweep radius)
 *   "melee_shaft_damage"   damage for shaft hits (default: melee_damage)
 *   "melee_shaft_push_scale" multiplier on melee_push for shaft hits (default 1)
 *   "act_attack_chain_a/b"   optional: attacking again while the previous
 *                          swing recovers plays a, then b, a, ... (same
 *                          hit window and fireRate as act_attack)
 *
 * Parent keys that still apply:
 *   "testDistance"   must be 0 for TF2-style swings (see above)
 *   "fireRate"       cooldown on fire
 *   "failRate"       unused when testDistance is 0
 *   "snd_hit"        sound on successful hit
 *   "snd_failed"     sound on miss (played from DoSwingTrace)
 *   "ammoRequired"   should be 0 for pure melee
 */

void
ncWeaponBaseMelee::ncWeaponBaseMelee(void)
{
}

#ifdef SERVER
void
ncWeaponBaseMelee::Spawned(void)
{
	super::Spawned();

	/* Explicitly precache sounds — EntityDef_Precaches only runs during
	 * initial map loading (g_ents_initialized == false), but weapons are
	 * typically given to the player after that point.  */
	string snd;
	snd = GetDefString("snd_swing");
	if (snd) { precache.Sound(snd); }
	snd = GetDefString("snd_hit");
	if (snd) { precache.Sound(snd); }
	snd = GetDefString("snd_failed");
	if (snd) { precache.Sound(snd); }

	/* Read deflect/cut config from def */
	m_flCutStrength = GetDefFloat("can_cut");
	m_bReflectBullets = GetDefBool("reflect_bullets");
	m_flDeflectCooldown = max(0, GetDefFloat("deflect_cooldown"));
	m_flDeflectCooldownEnd = 0;

	snd = GetDefString("snd_cut");
	if (snd) { precache.Sound(snd); }
	snd = GetDefString("snd_backstab");
	if (snd) { precache.Sound(snd); }
}

void
ncWeaponBaseMelee::PrimaryAttack(void)
{
	ncPlayer p;
	string snd;
	string actName;
	float seq;
	float rate;
	float shotAnim;

	if (CanFire() == false) {
		Idle();
		return;
	}

	/* locked after cutting or reflecting bullets */
	if (time < m_flDeflectCooldownEnd) {
		Idle();
		return;
	}

	p = (ncPlayer)GetOwner();
	if (!p || p.m_heroMeleeCooldown > 0.0f || p.m_meleeClashLock > 0.0f) {
		return;
	}

	m_meleeAttackDef = "";
	m_flCutStrength = GetDefFloat("can_cut");

	/* Skip full Attack() — it calls Event_FireWeapon() with whatever the
	 * *active* weapon last set as m_actAttack (Collier sidearm = gun shoot).
	 * Mirror axe logic: swing trace + owner/weapon melee gesture only. */
	snd = GetDefString("snd_swing");
	if (STRING_SET(snd)) {
		p.StartSoundDef(snd, CHAN_WEAPON, true);
	}

	/* Animation/sound start now; optional windup before the hit trace.
	 * Boss Installs run the attack clock faster: def-space windows become
	 * shorter real-time windows, matching MeleeGestureSpeed's playback. */
	float clock = ArchInstall_AttackSpeed(p);
	float hitDelay = GetDefFloat("melee_hit_delay") / clock;
	bool socketSweep = GetDefBool("melee_socket_sweep");
	/* Before an instant swing resolves: it may clash at once. */
	_MeleeClashBegin(max(0, hitDelay), max(0, hitDelay));
	if (socketSweep) {
		/* Auxiliary inventory weapons have no model/PVS to wake their think.
		 * Match the owned delayed-hit path so timed sweeps run while holstered. */
		if (!m_viewModel) customphysics = __NULL__;
		/* Started below, after selecting the matching third-person sequence. */
	} else if (hitDelay > 0.0f) {
		if (GetDefBool("melee_cancel_on_interrupt")) {
			/* The weapon owns this windup, so deletion/hero changes cancel it. */
			/* Auxiliary inventory weapons have no world model/PVS to wake in. */
			customphysics = __NULL__;
			think = _MeleeHitThink;
			nextthink = time + hitDelay;
		} else {
			ncTimer::TemporaryTimer(this, _MeleeHitThink, hitDelay, false);
		}
	} else {
		FiredWeaponAttack("");
	}

	rate = GetDefFloat("fireRate");
	if (rate <= 0) {
		rate = 0.5;
	}
	SetAttackNext(rate);

	/* ALT melee has no viewmodel — hide the held gun for the swing duration. */
	if (!m_viewModel) {
		/* SetAttackNext applied the same Install attack-speed scale. */
		p.m_heroMeleeHolster = rate / ArchInstall_AttackSpeed(p);
	}

	/* Viewmodel swing when this melee *is* the held weapon (Arch axe). */
	if (m_viewModel) {
		shotAnim = GetSubDefActVM(classname, "fire", m_viewModel);
		if (shotAnim < 0) {
			shotAnim = 0;
		}
		SetWeaponFrame(shotAnim);
		SetIdleNext(frameduration(m_viewModel, shotAnim));
	}

	/* Third-person: weapon act_attack (CSO knife) first, else owner
	 * m_actAttack like Event_FireWeapon / axe animPrefix. */
	seq = ACTIVITY_NOTFOUND;
	if (p.IsCrouching()) {
		actName = GetDefString("act_attack_crouch");
		if (!STRING_SET(actName)) {
			actName = "crouch_shoot_knife";
		}
	} else {
		actName = GetDefString("act_attack");
		if (!STRING_SET(actName)) {
			actName = "ref_shoot_knife";
		}
	}
	/* Chained swings (Arch's Wild Swing): attacking again while the last
	 * swing still recovers alternates act_attack_chain_a / _b. Decided from
	 * the predicted anim_top fields, so client and server pick the same. */
	string chainA = GetDefString("act_attack_chain_a");
	string chainB = GetDefString("act_attack_chain_b");
	if (STRING_SET(chainA) && STRING_SET(chainB) && p.modelindex > 0
	    && p.anim_top_delay > 0.0f) {
		if (p.anim_top == frameforname(p.modelindex, chainA)) {
			actName = chainB;
		} else if (p.anim_top == frameforname(p.modelindex, chainB)
		    || p.anim_top == frameforname(p.modelindex, actName)) {
			actName = chainA;
		}
	}
	if (STRING_SET(actName) && p.modelindex > 0) {
		seq = frameforname(p.modelindex, actName);
	}
	if (seq < 0) {
		seq = p.m_actAttack;
	}
	if (seq >= 0 && seq != ACTIVITY_NOTFOUND) {
		p.PlayGesture(seq, -1);
		p.SendFlags |= PLAYER_TOPFRAME;
		if (socketSweep) {
			_MeleeSweepBegin(p, seq, hitDelay, clock);
		}
	}
}

/* Def key of the attack being made: a special attack's own def (Arch's
 * charge moves, arch_charge.qc), or this weapon's. */
string
ncWeaponBaseMelee::_AttackKey(string keyName)
{
	if (STRING_SET(m_meleeAttackDef)) {
		return EntityDef_GetKeyValue(m_meleeAttackDef, keyName);
	}
	return GetDefString(keyName);
}

float
ncWeaponBaseMelee::_AttackFloat(string keyName)
{
	return stof(_AttackKey(keyName));
}

/* A swing described by another def on the same weapon. The caller has played
 * the gesture and set the attack lock on both VMs. */
void
ncWeaponBaseMelee::_MeleeSpecialAttack(string attackDef, float seq)
{
	ncPlayer p = (ncPlayer)GetOwner();
	string snd;

	if (!p) {
		return;
	}
	m_meleeAttackDef = attackDef;
	m_flCutStrength = _AttackFloat("can_cut");
	snd = _AttackKey("snd_swing");
	if (STRING_SET(snd)) {
		p.StartSoundDef(snd, CHAN_WEAPON, true);
	}
	float hitDelay = _AttackFloat("melee_hit_delay");
	_MeleeClashBegin(hitDelay, hitDelay);
	_MeleeSweepBegin(p, seq, hitDelay, 1.0f);
}

void
ncWeaponBaseMelee::_MeleeSweepBegin(entity swinger, float seq, float hitDelay, float clock)
{
	ncPlayer p = (ncPlayer)swinger;

	think = __NULL__;
	nextthink = 0;
	if (seq < 0) {
		return;
	}
	p.m_archSwingStacked = false;
	m_meleeSweepOwner = p;
	m_meleeSweepModel = p.modelindex;
	m_meleeSweepAnim = seq;
	m_meleeSweepStart = time;
	m_meleeSweepSample = max(0, hitDelay);
	m_meleeSweepEnd = min(_AttackFloat("melee_active_end") / clock, frameduration(p.modelindex, seq) / p.MeleeGestureSpeed(seq));
	m_meleeSweepRadius = max(1, _AttackFloat("melee_sweep_radius"));
	m_meleeSweepTagA = gettagindex(p, _AttackKey("melee_sweep_tag_a"));
	m_meleeSweepTagB = gettagindex(p, _AttackKey("melee_sweep_tag_b"));
	m_meleeSweepHasPrevious = false;
	m_meleeShaftTagA = 0;
	m_meleeShaftTagB = 0;
	if (STRING_SET(_AttackKey("melee_shaft_tag_a")) && STRING_SET(_AttackKey("melee_shaft_tag_b"))) {
		m_meleeShaftTagA = gettagindex(p, _AttackKey("melee_shaft_tag_a"));
		m_meleeShaftTagB = gettagindex(p, _AttackKey("melee_shaft_tag_b"));
	}
	m_meleeShaftRadius = _AttackFloat("melee_shaft_radius");
	if (m_meleeShaftRadius <= 0) {
		m_meleeShaftRadius = m_meleeSweepRadius;
	}
	m_meleeShaftHasPrevious = false;
	m_meleeSweepOnShaft = false;
	m_meleeSweepHitCount = 0;
	/* "melee_rehit": the same target can be hit again this often */
	m_meleeRehit = _AttackFloat("melee_rehit") / clock;
	m_meleeRehitNext = m_meleeSweepSample + m_meleeRehit;
	if (m_meleeSweepTagA > 0 && m_meleeSweepTagB > 0
	    && m_meleeSweepEnd > m_meleeSweepSample) {
		m_meleeClashHitEnd = time + m_meleeSweepEnd;
		think = _MeleeSweepThink;
		nextthink = time + max(0.001, hitDelay);
	}
	if (autocvar(melee_sweep_debug, 0)) {
		print(sprintf("[melee_sweep] %s anim=%g active=%g..%g tags=%g,%g radius=%g\n",
			classname, seq, m_meleeSweepSample, m_meleeSweepEnd,
			m_meleeSweepTagA, m_meleeSweepTagB, m_meleeSweepRadius));
	}
}

void
ncWeaponBaseMelee::_MeleeSweepTrace(vector from, vector to, float radius)
{
	ncPlayer p = (ncPlayer)GetOwner();
	vector extent = [1,1,1] * radius;
	if (m_meleeClashCancelled) {
		return;
	}
	tracebox(from, -extent, extent, to, MOVE_NORMAL, p);
	entity target = trace_ent;
	vector hit = trace_endpos;
	/* FTE reports fraction=1 even for a stationary hull fully inside a
	 * target. Initial overlap is a real contact during the active window. */
	if ((trace_fraction == 1.0f && !trace_startsolid) || !target || target == p || target == world) {
		return;
	}
	ncSurfacePropEntity victim = (ncSurfacePropEntity)target;
	if (!victim.IsVulnerable || !victim.IsVulnerable()) {
		return;
	}
	for (int i = 0; i < m_meleeSweepHitCount; i++) {
		if (m_meleeSweepHits[i] == target) {
			return;
		}
	}
	if (m_meleeSweepHitCount >= 64 || (!GetMeleeCleave() && m_meleeSweepHitCount > 0)) {
		return;
	}
	/* An axe extending through a wall must not damage someone behind it. */
	traceline(p.origin + [0,0,20], hit, MOVE_NOMONSTERS, p);
	if (trace_fraction < 1.0f || trace_startsolid) {
		return;
	}
	/* Two swings meeting cancel each other (MeleeClash.qc). */
	if (_MeleeClash(target, hit)) {
		return;
	}
	m_meleeClashLanded = true;
	m_meleeSweepHits[m_meleeSweepHitCount++] = target;
	if (m_meleeSweepOnShaft) {
		float shaftDamage = GetMeleeDamage();
		float shaftPush = GetMeleePush();
		if (STRING_SET(_AttackKey("melee_shaft_damage"))) {
			shaftDamage = stof(_AttackKey("melee_shaft_damage"));
		}
		if (STRING_SET(_AttackKey("melee_shaft_push_scale"))) {
			shaftPush *= _AttackFloat("melee_shaft_push_scale");
		}
		_ApplyMeleeHit(target, hit, normalize(hit - p.origin), shaftDamage, shaftPush);
	} else {
		ApplyMeleeDamage(target, hit, normalize(hit - p.origin));
	}
	if (autocvar(melee_sweep_debug, 0)) {
		print(sprintf("[melee_sweep] %s hit %d elapsed=%g at=%v\n", m_meleeSweepOnShaft ? "shaft" : "head",
			num_for_edict(target), time-m_meleeSweepStart, hit));
	}
}

void
ncWeaponBaseMelee::_MeleeSweepThink(void)
{
	ncPlayer p = (ncPlayer)GetOwner();
	nextthink = 0;
	if (m_meleeClashCancelled) {
		return;
	}
	/* Death, ownership/model changes, weapon switches, guard, or another
	 * gesture cancel the attack. The weapon owns its think, so removal also
	 * cancels it; no detached timer can fire against a recycled weapon. */
	if (!p || p != m_meleeSweepOwner || p.health <= 0
	    || p.modelindex != m_meleeSweepModel || p.anim_top != m_meleeSweepAnim
	    || !HeroActions_CanAttack(p) || (m_viewModel && p.m_activeWeapon != this)) {
		return;
	}
	float until = min(time - m_meleeSweepStart, m_meleeSweepEnd);
	if (until < m_meleeSweepSample) {
		nextthink = time + 0.001;
		return;
	}
	/* A scratch pose uses the exported animation directly, independent of
	 * whichever gait the player's render skeleton last evaluated. It is
	 * removed in this call and never becomes a networked model entity. */
	entity pose = spawn();
	pose.modelindex = m_meleeSweepModel;
	pose.origin = p.origin;
	pose.angles = [0,p.v_angle[1],0];
	pose.frame = m_meleeSweepAnim;
	pose.skeletonindex = skel_create(m_meleeSweepModel);
	int savedMask = p.hitcontentsmaski;
	p.hitcontentsmaski = CONTENTBITS_POINTSOLID | CONTENTBIT_CORPSE;
	bool done = false;
	while (!done) {
		pose.frame1time = p.MeleeGestureTime(m_meleeSweepAnim, m_meleeSweepSample);
		skel_build(pose.skeletonindex, pose, pose.modelindex, 0, 0, 0, 1);
		vector a = gettaginfo(pose, m_meleeSweepTagA);
		vector b = gettaginfo(pose, m_meleeSweepTagB);
		/* Optional energy blade beyond the end socket, along the socket pair.
		 * Juliet shares the cannon muzzle's HandR + 18-unit placement. */
		float bladeLength = _AttackFloat("melee_sweep_length");
		if (bladeLength > 0) {
			vector direction = normalize(b - a);
			a = b + direction * _AttackFloat("melee_sweep_tip_offset");
			b = a + direction * bladeLength;
		}
		if (!m_meleeSweepHasPrevious) {
			m_meleeSweepPreviousA = a;
			m_meleeSweepPreviousB = b;
			m_meleeSweepHasPrevious = true;
		}
		_MeleeBulletsInSweep(m_meleeSweepPreviousA, m_meleeSweepPreviousB, a, b, m_meleeSweepRadius);
		/* Overlapping hulls cover the blade segment and sweep its travel.
		 * Half-frame steps avoid tunnelling even when a server tick is late. */
		float steps = max(1, ceil(vlen(b-a) / m_meleeSweepRadius));
		for (float i = 0; i <= steps; i++) {
			float u = i / steps;
			_MeleeSweepTrace(m_meleeSweepPreviousA + (m_meleeSweepPreviousB-m_meleeSweepPreviousA)*u,
				a + (b-a)*u, m_meleeSweepRadius);
		}
		m_meleeSweepPreviousA = a;
		m_meleeSweepPreviousB = b;
		/* Shaft after the head, so a target both segments reach this sample
		 * takes the sweet spot. Earlier shaft contact still wins: first touch
		 * decides, like any spacing-based sour spot. */
		if (m_meleeShaftTagA > 0 && m_meleeShaftTagB > 0) {
			vector sa = gettaginfo(pose, m_meleeShaftTagA);
			vector sb = gettaginfo(pose, m_meleeShaftTagB);
			sb += normalize(sb - sa) * _AttackFloat("melee_shaft_tip_offset");
			if (!m_meleeShaftHasPrevious) {
				m_meleeShaftPreviousA = sa;
				m_meleeShaftPreviousB = sb;
				m_meleeShaftHasPrevious = true;
			}
			_MeleeBulletsInSweep(m_meleeShaftPreviousA, m_meleeShaftPreviousB, sa, sb, m_meleeShaftRadius);
			float shaftSteps = max(1, ceil(vlen(sb-sa) / m_meleeShaftRadius));
			m_meleeSweepOnShaft = true;
			for (float j = 0; j <= shaftSteps; j++) {
				float v = j / shaftSteps;
				_MeleeSweepTrace(m_meleeShaftPreviousA + (m_meleeShaftPreviousB-m_meleeShaftPreviousA)*v,
					sa + (sb-sa)*v, m_meleeShaftRadius);
			}
			m_meleeSweepOnShaft = false;
			m_meleeShaftPreviousA = sa;
			m_meleeShaftPreviousB = sb;
		}
		if (m_meleeRehit > 0 && m_meleeSweepSample >= m_meleeRehitNext) {
			m_meleeRehitNext += m_meleeRehit;
			m_meleeSweepHitCount = 0;
		}
		if (m_meleeSweepSample >= until || m_meleeClashCancelled) {
			done = true;
		} else {
			m_meleeSweepSample = min(m_meleeSweepSample + 1.0/120.0, until);
		}
	}
	p.hitcontentsmaski = savedMask;
	skel_delete(pose.skeletonindex);
	remove(pose);
	if (until < m_meleeSweepEnd && !m_meleeClashCancelled) {
		nextthink = time + 1.0/120.0;
	} else if (autocvar(melee_sweep_debug, 0)) {
		print(sprintf("[melee_sweep] ended %s hits=%i\n", classname, m_meleeSweepHitCount));
	}
}

void
ncWeaponBaseMelee::FiredWeaponAttack(string fireInfo)
{
	ncPlayer ourOwner = (ncPlayer)GetOwner();
	if (!ourOwner) {
		return;
	}

	_SetWeaponState(WEAPONSTATE_IDLE);

	/* apply weapon-owned knockback to the shooter */
	if (m_fiKnockBack) {
		ourOwner.AddVelocity(
			anglesToForward(ourOwner.v_angle) * -m_fiKnockBack);
	}

	/* do the melee swing — replaces the projectile spawn */
	DoSwingTrace();
}

void
ncWeaponBaseMelee::_MeleeHitThink(void)
{
	/* a clash already spent this swing */
	if (m_meleeClashCancelled) {
		nextthink = 0;
		return;
	}
	if (GetDefBool("melee_cancel_on_interrupt")) {
		nextthink = 0;
		ncPlayer p = (ncPlayer)GetOwner();
		if (!p || p.health <= 0 || p.HasVFlags(VFL_INCAPACITATED)
		    || HeroActions_IsGuardActive(p)
		    || p.anim_top != frameforname(p.modelindex, GetDefString("act_attack"))) return;
	}
	FiredWeaponAttack("");
}

float
ncWeaponBaseMelee::GetMeleeRange(void)
{
	return max(1, _AttackFloat("melee_range"));
}

float
ncWeaponBaseMelee::GetMeleeDamage(void)
{
	return stof(_AttackKey("melee_damage"));
}

float
ncWeaponBaseMelee::GetMeleePush(void)
{
	return _AttackFloat("melee_push");
}

bool
ncWeaponBaseMelee::GetMeleeCleave(void)
{
	return (_AttackFloat("melee_cleave") != 0);
}

void
ncWeaponBaseMelee::DoSwingTrace(void)
{
	ncPlayer pPlayer = (ncPlayer)GetOwner();
	if (!pPlayer)
		return;

	/* Reflect first: a reflected bullet belongs to the swinger, so it no
	 * longer blocks the swing itself. The window then stays open briefly for
	 * bullets still flying into the volume. */
	if (m_bReflectBullets) {
		m_bulletWindowEnd = time + GetDefFloat("reflect_window");
		_MeleeBulletsInSwing();
		if (!m_bulletWindowTimer && m_bulletWindowEnd > time) {
			m_bulletWindowTimer = ncTimer::TemporaryTimer(this, _MeleeBulletWindowThink, 0.0f, true);
		}
	}

	float fRange = GetMeleeRange();
	vector vecMins = GetDefVector("melee_bounds_mins");
	vector vecMaxs = GetDefVector("melee_bounds_maxs");

	/* TF2 defaults: static Vector vecSwingMinsBase( -18, -18, -18 ); */
	if (vecMins_x == 0 && vecMins_y == 0 && vecMins_z == 0)
		vecMins = [-18,-18,-18];

	if (vecMaxs_x == 0 && vecMaxs_y == 0 && vecMaxs_z == 0)
		vecMaxs = [18,18,18];

	vector vecForward = anglesToForward(pPlayer.v_angle);
	vector vecStart = pPlayer.GetEyePos();
	vector vecEnd = vecStart + vecForward * fRange;

	/* MASK_SOLID analogue: entity BBOX (SOLID_BBOX/SLIDEBOX), not mesh
	 * hitboxes. MOVE_HITMODEL would be the bullet/hitbox path — avoid it. */
	int oldHitContents = pPlayer.hitcontentsmaski;
	pPlayer.hitcontentsmaski = CONTENTBITS_POINTSOLID | CONTENTBIT_CORPSE;

	/* phase 1 — line (UTIL_TraceLine) */
	traceline(vecStart, vecEnd, MOVE_NORMAL, pPlayer);

	bool bLineHit = (trace_fraction < 1.0);
	entity eLineHit = trace_ent;
	vector vecLinePos = trace_endpos;

	/* phase 2 — hull (UTIL_TraceHull) only when the line missed entirely.
	 * ±18 AABB sweep connects vs player/monster collision boxes even when
	 * the crosshair is not centred on the visual mesh. */
	bool bHullHit = false;
	entity eHullHit = __NULL__;
	vector vecHullPos = vecEnd;

	if (!bLineHit) {
		tracebox(vecStart, vecMins, vecMaxs, vecEnd, MOVE_NORMAL, pPlayer);

		if (trace_fraction < 1.0) {
			bHullHit = true;
			eHullHit = trace_ent;
			vecHullPos = trace_endpos;
		}
	}

	pPlayer.hitcontentsmaski = oldHitContents;

	entity eTarget = __NULL__;
	vector vecHitPos = vecEnd;
	vector vecHitDir = vecForward;

	if (bLineHit) {
		eTarget = eLineHit;
		vecHitPos = vecLinePos;
	} else if (bHullHit) {
		eTarget = eHullHit;
		vecHitPos = vecHullPos;
	}

	vecHitDir = normalize(vecHitPos - vecStart);

	/* Cut bullets anywhere in the swing volume, unless a victim is in front
	 * of them. As before, a cut spends the swing. */
	if (m_flCutStrength > 0) {
		ncSurfacePropEntity spFirst = (ncSurfacePropEntity)eTarget;
		if (!(spFirst && spFirst.IsVulnerable && spFirst.IsVulnerable()) && _MeleeBulletsInSwing()) {
			return;
		}
	}

	ncSurfacePropEntity spTarget = (ncSurfacePropEntity)eTarget;
	if (spTarget && spTarget.IsVulnerable() && eTarget != pPlayer) {
		/* Two swings meeting cancel each other (MeleeClash.qc). */
		if (_MeleeClash(eTarget, vecHitPos)) {
			return;
		}
		m_meleeClashLanded = true;
		ApplyMeleeDamage(eTarget, vecHitPos, vecHitDir);
	} else {
		/* clean miss — swing already played; impact miss cue here */
		string sndMiss = GetDefString("snd_failed");
		if (sndMiss) {
			pPlayer.StartSoundDef(sndMiss, CHAN_WEAPON, true);
		}
		return;
	}

	/* cleave: TF2 UTIL_EntitiesAlongRay analogue — extra targets in volume */
	if (!GetMeleeCleave())
		return;

	entity eSeen = __NULL__;
	eSeen = nextent(world);
	while (eSeen)
	{
		if (eSeen == pPlayer)
			{ eSeen = nextent(eSeen); continue; }
		if (eSeen == eTarget)
			{ eSeen = nextent(eSeen); continue; }
		if (!(eSeen.flags & (FL_CLIENT | FL_MONSTER)))
			{ eSeen = nextent(eSeen); continue; }

		ncSurfacePropEntity spSeen = (ncSurfacePropEntity)eSeen;
		if (!spSeen || !spSeen.IsVulnerable())
			{ eSeen = nextent(eSeen); continue; }

		vector vecToTarget = eSeen.origin - vecStart;
		float flDist = vlen(vecToTarget);
		/* hull corner extends ~18*sqrt(3) past range — pad like TF2 */
		if (flDist > fRange + 32)
			{ eSeen = nextent(eSeen); continue; }

		vector vecDir = normalize(vecToTarget);
		if (vecDir * vecForward < 0.1)
			{ eSeen = nextent(eSeen); continue; }

		/* hull sweep toward this target's origin (entity BBOX) */
		tracebox(vecStart, vecMins, vecMaxs, eSeen.origin, MOVE_NORMAL, pPlayer);

		if (trace_fraction < 1.0 && trace_ent == eSeen) {
			if (_MeleeClash(eSeen, trace_endpos)) {
				return;
			}
			ApplyMeleeDamage(eSeen, trace_endpos, vecDir);
		}

		eSeen = nextent(eSeen);
	}
}

void
ncWeaponBaseMelee::ApplyMeleeDamage(entity eTarget, vector vecHitPos, vector vecHitDir)
{
	_ApplyMeleeHit(eTarget, vecHitPos, vecHitDir, GetMeleeDamage(), GetMeleePush());
}

/* Shared by the head (sweet spot) and shaft (sour spot) segments. */
void
ncWeaponBaseMelee::_ApplyMeleeHit(entity eTarget, vector vecHitPos, vector vecHitDir, float fDamage, float fPush)
{
	ncPlayer pPlayer = (ncPlayer)GetOwner();
	if (!pPlayer)
		return;

	if (!eTarget)
		return;

	ncSurfacePropEntity spTarget = (ncSurfacePropEntity)eTarget;
	if (!spTarget || !spTarget.IsVulnerable())
		return;

	ncDict damageDecl;
	damageDecl = spawn(ncDict);
	damageDecl.AddKey("damage", itos(fDamage));
	damageDecl.AddKey("weapon", classname);
	damageDecl.AddKey("guardParry", "1");
	/* a melee hit: Guard pushes the swinger back (MeleeClash.qc) */
	damageDecl.AddKey("melee", "1");
	damageDecl.AddKey("meleeImpact", _AttackKey("melee_impact"));
	damageDecl.AddKey("location", vtos(vecHitPos));

	if (fPush > 0) {
		damageDecl.AddKey("push", ftos(fPush));
		damageDecl.AddKey("knockback", ftos(fPush));
	}

	spTarget.Damage(this, pPlayer, damageDecl, 1.0, vecHitDir, vecHitPos);
	remove(damageDecl);

	/* hit sound — played on the attacker (for hit confirmation) and on
	 * the target (so the victim hears it too), matching the projectile
	 * system's snd_hitActor pattern. */
	string sndHit = GetDefString("snd_hit");
	if (sndHit) {
		pPlayer.StartSoundDef(sndHit, CHAN_WEAPON, true);
		SoundDef_Play(eTarget, CHAN_BODY, sndHit);
	}
}

#endif
