/*
 * Melee clashes and Guard pushback (sokky, 2026-12-31).
 *
 * Clash: when a swing connects with someone whose own swing is live and
 * aimed back at the swinger, neither swing deals damage. Both swings end,
 * both players are pushed apart, and both lose melee for a while:
 *   hero def "melee_clash_lockout"   seconds (default stiletto_melee_clash_lockout, 3)
 * The lock (ncPlayer.m_meleeClashLock) gates the light melee and any held
 * ncWeaponBaseMelee weapon, so ArchStiletto's axe primary too. It never
 * blocks EX moves or guns (sokky, 2026-12-31).
 *
 * A swing is live from stiletto_melee_clash_window seconds before its hit
 * starts until that long after its hit window ends, as long as it has not
 * already landed. The window catches two swings resolving a frame or two
 * apart, which server think order would otherwise turn into a trade. A hit
 * during the other swing's wind-up (before the window) is a normal hit.
 *
 * Guard pushback: a melee hit stopped by Guard (or a perfect parry) pushes
 * the swinger away from the guard. A hit that breaks Guard pushes nobody,
 * so the attacker can still punish the stun.
 */

var float autocvar_stiletto_melee_clash = 1;
var float autocvar_stiletto_melee_clash_window = 0.1;
var float autocvar_stiletto_melee_clash_lockout = 3;
var float autocvar_stiletto_melee_clash_push = 250;
/* the defender must roughly face the swinger, like a Guard block */
var float autocvar_stiletto_melee_clash_facing = 0.25;
/* slack on top of the defender's melee_range, origin to origin */
var float autocvar_stiletto_melee_clash_reach_pad = 48;
var float autocvar_stiletto_melee_clash_debug = 0;

/* 0 = attacker, 1 = defender, 2 = both */
var float autocvar_stiletto_guard_pushback_target = 0;
var float autocvar_stiletto_guard_pushback = 320;
var float autocvar_stiletto_guard_pushback_lift = 0;
var float autocvar_stiletto_guard_pushback_parry = 1.5;

#ifdef SERVER
void
ncWeaponBaseMelee::_MeleeClashBegin(float hitStart, float hitEnd)
{
	ncPlayer p = (ncPlayer)GetOwner();
	m_meleeClashHitStart = time + hitStart;
	m_meleeClashHitEnd = time + max(hitStart, hitEnd);
	m_meleeClashLanded = false;
	m_meleeClashCancelled = false;
	if (p) {
		p.m_meleeClashSwing = this;
	}
}

bool
ncWeaponBaseMelee::_MeleeClashLive(void)
{
	float window = max(0, autocvar_stiletto_melee_clash_window);
	if (m_meleeClashCancelled || m_meleeClashLanded || m_meleeClashHitEnd <= 0) {
		return (false);
	}
	return (time >= m_meleeClashHitStart - window && time <= m_meleeClashHitEnd + window);
}

/* Push a player away from a point, flat. Velocity toward the point is
 * removed first, so a lunging swinger stops instead of sliding through. */
void
MeleeClash_PushAway(ncPlayer pl, vector from, float speed, float lift)
{
	vector away = pl.origin - from;
	away[2] = 0;
	if (vlen(away) < 1) {
		away = -anglesToForward([0, pl.v_angle[1], 0]);
		away[2] = 0;
	}
	away = normalize(away);
	vector vel = pl.GetVelocity();
	float along = vel * away;
	if (along < 0) {
		vel -= away * along;
	}
	vel += away * speed;
	if (lift > 0) {
		vel[2] = max(vel[2], lift);
		pl.flags &= ~FL_ONGROUND;
	}
	pl.SetVelocity(vel);
}

void
MeleeClash_Lockout(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (!pl) {
		return;
	}
	float lock = pl.GetDefFloat("melee_clash_lockout");
	if (lock <= 0) {
		lock = autocvar_stiletto_melee_clash_lockout;
	}
	/* Its own networked timer, not m_heroMeleeCooldown, which the EX
	 * Double Laser also waits on. */
	pl.m_meleeClashLock = max(pl.m_meleeClashLock, lock);
}

/* True when this hit on target clashed with target's own swing. */
bool
ncWeaponBaseMelee::_MeleeClash(entity target, vector hitPos)
{
	ncPlayer us = (ncPlayer)GetOwner();
	if (!autocvar_stiletto_melee_clash || !us || !target || target == us) {
		return (false);
	}
	if (!(target.flags & FL_CLIENT)) {
		return (false);
	}
	ncPlayer them = (ncPlayer)target;
	if (them.health <= 0) {
		return (false);
	}
	ncWeaponBaseMelee theirs = (ncWeaponBaseMelee)them.m_meleeClashSwing;
	if (!theirs || wasfreed(theirs) || theirs.GetOwner() != them || !theirs._MeleeClashLive()) {
		return (false);
	}
	/* Arch's flurry can't be interrupted: hits land as on anyone. */
	if (_AttackFloat("melee_no_clash") || theirs._AttackFloat("melee_no_clash")) {
		return (false);
	}
	/* Guard ends a swing; a guarding player blocks instead. */
	if (HeroActions_IsGuardActive(them)) {
		return (false);
	}

	/* Their swing has to be aimed at us and able to reach us. */
	vector toUs = us.origin - them.origin;
	toUs[2] = 0;
	float dist = vlen(toUs);
	if (dist > 1) {
		vector fwd = anglesToForward([0, them.v_angle[1], 0]);
		if (normalize(toUs) * fwd < autocvar_stiletto_melee_clash_facing) {
			return (false);
		}
	}
	if (dist > theirs.GetMeleeRange() + autocvar_stiletto_melee_clash_reach_pad) {
		return (false);
	}

	m_meleeClashCancelled = true;
	theirs.m_meleeClashCancelled = true;

	vector mid = (us.GetEyePos() + them.GetEyePos()) * 0.5;
	MeleeClash_PushAway(us, them.origin, autocvar_stiletto_melee_clash_push, 0);
	MeleeClash_PushAway(them, us.origin, autocvar_stiletto_melee_clash_push, 0);
	MeleeClash_Lockout(us);
	MeleeClash_Lockout(them);
	HeroActions_ClashEX(us, them);

	MeleeImpact_Send(them, mid, normalize(them.origin - us.origin), 2);
	us.StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);
	them.StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);

	if (autocvar_stiletto_melee_clash_debug) {
		print(sprintf("[melee_clash] %d (%s) vs %d (%s) dist=%g lock=%g/%g\n",
			num_for_edict(us), classname, num_for_edict(them), theirs.classname, dist,
			us.m_meleeClashLock, them.m_meleeClashLock));
	}
	return (true);
}

void
MeleeClash_GuardPushback(entity victim, entity attacker, bool parried)
{
	ncPlayer guard = (ncPlayer)victim;
	ncPlayer swinger = (ncPlayer)attacker;
	if (!guard || !swinger || guard == swinger || !(swinger.flags & FL_CLIENT)) {
		return;
	}
	float speed = autocvar_stiletto_guard_pushback;
	if (parried) {
		speed *= autocvar_stiletto_guard_pushback_parry;
	}
	if (speed <= 0) {
		return;
	}
	float who = autocvar_stiletto_guard_pushback_target;
	if (who == 0 || who == 2) {
		MeleeClash_PushAway(swinger, guard.origin, speed, autocvar_stiletto_guard_pushback_lift);
	}
	if (who == 1 || who == 2) {
		MeleeClash_PushAway(guard, swinger.origin, speed, autocvar_stiletto_guard_pushback_lift);
	}
}
#endif
