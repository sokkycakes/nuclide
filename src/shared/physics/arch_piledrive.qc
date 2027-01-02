/*
 * Archstiletto boss piledrive: a lunge that runs into an opponent grabs them.
 * The boss hops, plunges straight down carrying the victim, and on landing
 * kills the grabbed player outright (through Guard, armor and i-frames) and
 * blasts every other nearby player away.
 *
 * The phase lives in ncPlayer.m_archSlam (networked, owner-predicted) so the
 * hop and plunge predict on the boss's client. Grab detection, the carry and
 * the kill are server-only. Fields live on ncPlayer (Player.h) -- do NOT use
 * global .float here; that shifts entity field indices between progs.
 */

static bool
ArchSlam_IsBoss(ncPlayer pl)
{
	return (pl.GetDefFloat("stiletto_arch_boss") > 0.0f);
}

#ifdef SERVER
static bool
ArchSlam_ValidVictim(ncPlayer boss, entity hit)
{
	ncSurfacePropEntity sp;
	ncPlayer victim;

	if (!hit || hit == world || hit == boss) {
		return (false);
	}

	/* Brush ents are not SurfacePropEntity; only players can be grabbed. */
	if (!is.Player(hit)) {
		return (false);
	}

	victim = (ncPlayer)hit;
	if (victim.team == TEAM_SPECTATOR || victim.team == TEAM_UNASSIGNED) {
		return (false);
	}

	sp = (ncSurfacePropEntity)hit;
	if (!sp.IsVulnerable() || !sp.IsAlive()) {
		return (false);
	}

	return (true);
}

/* Hold the victim just ahead of the boss. They are non-solid for the hold,
 * so neither hull can start inside the other and the plunge never lands on
 * them. Their own pmove is frozen; copying velocity keeps them from sagging
 * between the boss's move frames. */
static void
ArchSlam_Carry(ncPlayer boss, ncPlayer victim)
{
	vector pos;

	makevectors([0, boss.v_angle[1], 0]);
	pos = boss.origin + v_forward * ARCH_SLAM_CARRY_FORWARD;
	pos[2] += ARCH_SLAM_CARRY_UP;
	victim.solid = SOLID_NOT;
	setorigin(victim, pos);
	victim.velocity = boss.velocity;
	victim.RemoveFlags(FL_ONGROUND);
}

/* A released player must not stand inside the boss, a wall or a corpse.
 * Try the hold position, then spots around the boss, then above it. */
void
ArchSlam_FreeSpot(ncPlayer boss, ncPlayer victim)
{
	vector candidates[6];
	vector base = boss.origin;

	makevectors([0, boss.v_angle[1], 0]);
	candidates[0] = victim.origin;
	candidates[1] = base + v_forward * 48;
	candidates[2] = base - v_forward * 48;
	candidates[3] = base + v_right * 48;
	candidates[4] = base - v_right * 48;
	candidates[5] = base + [0, 0, 80];

	for (int i = 0; i < 6; i++) {
		tracebox(candidates[i], victim.mins, victim.maxs, candidates[i], MOVE_NORMAL, victim);
		if (!trace_startsolid && !trace_allsolid) {
			setorigin(victim, candidates[i]);
			return;
		}
	}
	setorigin(victim, candidates[5]);
}

static void
ArchSlam_Grab(ncPlayer boss, ncPlayer victim)
{
	boss.m_archSlam = ARCH_SLAM_RISE;
	boss.m_archSlamVictim = victim;
	boss.m_archSlamStart = time;
	boss.velocity = [0, 0, ARCH_SLAM_HOP_SPEED];
	boss.RemoveFlags(FL_ONGROUND);
	boss.SendFlags |= PLAYER_STILETTO;

	victim.AddVFlags(VFL_FROZEN);
	victim.m_stilettoAirStallTime = 0.0f;
	victim.m_stilettoDashAddVel = g_vec_null;
	ArchSlam_Carry(boss, victim);

	boss.StartSoundDef("Player.ArchGrab", CHAN_AUTO, true);
}

/** Let go without landing: boss or victim died, left, or the hold timed out. */
void
ArchSlam_Release(entity e)
{
	ncPlayer boss = (ncPlayer)e;
	ncPlayer victim;

	if (!boss) {
		return;
	}

	victim = (ncPlayer)boss.m_archSlamVictim;
	if (victim && !wasfreed(victim)) {
		victim.RemoveVFlags(VFL_FROZEN);
		if (!victim.HasVFlags(VFL_FAKESPEC)) {
			victim.solid = SOLID_SLIDEBOX;
		}
		victim.velocity = g_vec_null;
		if (is.Alive(victim)) {
			ArchSlam_FreeSpot(boss, victim);
		}
	}
	boss.m_archSlamVictim = __NULL__;

	if (boss.m_archSlam != ARCH_SLAM_NONE) {
		boss.m_archSlam = ARCH_SLAM_NONE;
		boss.SendFlags |= PLAYER_STILETTO;
	}
}

/* Knock every other player near the impact outward and up. Pure knockback:
 * no HP damage, so it never trips i-frames or tool punish on its own. */
static void
ArchSlam_Shockwave(ncPlayer boss, ncPlayer victim, vector impact)
{
	for (entity e = world; (e = nextent(e));) {
		ncPlayer nearby;
		vector toOther;
		float dist;
		float falloff;

		if (!is.Player(e) || e == boss || e == victim) {
			continue;
		}

		nearby = (ncPlayer)e;
		if (!is.Alive(nearby) || nearby.team == TEAM_SPECTATOR) {
			continue;
		}

		toOther = nearby.WorldSpaceCenter() - impact;
		dist = vlen(toOther);
		if (dist > ARCH_SLAM_RADIUS) {
			continue;
		}
		if (!nearby.CanBeDamaged(impact, nearby.WorldSpaceCenter())) {
			continue;
		}

		toOther[2] = 0;
		if (vlen(toOther) < 1.0f) {
			makevectors([0, nearby.v_angle[1], 0]);
			toOther = v_forward * -1;
		}
		toOther = normalize(toOther);

		/* Full force at the centre, 40% at the edge. */
		falloff = 1.0f - (dist / ARCH_SLAM_RADIUS) * 0.6f;
		nearby.velocity = toOther * ARCH_SLAM_KNOCKBACK * falloff;
		nearby.velocity[2] = ARCH_SLAM_KNOCKBACK_UP * falloff;
		nearby.RemoveFlags(FL_ONGROUND);
		nearby.m_stilettoAirStallTime = 0.0f;
		nearby.m_stilettoDashAddVel = g_vec_null;
	}
}

/* EX Seismic Vault landing: 2 damage that Guard can't stop (he caught
 * them in the air; grabs beat Guard), then a short floor stun. */
static void
ArchVault_Land(ncPlayer arch)
{
	ncPlayer victim = (ncPlayer)arch.m_archSlamVictim;
	vector impact = arch.origin;

	impact[2] += arch.mins[2];
	ArchSlam_Release(arch);
	Stiletto_Lunge_Clear(arch);
	arch.StartSoundDef("Player.ArchPiledrive", CHAN_AUTO, true);
	pointparticles(particleeffectnum("ex_moves.vault_slam"), impact, [0, 0, 1], 1);
	pointparticles(particleeffectnum("ex_moves.vault_shock"), impact + [0, 0, 8], [0, 0, 1], 1);
	if (!victim || wasfreed(victim) || !is.Alive(victim)) {
		return;
	}

	ncDict damageDecl = spawn(ncDict);
	damageDecl.AddKey("damage", itos(ARCH_VAULT_DAMAGE));
	damageDecl.AddKey("unblockable", "1");
	damageDecl.AddKey("ignoreHitInvulnerability", "1");
	damageDecl.AddKey("weapon", "ex_seismic_vault");
	victim.Damage(arch, arch, damageDecl, 1.0, [0, 0, -1], impact);
	remove(damageDecl);

	if (is.Alive(victim) && victim.m_stilettoPunishState == STILETTO_PUNISH_NONE
	    && !Stiletto_Combat_IsArenaBoss(victim) && !victim.GetDefFloat("stiletto_arch_boss")) {
		victim.m_stilettoPunishState = STILETTO_PUNISH_VAULTSLAM;
		victim.m_stilettoPunishTime = 0.0f;
		victim.velocity = [0, 0, -STILETTO_PUNISH_FALL_SPEED];
		victim.RemoveFlags(FL_ONGROUND);
		victim.SendFlags |= PLAYER_VELOCITY | PLAYER_FLAGS | PLAYER_STILETTO | PLAYER_HERO_ACTIONS;
	}
}

/* An enemy in the air whose hull is within ARCH_VAULT_REACH of his. */
static bool
ArchVault_Catchable(ncPlayer arch, ncPlayer opp)
{
	if (opp == arch || !is.Alive(opp) || opp.classname == "spectator"
	    || opp.IsFakeSpectator() || opp.IsRealSpectator()) return (false);
	if (opp.flags & FL_ONGROUND) return (false);
	if (opp.m_archSlam != ARCH_SLAM_NONE || opp.m_archMove == ARCHMOVE_GRABBED
	    || ArchGrab_EscapeLocked(opp)) return (false);
	if (!opp.IsVulnerable() || !PP_Compatible(arch, opp)) return (false);
	ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
	if (rules && rules.IsTeamplay() && opp.team == arch.team) return (false);
	for (int i = 0; i < 3; i++) {
		if (opp.absmin[i] > arch.absmax[i] + ARCH_VAULT_REACH) return (false);
		if (opp.absmax[i] < arch.absmin[i] - ARCH_VAULT_REACH) return (false);
	}
	return (true);
}

/* Rising: catch the first airborne enemy in reach and spike them down. */
static void
ArchVault_Probe(ncPlayer arch)
{
	if (time - arch.m_archSlamStart > ARCH_SLAM_TIMEOUT) {
		arch.m_archSlam = ARCH_SLAM_NONE;
		arch.SendFlags |= PLAYER_STILETTO;
		return;
	}
	for (entity e = world; (e = next.Player(e));) {
		ncPlayer opp = (ncPlayer)e;
		if (!ArchVault_Catchable(arch, opp)) continue;
		/* The boss's grab: seize them, a short hop while he holds them up
		 * (the beat before the dunk), then the dive at the apex. */
		ArchSlam_Grab(arch, opp);
		arch.velocity = [0, 0, ARCH_VAULT_HOLD_HOP];
		arch.SendFlags |= PLAYER_VELOCITY;
		/* A held opponent can't fire, guard or use a tool mid-slam. */
		Grapple_BreakFromHit(opp);
		HeroActions_WarpknifeClear(opp);
		HeroActions_ClearGuard(opp);
		opp.RemoveVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING);
		Stiletto_WallMoves_Clear(opp);
		return;
	}
}


#ifdef SERVER
/* ---- Vault cleave follow-up (server) ---- */
var float autocvar_ex_cleave_spin = 0.25f;		/* ball spin before the drop */
var float autocvar_ex_cleave_damage = 2.0f;		/* blade on the way down, and the landing */
var float autocvar_ex_cleave_reach = 72.0f;		/* blade box ahead of his hull */
var float autocvar_ex_cleave_landRadius = 110.0f;	/* landing hit around the impact */
var float autocvar_ex_cleave_recovery = 0.5f;	/* no attacks or guard after landing */
.float m_archCleaveHitStamp;	/* on the victim: which cleave already hit them */

static void
ArchCleave_Hit(ncPlayer arch, ncPlayer opp, vector dir, vector at)
{
	if (opp.m_archCleaveHitStamp == arch.m_archSlamStart) return;
	opp.m_archCleaveHitStamp = arch.m_archSlamStart;
	ncDict hitDecl = spawn(ncDict);
	hitDecl.AddKey("damage", ftos(autocvar_ex_cleave_damage));
	/* an ordinary axe hit: Guard and parries stop it */
	hitDecl.AddKey("weapon", "ex_seismic_cleave");
	opp.Damage(arch, arch, hitDecl, 1.0, dir, at);
	remove(hitDecl);
}

static bool
ArchCleave_Target(ncPlayer arch, entity e)
{
	if (!is.Player(e) || e == arch || !is.Alive(e)) return (false);
	ncPlayer opp = (ncPlayer)e;
	if (opp.classname == "spectator" || opp.IsFakeSpectator() || opp.IsRealSpectator()) return (false);
	if (!opp.IsVulnerable() || !PP_Compatible(arch, opp)) return (false);
	ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
	if (rules && rules.IsTeamplay() && opp.team == arch.team) return (false);
	return (true);
}

static void
ArchCleave_Land(ncPlayer arch)
{
	vector impact = arch.origin;
	impact[2] += arch.mins[2];
	for (entity e = world; (e = next.Player(e));) {
		if (!ArchCleave_Target(arch, e)) continue;
		ncPlayer opp = (ncPlayer)e;
		vector d = opp.origin - impact;
		if (vlen([d[0], d[1], 0]) > autocvar_ex_cleave_landRadius || fabs(d[2]) > 72) continue;
		ArchCleave_Hit(arch, opp, normalize([d[0], d[1], 0]), opp.origin);
	}
	arch.StartSoundDef("Player.ArchPiledrive", CHAN_AUTO, true);
	pointparticles(particleeffectnum("ex_moves.vault_slam"), impact, [0, 0, 1], 1);
	pointparticles(particleeffectnum("ex_moves.vault_shock"), impact + [0, 0, 8], [0, 0, 1], 1);
	arch.m_archSlam = ARCH_SLAM_NONE;
	arch.m_timeUntilNextAttack = max(arch.m_timeUntilNextAttack, autocvar_ex_cleave_recovery);
	arch.m_heroActionNextTime = max(arch.m_heroActionNextTime, time + autocvar_ex_cleave_recovery);
	arch.m_archCleaveRecoverEnd = time + autocvar_ex_cleave_recovery;
	arch.SendFlags |= PLAYER_STILETTO | PLAYER_HERO_ACTIONS;
}

/* Spin, then the drop: the blade box in front of him hits on the way down. */
void
ArchCleave_Frame(entity e)
{
	ncPlayer arch = (ncPlayer)e;
	if (!is.Alive(arch) || time - arch.m_archSlamStart > ARCH_SLAM_TIMEOUT) {
		arch.m_archSlam = ARCH_SLAM_NONE;
		arch.SendFlags |= PLAYER_STILETTO;
		return;
	}
	if (arch.m_archSlam == ARCH_SLAM_CLEAVE_SPIN) {
		if (time - arch.m_archSlamStart < autocvar_ex_cleave_spin) return;
		arch.m_archSlam = ARCH_SLAM_CLEAVE_DROP;
		arch.velocity = [0, 0, -ARCH_CLEAVE_DROP_SPEED];
		arch.SendFlags |= PLAYER_STILETTO | PLAYER_VELOCITY;
		return;
	}
	makevectors([0, arch.v_angle[1], 0]);
	vector fwd = v_forward;
	vector boxMin = arch.absmin - [16, 16, 0];
	vector boxMax = arch.absmax + [16, 16, 0];
	vector ahead = fwd * autocvar_ex_cleave_reach;
	for (int i = 0; i < 2; i++) {
		if (ahead[i] > 0) boxMax[i] += ahead[i]; else boxMin[i] += ahead[i];
	}
	for (entity o = world; (o = next.Player(o));) {
		if (!ArchCleave_Target(arch, o)) continue;
		ncPlayer opp = (ncPlayer)o;
		if (opp.absmax[0] < boxMin[0] || opp.absmin[0] > boxMax[0]) continue;
		if (opp.absmax[1] < boxMin[1] || opp.absmin[1] > boxMax[1]) continue;
		if (opp.absmax[2] < boxMin[2] - 24 || opp.absmin[2] > boxMax[2]) continue;
		ArchCleave_Hit(arch, opp, [0, 0, -1], opp.WorldSpaceCenter());
	}
	if (arch.flags & FL_ONGROUND) ArchCleave_Land(arch);
}
#endif

static void
ArchSlam_Land(ncPlayer boss)
{
	ncPlayer victim = (ncPlayer)boss.m_archSlamVictim;
	ncDict damageDecl;
	float dmg;
	vector impact = boss.origin;

	impact[2] += boss.mins[2];

	/* Drop the hold first so the death path sees an ordinary player. */
	ArchSlam_Release(boss);
	Stiletto_Lunge_Clear(boss);

	ArchSlam_Shockwave(boss, victim, impact);

	if (victim && !wasfreed(victim) && is.Alive(victim)) {
		/* Lethal via Damage() so rules, obituary and stats all run. Damage()
		 * rounds, so overshoot by one: fractional HP must not survive.
		 * noGod bypasses i-frames, noArmor the armor pool, unblockable Guard. */
		dmg = ceil(victim.GetHealth()) + 1.0f;
		damageDecl = spawn(ncDict);
		damageDecl.AddKey("damage", itos((int)dmg));
		damageDecl.AddKey("noArmor", "1");
		damageDecl.AddKey("noGod", "1");
		damageDecl.AddKey("unblockable", "1");
		damageDecl.AddKey("weapon", "arch_piledrive");
		victim.Damage(boss, boss, damageDecl, 1.0, [0, 0, -1], impact);
		remove(damageDecl);
	}

	boss.StartSoundDef("Player.ArchPiledrive", CHAN_AUTO, true);
	pointparticles(particleeffectnum("fx_explosion.main"), impact, [0, 0, 1], 1);
}
#endif

/** Touch-path entry from PMoveCustom_DoTouch: the lunging boss ran into something. */
void
ArchSlam_OnTouch(entity mover, entity hitEnt)
{
#ifdef SERVER
	ncPlayer pl;

	if (!is.Player(mover)) {
		return;
	}

	pl = (ncPlayer)mover;
	if (!is.Alive(pl) || pl.m_archSlam != ARCH_SLAM_NONE || !pl.m_stilettoLungeFlight) {
		return;
	}
	if (!ArchSlam_IsBoss(pl)) {
		return;
	}
	if (!ArchSlam_ValidVictim(pl, hitEnt)) {
		return;
	}

	ArchSlam_Grab(pl, (ncPlayer)hitEnt);
#endif
}

/** Shared, before physics: no air control while holding someone. The hop
 * turns into the plunge at its apex; the plunge speed is forced every frame. */
void
ArchSlam_PreMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (pl.m_archSlam == ARCH_SLAM_NONE) {
		return;
	}

	/* EX vault: a committed arc, no steering. The apex without a catch
	 * ends it and he falls normally; a catch (server) starts the plunge. */
	if (pl.m_archSlam == ARCH_SLAM_VAULT) {
		input_movevalues = [0, 0, 0];
		pl.m_stilettoAirStallTime = 0.0f;
		pl.m_stilettoDashAddVel = g_vec_null;
		/* Primary near the top: the cleave follow-up. */
		if ((input_buttons & INPUT_PRIMARY) && pl.velocity[2] <= ARCH_CLEAVE_WINDOW_SPEED) {
			pl.m_archSlam = ARCH_SLAM_CLEAVE_SPIN;
			pl.m_archSlamStart = time;
			pl.velocity = [0, 0, 0];
		} else if (pl.velocity[2] <= 0.0f) {
			pl.m_archSlam = ARCH_SLAM_NONE;
		}
		input_buttons &= ~(INPUT_JUMP | INPUT_CROUCH | INPUT_PRIMARY | INPUT_SECONDARY);
		return;
	}

	/* Cleave: hang in the ball spin (the server ends it), then drop. */
	if (pl.m_archSlam == ARCH_SLAM_CLEAVE_SPIN || pl.m_archSlam == ARCH_SLAM_CLEAVE_DROP) {
		input_movevalues = [0, 0, 0];
		input_buttons &= ~(INPUT_JUMP | INPUT_CROUCH | INPUT_PRIMARY | INPUT_SECONDARY);
		pl.m_stilettoAirStallTime = 0.0f;
		pl.m_stilettoDashAddVel = g_vec_null;
		pl.velocity = (pl.m_archSlam == ARCH_SLAM_CLEAVE_SPIN)
		    ? [0, 0, 0] : [0, 0, -ARCH_CLEAVE_DROP_SPEED];
		return;
	}

	input_movevalues = [0, 0, 0];
	input_buttons &= ~(INPUT_JUMP | INPUT_CROUCH);
	pl.m_stilettoLungeFlight = 1;
	pl.m_stilettoLungeLaunch = 0;
	pl.m_stilettoAirStallTime = 0.0f;
	pl.m_stilettoDashAddVel = g_vec_null;

	if (pl.m_archSlam == ARCH_SLAM_RISE) {
		pl.velocity[0] = 0;
		pl.velocity[1] = 0;
		if (pl.velocity[2] > 0.0f) {
			return;
		}
		pl.m_archSlam = ARCH_SLAM_PLUNGE;
	}

	if (!ArchSlam_IsBoss(pl)) {
		/* Vault dunk: dive down and forward with them, Flame Choke style */
		makevectors([0, pl.v_angle[1], 0]);
		pl.velocity = v_forward * ARCH_VAULT_DIVE_FORWARD + [0, 0, -ARCH_VAULT_DIVE_DOWN];
		return;
	}
	pl.velocity = [0, 0, -ARCH_SLAM_PLUNGE_SPEED];
}

/** Shared, after physics (server-only inside): grab probe while lunging,
 * then carry the victim, land the piledrive, or let go on a timeout. */
void
ArchSlam_PostMove(entity e)
{
#ifdef SERVER
	ncPlayer pl = (ncPlayer)e;
	ncPlayer victim;
	vector probeEnd;

	if (!is.Player(pl)) {
		return;
	}

	if (pl.m_archSlam == ARCH_SLAM_VAULT) {
		if (!is.Alive(pl)) ArchSlam_Release(pl);
		else ArchVault_Probe(pl);
		return;
	}

	if (pl.m_archSlam == ARCH_SLAM_CLEAVE_SPIN || pl.m_archSlam == ARCH_SLAM_CLEAVE_DROP) {
		ArchCleave_Frame(pl);
		return;
	}

	if (pl.m_archSlam == ARCH_SLAM_NONE) {
		/* Short probe along the flight path: the touch path can miss a
		 * glancing contact, and this forgives stopping just short. */
		if (!is.Alive(pl) || !pl.m_stilettoLungeFlight || !ArchSlam_IsBoss(pl)) {
			return;
		}
		if (vlen(pl.velocity) < 1.0f) {
			return;
		}
		probeEnd = pl.origin + normalize(pl.velocity) * ARCH_SLAM_PROBE;
		tracebox(pl.origin, pl.mins, pl.maxs, probeEnd, MOVE_NORMAL, pl);
		if (trace_fraction < 1.0f && ArchSlam_ValidVictim(pl, trace_ent)) {
			ArchSlam_Grab(pl, (ncPlayer)trace_ent);
		}
		return;
	}

	victim = (ncPlayer)pl.m_archSlamVictim;
	if (!is.Alive(pl) || !victim || wasfreed(victim) || !is.Alive(victim)
	    || victim.team == TEAM_SPECTATOR
	    || time - pl.m_archSlamStart > ARCH_SLAM_TIMEOUT) {
		ArchSlam_Release(pl);
		Stiletto_Lunge_Clear(pl);
		return;
	}

	if (pl.m_archSlam == ARCH_SLAM_PLUNGE && (pl.flags & FL_ONGROUND)) {
		if (ArchSlam_IsBoss(pl)) ArchSlam_Land(pl);
		else ArchVault_Land(pl);
		return;
	}

	ArchSlam_Carry(pl, victim);
#endif
}

/** EX Seismic Vault (HeroEXActions.qc spends the meter after this). */
bool
ArchVault_Start(entity e)
{
	ncPlayer pl = (ncPlayer)e;
#ifdef SERVER
	if (!is.Alive(pl) || pl.m_archSlam != ARCH_SLAM_NONE || pl.m_archMove
	    || pl.m_stilettoPunishState != STILETTO_PUNISH_NONE) return (false);
	Stiletto_Lunge_Clear(pl);
	makevectors([0, pl.v_angle[1], 0]);
	pl.m_archSlam = ARCH_SLAM_VAULT;
	pl.m_archSlamVictim = __NULL__;
	pl.m_archSlamStart = time;
	pl.velocity = v_forward * ARCH_VAULT_FORWARD_SPEED + [0, 0, ARCH_VAULT_UP_SPEED];
	pl.RemoveFlags(FL_ONGROUND);
	pl.m_stilettoAirStallTime = 0.0f;
	pl.m_stilettoDashAddVel = g_vec_null;
	pl.RemoveVFlags(VFL_STILETTO_WALL);
	Stiletto_WallMoves_Clear(pl);
	pl.SendFlags |= PLAYER_VELOCITY | PLAYER_FLAGS | PLAYER_STILETTO;
	pl.StartSoundDef("Player.ArchGrab", CHAN_AUTO, true);
	pointparticles(particleeffectnum("ex_moves.vault_launch"), pl.origin + [0, 0, pl.mins[2]], [0, 0, 1], 1);
	return (true);
#else
	return (false);
#endif
}

/** Armor for the whole vault, and for the spike if he caught someone. */
bool
ArchVault_Armored(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	if (pl.m_archSlam == ARCH_SLAM_VAULT) return (true);
	/* armored through the cleave's spin and drop, not the recovery */
	if (pl.m_archSlam == ARCH_SLAM_CLEAVE_SPIN || pl.m_archSlam == ARCH_SLAM_CLEAVE_DROP) return (true);
	/* and through the hold and the dunk once he caught someone */
	return ((pl.m_archSlam == ARCH_SLAM_RISE || pl.m_archSlam == ARCH_SLAM_PLUNGE) && !ArchSlam_IsBoss(pl));
}

void
ArchSlam_Init(void)
{
#ifdef SERVER
	precache.Sound("Player.ArchGrab");
	precache.Sound("Player.ArchPiledrive");
	precache.Sound("Player.DoomTick");
	particleeffectnum("fx_explosion.main");
	particleeffectnum("ex_moves.vault_slam");
	particleeffectnum("ex_moves.vault_shock");
	particleeffectnum("ex_moves.vault_launch");
#endif
}
