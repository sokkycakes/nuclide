/*
 * Per-hero EX moves (sokky, 2027-01-01). Each replaces Double Lasers in
 * that hero's "groove_action_z" and costs the same full EX bar; heroes that
 * don't name one keep Double Lasers from hero_base.def.
 *
 *   piercing_magnum  Collier     zoom with a laser sight for up to 3 s, primary
 *                                fires a piercing shot that ignores Guard
 *   tether_knife     Vagrant     indestructible knife that plants a snare
 *                                field; she can warp to it with no freeze
 *   seismic_vault    ArchStiletto armored anti-air leap that spikes a caught
 *                                airborne enemy (arch_piledrive.qc)
 *   psycho_nova      Juliet      close repulse + instant Stage 3 bank, or, with
 *                                a Full Orb out, turns the orb into a well
 *
 * Numbers the design left open are cvars below; my picks are in the PR.
 */
bool
HeroEX_IsMove(string actionId)
{
	return (actionId == "piercing_magnum" || actionId == "tether_knife"
		|| actionId == "seismic_vault" || actionId == "psycho_nova");
}

#ifdef SERVER

/* ---- Collier: EX Piercing Magnum ---- */
/* sokky 2027-01-01 rework: the Groove button zooms in and opens a window;
 * primary takes the shot, the Groove button again backs out. */
var float autocvar_ex_magnum_window = 3.0f;		/* zoomed window to take the shot */
/* autocvar_ex_magnum_cancelKeep (HeroActions.h): share of a full bar kept when he backs out, 0.25 */
var float autocvar_ex_magnum_timeoutKeep = 0.0f;	/* share kept if the window runs out unfired */
var float autocvar_ex_magnum_zoom = 0.5556f;	/* FOV multiplier: Deadlock's -40 from a 90 FOV */
var float autocvar_ex_magnum_range = 4096.0f;
var float autocvar_ex_magnum_damage = 3.0f;		/* clean hit */
var float autocvar_ex_magnum_guardDamage = 2.0f;	/* through Guard or a parry */
var float autocvar_ex_magnum_recovery = 0.4f;
var float autocvar_ex_magnum_pierce = 4.0f;		/* most players one shot passes through */

/* ---- Vagrant: EX Tether Knife ---- */
var float autocvar_ex_tether_speed = 1100.0f;
var float autocvar_ex_tether_flight = 1.2f;	/* plants in the air if it hasn't landed by then */
var float autocvar_ex_tether_radius = 160.0f;
var float autocvar_ex_tether_time = 4.0f;
var float autocvar_ex_tether_damage = 1.0f;	/* once per enemy per field */

/* ---- Juliet: EX Psycho Nova / Gravity Well ---- */
var float autocvar_ex_nova_radius = 160.0f;
var float autocvar_ex_nova_damage = 1.0f;
var float autocvar_ex_nova_push = 750.0f;
var float autocvar_ex_nova_pushUp = 260.0f;
var float autocvar_ex_well_radius = 200.0f;
var float autocvar_ex_well_time = 1.2f;
var float autocvar_ex_well_pull = 900.0f;	/* units/s^2 toward the centre */
var float autocvar_ex_well_damage = 2.0f;	/* the burst at the end */

var bool autocvar_ex_moves_debug = false;

/* A flat ring of beam segments that marks a field's edge. It sits on the
 * floor under `centre` when there is one close below, so the edge reads
 * against the ground instead of floating at knife or orb height. */
static void
HeroEX_Ring(string effect, entity src, vector centre, float radius)
{
	traceline(centre, centre - [0, 0, 96], MOVE_NOMONSTERS, src);
	if (trace_fraction < 1.0f) centre = trace_endpos + [0, 0, 4];
	float fx = particleeffectnum(effect);
	vector prev = centre + [radius, 0, 0];
	for (int i = 1i; i <= 16i; i++) {
		float a = (float)i * (M_PI * 2.0f / 16.0f);
		vector cur = centre + [cos(a) * radius, sin(a) * radius, 0];
		trailparticles(fx, src, prev, cur);
		prev = cur;
	}
}

/* Opponent of `pl` that the EX moves may touch. */
static bool
HeroEX_Enemy(ncPlayer pl, entity e)
{
	if (!e || e == world || e == pl || !is.Player(e) || wasfreed(e)) return (false);
	ncPlayer opp = (ncPlayer)e;
	if (opp.health <= 0 || opp.classname == "spectator"
	    || opp.IsFakeSpectator() || opp.IsRealSpectator()) return (false);
	if (!PP_Compatible(pl, opp)) return (false);
	ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
	if (rules && rules.IsTeamplay() && opp.team == pl.team && !autocvar_sv_friendlyFire) return (false);
	return (true);
}

static void
HeroEX_Hit(ncPlayer attacker, entity inflictor, ncPlayer victim, float damage,
	string weapon, bool unblockable, vector dir, vector pos)
{
	if (damage <= 0) return;
	ncDict hitDecl = spawn(ncDict);
	hitDecl.AddKey("damage", ftos(damage));
	hitDecl.AddKey("weapon", weapon);
	/* EX hits land even inside the post-hit i-frames, like Double Lasers. */
	hitDecl.AddKey("ignoreHitInvulnerability", "1");
	if (unblockable) hitDecl.AddKey("unblockable", "1");
	victim.Damage(inflictor, attacker, hitDecl, 1.0, dir, pos);
	remove(hitDecl);
}

/* Guard that would stop `attacker`'s hit: up and facing them. */
static bool
HeroEX_GuardFacing(ncPlayer victim, entity attacker)
{
	if (!HeroActions_IsGuardActive(victim)) return (false);
	vector toAtk = attacker.origin - victim.origin;
	toAtk[2] = 0;
	if (vlen(toAtk) <= 1) return (true);
	vector fwd = anglesToForward(victim.v_angle);
	fwd[2] = 0;
	return (normalize(toAtk) * normalize(fwd) >= 0.25);
}

/* Shared gate, the same as Double Lasers' cast start. */
static bool
HeroEX_Ready(ncPlayer pl)
{
	if (!pl || !pl._isPlayer || pl.classname == "spectator" || pl.health <= 0
	    || pl.IsFakeSpectator() || !HeroActions_CanAttack(pl)) return (false);
	if (pl.m_heroGrooveType != HERO_GROOVE_EX || pl.m_exMax <= 0 || pl.m_ex < pl.m_exMax) return (false);
	if (pl.m_exLaserCastEnd > 0 || pl.m_stilettoPunishState != 0i) return (false);	/* STILETTO_PUNISH_NONE */
	return (true);
}

/* ===================== Collier: EX Piercing Magnum ===================== */

static bool
HeroEXMagnum_Fire(ncPlayer pl)
{
	if (pl.m_timeUntilNextAttack > 0 || pl.m_heroMeleeCooldown > 0
	    || pl.GetMovetype() != MOVETYPE_WALK) return (false);
	if (!HeroActions_SpendEX(pl, pl.m_exMax)) return (false);
	/* Grapple out: let go first. */
	Grapple_BreakFromHit(pl);
	pl.m_exCastKind = EX_CAST_MAGNUM;
	pl.m_exLaserSavedMovetype = pl.GetMovetype();
	pl.m_exLaserAim = pl.GetViewAngle();
	pl.m_exLaserCastEnd = time + autocvar_ex_magnum_window;
	/* a primary already held when he zooms doesn't fire: it needs a press */
	pl.m_exMagnumArmed = false;
	pl.viewzoom = autocvar_ex_magnum_zoom;
	pl.m_timeUntilNextAttack = autocvar_ex_magnum_window;
	pl.m_heroActionNextTime = time + 0.2f;
	/* the cut-in plays on the zoom: that's the committed Groove Action */
	HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_PIERCING_MAGNUM);
	pl.StartSoundDef("weapon_ex_double_laser.windup", CHAN_WEAPON, true);
	pl.SendFlags |= PLAYER_HERO_ACTIONS | PLAYER_TIMINGS;
	return (true);
}

bool
HeroEXMagnum_Zoomed(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	return (pl && pl.m_exLaserCastEnd > 0 && pl.m_exCastKind == EX_CAST_MAGNUM);
}

/* Leave the zoom without a shot, keeping this share of a full bar. */
void
HeroEXMagnum_Cancel(entity player, float keep)
{
	ncPlayer pl = (ncPlayer)player;
	if (!HeroEXMagnum_Zoomed(pl)) return;
	pl.m_exLaserCastEnd = 0;
	pl.m_exCastKind = EX_CAST_DOUBLE_LASER;
	pl.viewzoom = 1.0f;
	pl.m_timeUntilNextAttack = 0.15f;
	pl.m_heroActionNextTime = time + 0.25f;
	if (keep > 0 && pl.health > 0)
		pl.m_ex = min(pl.m_exMax, pl.m_ex + pl.m_exMax * keep);
	pl.StopSound(CHAN_WEAPON, true);
	pl.SendFlags |= PLAYER_HERO_ACTIONS | PLAYER_TIMINGS;
}

/* Where the rail will go, for the sight and the shot. */
static vector
HeroEXMagnum_End(ncPlayer pl, vector eye, vector forward)
{
	traceline(eye, eye + forward * autocvar_ex_magnum_range, MOVE_NOMONSTERS, pl);
	return (trace_endpos);
}

/* Whatever interrupts him drops the zoom like backing out (Guard, a stun,
 * a grab, a warp or freeze, the grapple). */
static bool
HeroEXMagnum_Interrupted(ncPlayer pl)
{
	if (pl.m_stilettoPunishState != 0i) return (true);
	if (HeroActions_IsGuardActive(pl) || pl.m_heroGuardHeld) return (true);
	if (ArchCharge_Locked(pl) || pl.m_archSlam != ARCH_SLAM_NONE) return (true);
	if (pl.m_nuclideFlags & (VFL_FROZEN | VFL_WARP_CLING)) return (true);
	if (pl.GetMovetype() != MOVETYPE_WALK) return (true);
	return (false);
}

/* Every server tick of the zoom: the sight follows his aim for everyone. */
void
HeroEXMagnum_CastFrame(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (HeroEXMagnum_Interrupted(pl)) {
		HeroEXMagnum_Cancel(pl, autocvar_ex_magnum_cancelKeep);
		return;
	}
	if (time >= pl.m_exLaserCastEnd) {
		HeroEXMagnum_Cancel(pl, autocvar_ex_magnum_timeoutKeep);
		return;
	}
	pl.m_exLaserAim = pl.GetViewAngle();
	pl.viewzoom = autocvar_ex_magnum_zoom;
	/* his gun stays quiet: primary is the Magnum now */
	pl.m_timeUntilNextAttack = max(pl.m_timeUntilNextAttack, 0.1f);
	vector eye = pl.GetEyePos();
	vector forward = anglesToForward(pl.m_exLaserAim);
	vector end = HeroEXMagnum_End(pl, eye, forward);
	trailparticles(particleeffectnum("ex_moves.magnum_sight"), pl, eye + forward * 16, end);
	/* the dot where it lands tells the target they're the one painted */
	pointparticles(particleeffectnum("ex_moves.magnum_dot"), end - forward * 4, -forward, 1);
}

bool
HeroEXMagnum_Launch(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (!pl || pl.health <= 0 || pl.IsFakeSpectator()) return (false);
	if (!HeroEXMagnum_Zoomed(pl)) return (false);
	pl.m_exLaserCastEnd = 0;
	pl.m_exCastKind = EX_CAST_DOUBLE_LASER;
	pl.viewzoom = 1.0f;
	pl.StopSound(CHAN_WEAPON, true);
	pl.m_exLaserAim = pl.GetViewAngle();

	vector eye = pl.GetEyePos();
	vector forward = anglesToForward(pl.m_exLaserAim);
	vector end = eye + forward * autocvar_ex_magnum_range;
	vector start = eye;
	entity skip = pl;
	int hits = 0i;
	/* Near-hitscan: one trace per thing in the way. Players take the hit and
	 * the rail carries on; shots and other non-world solids are skipped. */
	for (int i = 0i; i < 16i; i++) {
		traceline(start, end, MOVE_NORMAL, skip);
		entity hit = trace_ent;
		vector at = trace_endpos;
		if (trace_fraction >= 1.0f || !hit || hit == world || hit.solid == SOLID_BSP) {
			end = at;
			break;
		}
		if (HeroEX_Enemy(pl, hit) && hits < (int)autocvar_ex_magnum_pierce) {
			ncPlayer victim = (ncPlayer)hit;
			bool guarded = HeroEX_GuardFacing(victim, pl);
			float dmg = guarded ? autocvar_ex_magnum_guardDamage : autocvar_ex_magnum_damage;
			if (autocvar_ex_moves_debug)
				print(sprintf("[ex_magnum] hit %d guarded=%d dmg=%g\n", num_for_edict(victim), guarded, dmg));
			HeroEX_Hit(pl, pl, victim, dmg, "ex_piercing_magnum", true, forward, at);
			hits++;
		}
		skip = hit;
		start = at + forward * 1.0f;
	}
	if (autocvar_ex_moves_debug)
		print(sprintf("[ex_magnum] rail %v -> %v aim %v\n", eye, end, pl.m_exLaserAim));
	/* the smoky tracer from the Deadlock tests (our own textures) */
	trailparticles(particleeffectnum("deadlock.tracer"), pl, eye + forward * 16, end);
	pointparticles(particleeffectnum("ex_moves.magnum_impact"), end, forward * -1, 1);
	string snd = pl.m_activeWeapon ? pl.m_activeWeapon.GetDefString("snd_fire") : "";
	if (STRING_SET(snd)) pl.StartSoundDef(snd, CHAN_WEAPON, true);
	pl.m_timeUntilNextAttack = autocvar_ex_magnum_recovery;
	pl.m_heroActionNextTime = time + autocvar_ex_magnum_recovery;
	pl.SendFlags |= PLAYER_HERO_ACTIONS | PLAYER_TIMINGS;
	return (true);
}

/* From the player's move (before weapons): a fresh primary press while
 * zoomed takes the shot; primary never reaches his gun while zoomed. */
void
HeroEXMagnum_PreMove(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (!HeroEXMagnum_Zoomed(pl)) return;
	if (!(input_buttons & INPUT_PRIMARY)) {
		pl.m_exMagnumArmed = true;
	} else if (pl.m_exMagnumArmed) {
		HeroEXMagnum_Launch(pl);
	}
	input_buttons &= ~INPUT_PRIMARY;
}

/* ===================== Vagrant: EX Tether Knife ===================== */

/* Its own classname, not projectile_*: melee cuts, clashes, reflects and
 * Juliet's nova all skip it (Projectile_Is), and her being hit doesn't
 * despawn it the way it despawns the warpknife. */
class ncEXTetherKnife:ncProjectile
{
	float m_tetherFlightEnd;
	float m_tetherEnd;
	float m_tetherNextFX;
	bool m_tetherPlanted;
	bool m_tetherWarped;
	vector m_tetherNormal;
	nonvirtual void Plant(vector normal);
	nonvirtual void TetherThink(void);
	virtual void Touch(entity target);
};

void
ncEXTetherKnife::Plant(vector normal)
{
	if (m_tetherPlanted) return;
	m_tetherPlanted = true;
	m_tetherNormal = normal;
	m_tetherEnd = time + autocvar_ex_tether_time;
	SetVelocity([0, 0, 0]);
	SetMovetype(MOVETYPE_NONE);
	SetSolid(SOLID_NOT);
	StopSound(CHAN_BODY, true);
	StartSoundDef("weapon_vagrant_knife.wallhit", CHAN_AUTO, true);
	pointparticles(particleeffectnum("ex_moves.tether_plant"), origin, normal, 1);
	if (autocvar_ex_moves_debug) print(sprintf("[ex_tether] planted at %v\n", origin));
}

void
ncEXTetherKnife::Touch(entity target)
{
	if (m_tetherPlanted || target == owner) return;
	/* World or an enemy: either plants it where it is. */
	if (target == world || target.solid == SOLID_BSP) {
		Plant(trace_plane_normal);
	} else if (HeroEX_Enemy((ncPlayer)owner, target)) {
		Plant([0, 0, 1]);
	}
}

void
ncEXTetherKnife::TetherThink(void)
{
	ncPlayer pl = (ncPlayer)owner;
	if (!pl || wasfreed(pl) || pl.health <= 0 || pl.m_exTetherKnife != this) {
		Destroy();
		return;
	}
	if (!m_tetherPlanted) {
		if (time >= m_tetherFlightEnd) Plant([0, 0, 1]);
	} else if (time >= m_tetherEnd) {
		pl.m_exTetherKnife = __NULL__;
		Destroy();
		return;
	} else if (time >= m_tetherNextFX) {
		m_tetherNextFX = time + 0.25f;
		pointparticles(particleeffectnum("ex_moves.tether_field"), origin, [0, 0, 1], 1);
		HeroEX_Ring("ex_moves.tether_ring", this, origin, autocvar_ex_tether_radius);
	}
	ScheduleThink(TetherThink, 0.05f);
}

static bool
HeroEXTether_Fire(ncPlayer pl)
{
	if (pl.m_exTetherKnife && !wasfreed(pl.m_exTetherKnife)) return (false);
	if (EntityDef_IDFromName("projectile_ex_tether_knife") < 0) return (false);
	ncEXTetherKnife knife = spawn(ncEXTetherKnife);
	if (!knife) return (false);
	if (!HeroActions_SpendEX(pl, pl.m_exMax)) { knife.Destroy(); return (false); }
	knife.owner = pl;
	PP_Inherit(knife, pl);
	knife.SetWeaponOwner(pl.m_activeWeapon);
	EntityDef_SwitchClass(knife, "projectile_ex_tether_knife");
	vector eye = pl.GetEyePos();
	makevectors(pl.GetViewAngle());
	knife.Launch(eye + v_forward * 8, pl.GetViewAngle(), 0, 1, 1);
	knife.SetVelocity(v_forward * autocvar_ex_tether_speed);
	knife.classname = "ex_tether_knife";
	knife.m_tetherFlightEnd = time + autocvar_ex_tether_flight;
	knife.ScheduleThink(ncEXTetherKnife::TetherThink, 0.05f);
	pl.m_exTetherKnife = knife;
	pl.Event_FireWeapon();
	pl.StartSoundDef("weapon_vagrant_knife.throw", CHAN_WEAPON, true);
	pl.m_heroActionNextTime = time + 0.35f;
	HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_TETHER_KNIFE);
	return (true);
}

/* Tool press with a planted tether out: warp to it. No long-warp freeze and
 * no warp cooldown; the field stays up. One warp per knife. */
bool
HeroEXTether_Warp(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	ncEXTetherKnife knife = (ncEXTetherKnife)pl.m_exTetherKnife;
	if (!knife || wasfreed(knife) || !knife.m_tetherPlanted || knife.m_tetherWarped) return (false);
	vector normal = knife.m_tetherNormal;
	if (vlen(normal) < 0.5f) normal = [0, 0, 1];
	vector tries[4];
	tries[0] = knife.origin + normal * 24.0f;
	tries[1] = knife.origin + normal * 40.0f;
	tries[2] = knife.origin + [0, 0, 40];
	tries[3] = knife.origin + [0, 0, 72];
	for (int i = 0i; i < 4i; i++) {
		tracebox(tries[i], pl.mins, pl.maxs, tries[i], MOVE_NORMAL, pl);
		if (trace_startsolid || trace_allsolid) continue;
		HeroActions_WarpknifeGhost(pl, tries[i]);
		setorigin(pl, tries[i]);
		pl.flags &= ~FL_ONGROUND;
		pl.SetVelocity([0, 0, 0]);
		pl.SetAngles(pl.v_angle);
		Stiletto_Combat_MarkTool(pl);
		knife.m_tetherWarped = true;
		pl.SendFlags |= PLAYER_VELOCITY | PLAYER_FLAGS;
		if (autocvar_ex_moves_debug) print(sprintf("[ex_tether] warp to %v\n", tries[i]));
		return (true);
	}
	return (false);
}

/* ===================== Juliet: EX Psycho Nova / Gravity Well ===================== */

class ncEXGravityWell:ncIO
{
	float m_wellEnd;
	float m_wellLast;
	float m_wellNextFX;
	nonvirtual void WellThink(void);
};

void
ncEXGravityWell::WellThink(void)
{
	ncPlayer pl = (ncPlayer)owner;
	float dt = max(0.0f, time - m_wellLast);
	m_wellLast = time;
	bool ownerGone = (!pl || wasfreed(pl) || pl.health <= 0);
	if (ownerGone) {
		Destroy();
		return;
	}
	if (time >= m_wellEnd) {
		/* the burst */
		for (entity e = world; (e = next.Player(e));) {
			if (!HeroEX_Enemy(pl, e)) continue;
			ncPlayer victim = (ncPlayer)e;
			if (vlen(victim.WorldSpaceCenter() - origin) > autocvar_ex_well_radius) continue;
			HeroEX_Hit(pl, pl, victim, autocvar_ex_well_damage, "ex_gravity_well", false,
				normalize(victim.WorldSpaceCenter() - origin), victim.WorldSpaceCenter());
		}
		pointparticles(particleeffectnum("ex_moves.well_burst"), origin, [0, 0, 1], 1);
		sound(this, CHAN_AUTO, "weapons/r_exp3.wav", 1.0f, ATTN_NORM);
		Destroy();
		return;
	}
	for (entity e = world; (e = next.Player(e));) {
		if (!HeroEX_Enemy(pl, e)) continue;
		ncPlayer victim = (ncPlayer)e;
		vector toCentre = origin - victim.WorldSpaceCenter();
		float dist = vlen(toCentre);
		if (dist > autocvar_ex_well_radius || dist < 8) continue;
		victim.velocity += normalize(toCentre) * autocvar_ex_well_pull * dt;
		victim.SendFlags |= PLAYER_VELOCITY;
	}
	if (time >= m_wellNextFX) {
		m_wellNextFX = time + 0.2f;
		pointparticles(particleeffectnum("ex_moves.well_field"), origin, [0, 0, 1], 1);
		pointparticles(particleeffectnum("ex_moves.well_core"), origin, [0, 0, 1], 1);
		HeroEX_Ring("ex_moves.well_ring", this, origin, autocvar_ex_well_radius);
	}
	ScheduleThink(WellThink, 0.05f);
}

static entity
HeroEXNova_FullOrb(ncPlayer pl)
{
	entity best = __NULL__;
	for (entity shot = world; (shot = find(shot, ::classname, "projectile_juliet_full"));) {
		if (shot.owner != pl || shot.removed || wasfreed(shot)) continue;
		/* the newest one: it's the one she's been placing */
		if (!best || shot.spawnflags >= best.spawnflags) best = shot;
	}
	return (best);
}

static void
HeroEXNova_Well(ncPlayer pl, ncProjectile orb)
{
	ncEXGravityWell well = spawn(ncEXGravityWell);
	well.owner = pl;
	well.classname = "ex_gravity_well";
	setorigin(well, orb.origin);
	well.m_wellEnd = time + autocvar_ex_well_time;
	well.m_wellLast = time;
	well.ScheduleThink(ncEXGravityWell::WellThink, 0.05f);
	orb.Destroy();
	pointparticles(particleeffectnum("ex_moves.well_field"), well.origin, [0, 0, 1], 1);
	HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_GRAVITY_WELL);
	if (autocvar_ex_moves_debug) print(sprintf("[ex_nova] gravity well at %v\n", well.origin));
}

static void
HeroEXNova_Repulse(ncPlayer pl)
{
	vector centre = pl.WorldSpaceCenter();
	float r = autocvar_ex_nova_radius;
	for (entity e = world; (e = next.Player(e));) {
		if (!HeroEX_Enemy(pl, e)) continue;
		ncPlayer victim = (ncPlayer)e;
		vector away = victim.WorldSpaceCenter() - centre;
		if (vlen(away) > r) continue;
		away[2] = 0;
		if (vlen(away) < 1) away = anglesToForward([0, pl.v_angle[1], 0]);
		away = normalize(away);
		HeroEX_Hit(pl, pl, victim, autocvar_ex_nova_damage, "ex_psycho_nova", false, away, victim.WorldSpaceCenter());
		if (!is.Alive(victim)) continue;
		/* The push goes through Guard: it's a shove, not the hit. */
		victim.velocity = away * autocvar_ex_nova_push + [0, 0, autocvar_ex_nova_pushUp];
		victim.RemoveFlags(FL_ONGROUND);
		victim.m_stilettoAirStallTime = 0.0f;
		victim.m_stilettoDashAddVel = g_vec_null;
		victim.SendFlags |= PLAYER_VELOCITY | PLAYER_FLAGS | PLAYER_STILETTO;
	}
	/* enemy shots in the wave are gone; her own stay */
	for (entity e = findradius(centre, r); e; e = e.chain) {
		if (!Projectile_Is(e) || e.owner == pl) continue;
		if (is.Player(e.owner) && !HeroEX_Enemy(pl, e.owner)) continue;
		ncProjectile shot = (ncProjectile)e;
		if (shot.m_warpAttachedPlayer) continue;
		shot.Destroy();
	}
	pointparticles(particleeffectnum("ex_moves.nova_wave"), centre, [0, 0, 1], 1);
	pointparticles(particleeffectnum("ex_moves.nova_flash"), centre, [0, 0, 1], 1);
	HeroEX_Ring("ex_moves.nova_ring", pl, centre, r);
	/* Stage 3 banked: Psycho Blade on melee, Full Orb on the tool reload. */
	pl.m_julietStoredCharge = 1.0f;
	pl.SendFlags |= PLAYER_STILETTO | PLAYER_HERO_ACTIONS;
	HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_PSYCHO_NOVA);
}

static bool
HeroEXNova_Fire(ncPlayer pl)
{
	entity orb = HeroEXNova_FullOrb(pl);
	if (!HeroActions_SpendEX(pl, pl.m_exMax)) return (false);
	if (orb) {
		HeroEXNova_Well(pl, (ncProjectile)orb);
	} else {
		HeroEXNova_Repulse(pl);
	}
	pl.StartSoundDef("weapon_juliet.charge_fire", CHAN_AUTO, true);
	pl.m_heroActionNextTime = time + 0.35f;
	return (true);
}

/* ===================== Shared ===================== */

bool
HeroEX_Fire(entity player, string actionId)
{
	ncPlayer pl = (ncPlayer)player;
	if (!HeroEX_Ready(pl)) return (false);
	bool ok = false;
	if (actionId == "piercing_magnum") {
		ok = HeroEXMagnum_Fire(pl);
	} else if (actionId == "tether_knife") {
		ok = HeroEXTether_Fire(pl);
	} else if (actionId == "seismic_vault") {
		if (ArchVault_Start(pl)) {
			HeroActions_SpendEX(pl, pl.m_exMax);
			pl.m_heroActionNextTime = time + 0.35f;
			HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_SEISMIC_VAULT);
			ok = true;
		}
	} else if (actionId == "psycho_nova") {
		ok = HeroEXNova_Fire(pl);
	}
	if (autocvar_ex_moves_debug)
		print(sprintf("[ex_moves] %s player=%d ok=%d\n", actionId, num_for_edict(pl), ok));
	return (ok);
}

void
HeroEX_Reset(entity player)
{
	if (!player) return;
	ncPlayer pl = (ncPlayer)player;
	if (pl.m_exTetherKnife && !wasfreed(pl.m_exTetherKnife)) {
		((ncProjectile)pl.m_exTetherKnife).Destroy();
	}
	pl.m_exTetherKnife = __NULL__;
	pl.m_exCastKind = EX_CAST_DOUBLE_LASER;
	pl.m_stilettoSnareInside = 0.0f;
}

/* Each movement frame of every player: inside a planted tether field or a
 * gravity well of an enemy? Sets the networked snare the pmove reads. The
 * tether's 1 damage lands once per field. */
void
HeroEX_UpdateSnare(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	float inside = 0.0f;
	if (pl.health > 0 && !pl.IsFakeSpectator()) {
		vector centre = pl.WorldSpaceCenter();
		for (entity e = world; (e = find(e, ::classname, "ex_tether_knife"));) {
			ncEXTetherKnife knife = (ncEXTetherKnife)e;
			if (!knife.m_tetherPlanted || !HeroEX_Enemy((ncPlayer)knife.owner, pl)) continue;
			if (vlen(centre - knife.origin) > autocvar_ex_tether_radius) continue;
			inside = 1.0f;
			if (pl.m_exSnareHitBy != knife) {
				pl.m_exSnareHitBy = knife;
				HeroEX_Hit((ncPlayer)knife.owner, knife, pl, autocvar_ex_tether_damage,
					"ex_tether_knife", false, normalize(centre - knife.origin), centre);
			}
		}
		for (entity e = world; (e = find(e, ::classname, "ex_gravity_well"));) {
			if (!HeroEX_Enemy((ncPlayer)e.owner, pl)) continue;
			if (vlen(centre - e.origin) > autocvar_ex_well_radius) continue;
			inside = 1.0f;
		}
	}
	if (inside != pl.m_stilettoSnareInside) {
		pl.m_stilettoSnareInside = inside;
		if (inside > 0) {
			/* grounded: an air stall or dash in progress ends */
			pl.m_stilettoAirStallTime = 0.0f;
			pl.m_stilettoDashAddVel = g_vec_null;
		}
		pl.SendFlags |= PLAYER_STILETTO;
	}
}

void
HeroEX_Init(void)
{
	precache.Sound("weapon_ex_double_laser.windup");
	precache.Sound("weapon_vagrant_knife.throw");
	precache.Sound("weapon_vagrant_knife.wallhit");
	precache.Sound("weapon_juliet.charge_fire");
	precache_sound("weapons/r_exp3.wav");
	particleeffectnum("ex_moves.magnum_sight");
	particleeffectnum("deadlock.tracer");
	particleeffectnum("ex_moves.magnum_impact");
	particleeffectnum("ex_moves.tether_plant");
	particleeffectnum("ex_moves.tether_field");
	particleeffectnum("ex_moves.tether_ring");
	particleeffectnum("ex_moves.magnum_dot");
	particleeffectnum("ex_moves.nova_flash");
	particleeffectnum("ex_moves.nova_ring");
	particleeffectnum("ex_moves.well_core");
	particleeffectnum("ex_moves.well_ring");
	precache.Sound("weapon_vagrant_knife.flyloop");
	particleeffectnum("ex_moves.nova_wave");
	particleeffectnum("ex_moves.well_field");
	particleeffectnum("ex_moves.well_burst");
}
#endif
