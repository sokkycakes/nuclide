/*
 * Hero action router — player-owned melee + signature tools.
 */

#define HERO_WARP_PICKUP_RANGE		32
#define HERO_WARP_PICKUP_HOLD		1.5
#define HERO_WARP_COOLDOWN_MIN		1.0
#define HERO_WARP_COOLDOWN_MAX		10.0
#define HERO_WARP_COOLDOWN_FLAT		512
#define HERO_WARP_COOLDOWN_DIST		2000
#define HERO_WARP_GHOST_DURATION	1.0

/* True only while HeroActions_InputFrame dispatches a tool press edge. */
bool g_heroToolFromInputFrame;

void HeroActions_WarpknifeClear(entity player);
void HeroActions_WarpknifeFrame(entity player);
void HeroActions_WarpknifePress(entity player);
void HeroActions_WarpknifeRelease(entity player);

#ifdef SERVER
void HeroActions_WarpknifeFire(entity player);
void HeroActions_WarpknifeTeleport(entity player, float dist);
void HeroActions_WarpknifeGhost(entity player, vector dest);
void HeroActions_WarpknifeFreezeEnd(void);
void HeroActions_WarpknifeGhostRemove(void);
#endif

void
HeroActions_Reset(entity player)
{
#ifdef SERVER
	HeroDoubleLaser_Reset(player);
	HeroEX_Reset(player);
#endif
	HeroActions_ClearMeleeWeapon(player);
	HeroActions_WarpknifeClear(player);
	HeroActions_InitResources(player);
	Juliet_ChargeReset(player);
}

#ifdef SERVER
void
HeroActions_WarpknifeClear(entity player)
{
	ncPlayer pl;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
	if (pl.m_heroWarpTime > 0) {
		setorigin(pl, pl.m_heroWarpSafeOrigin);
		if (!pl.HasVFlags(VFL_FAKESPEC)) pl.solid = SOLID_SLIDEBOX;
	}
	pl.m_heroWarpTime = pl.m_heroWarpRecovery = 0;
	pl.m_heroWarpTarget = __NULL__;
	if (pl.m_heroWarpKnife && !wasfreed(pl.m_heroWarpKnife)) {
		((ncProjectile)pl.m_heroWarpKnife).Destroy();
	}
	pl.m_heroWarpKnife = __NULL__;
	pl.m_heroToolHeld = false;
	pl.m_heroWarpPickupHoldStart = 0;
	pl.m_stilettoLungeCharging = 0;
	pl.m_stilettoLungeCharge = 0.0f;
}

/* Check the destination hull only: the route intentionally ignores walls.
 * Try the approach side first, then other points on the same range ring. */
bool
HeroActions_WarpDestination(ncPlayer pl, ncPlayer target)
{
	vector dir = pl.m_heroWarpApproach;
	for (int i = 0; i < 8; i++) {
		float yaw = (float)i * (M_PI / 4);
		vector rotated = [dir[0] * cos(yaw) - dir[1] * sin(yaw),
			dir[0] * sin(yaw) + dir[1] * cos(yaw), 0];
		vector dst = target.origin + rotated * pl.m_heroWarpRange;
		tracebox(dst, pl.mins, pl.maxs, dst, MOVE_NORMAL, pl);
		if (!trace_startsolid && !trace_allsolid) {
			pl.m_heroWarpDestination = dst;
			pl.m_heroWarpSafeOrigin = dst;
			return true;
		}
	}
	return false;
}

void
HeroActions_WarpChargeStart(ncPlayer pl, ncProjectile knife)
{
	ncPlayer target = (ncPlayer)knife.m_warpAttachedPlayer;
	if (!target || wasfreed(target)) return;
	if (target.health <= 0 || target.HasVFlags(VFL_FAKESPEC)) return;
	HeroActions_EnsureMeleeWeapon(pl);
	pl.m_heroWarpRange = 89 * 1.5;
	if (pl.m_heroMeleeWeapon)
		pl.m_heroWarpRange = max(1, pl.m_heroMeleeWeapon.GetDefFloat("melee_range")) * 1.5;
	vector approach = pl.origin - target.origin;
	approach[2] = 0;
	if (vlen(approach) < 0.01) approach = '1 0 0';
	pl.m_heroWarpApproach = normalize(approach);
	if (!HeroActions_WarpDestination(pl, target)) return;
	pl.m_heroWarpStart = pl.origin;
	pl.m_heroWarpTarget = target;
	pl.m_heroWarpTime = 1.6f;
	Stiletto_Combat_MarkTool(pl);
	pl.m_heroWarpRecovery = 0;
	pl.m_heroWarpPickupHoldStart = 0;
	pl.m_stilettoAirStallTime = 0;
	pl.m_stilettoDashAddVel = g_vec_null;
	pl.RemoveVFlags(VFL_STILETTO_WALL);
	pl.flags &= ~FL_ONGROUND;
	pl.velocity = g_vec_null;
	pl.solid = SOLID_NOT;
	pl.m_stilettoEchoSequence++;
	pl.m_stilettoEchoKind = 3;
	knife.Destroy();
	pl.m_heroWarpKnife = __NULL__;
}

void
HeroActions_WarpknifeGhostRemove(void)
{
	remove(self);
}

void
HeroActions_WarpknifeFreezeEnd(void)
{
	ncPlayer o = (ncPlayer)self.owner;
	if (o) {
		o.RemoveVFlags(VFL_FROZEN);
	}
	remove(self);
}

void
HeroActions_WarpknifeGhost(entity player, vector dest)
{
	ncPlayer p = (ncPlayer)player;
	vector t;
	vector ang;

	if (!p) {
		return;
	}

	t = dest - p.origin;
	t_z = 0;
	ang = vlen(t) > 0 ? vectoangles(t) : p.angles;

	WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
	WriteByte(MSG_MULTICAST, EV_WARP_GHOST);
	WriteEntity(MSG_MULTICAST, p);
	WriteShort(MSG_MULTICAST, p.modelindex);
	WriteCoord(MSG_MULTICAST, p.origin[0]);
	WriteCoord(MSG_MULTICAST, p.origin[1]);
	WriteCoord(MSG_MULTICAST, p.origin[2]);
	WriteAngle(MSG_MULTICAST, ang[0]);
	WriteAngle(MSG_MULTICAST, ang[1]);
	WriteAngle(MSG_MULTICAST, ang[2]);
	multicast(p.origin, MULTICAST_PVS);
}

void
HeroActions_WarpknifeFire(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	ncProjectile wp;

	if (!pl || pl.m_heroWarpKnife) {
		return;
	}
	if (!HeroActions_CanAttack(pl)) return;
	if (time < pl.m_heroWarpNextTime || time < pl.m_heroWarpReloadEnd) {
		return;
	}
	if (HeroActions_VagrantKnifeBusy(pl)) {
		return;
	}

	wp = ncProjectile_SpawnDef("projectile_vagrant_warpknife", pl);
	if (wp) {
		pl.Event_FireWeapon();
		pl.m_heroWarpKnife = wp;
		pl.m_heroWarpThrowTime = time;
		SoundDef_Play(pl, CHAN_WEAPON, "Weapon_Axe.Miss");
	}
	pl.m_heroWarpReloadEnd = time + 2.0;
	pl.m_heroWarpNextTime = time + 0.5;
	HeroActions_VagrantKnifeSpend(pl);
}

void
HeroActions_WarpknifeTeleport(entity player, float dist)
{
	ncPlayer o = (ncPlayer)player;
	ncProjectile wk;
	vector dst;
	float off;
	float cd;
	entity freezer;

	if (!o || !o.m_heroWarpKnife) {
		return;
	}

	wk = (ncProjectile)o.m_heroWarpKnife;
	if (wk.m_warpAttachedPlayer) {
		HeroActions_WarpChargeStart(o, wk);
		return;
	}
	dst = wk.origin;
	HeroActions_WarpknifeGhost(o, dst);
	bool verticalWall = (fabs(wk.m_lastPlaneNormal[2]) <= 0.35f);
	off = verticalWall ? 18.0f : 24.0f;
	dst += wk.m_lastPlaneNormal * off;
	if (verticalWall) {
		tracebox(dst, o.mins, o.maxs, dst, MOVE_NORMAL, o);
		if (trace_startsolid) {
			dst = wk.origin + wk.m_lastPlaneNormal * 24.0f;
		}
		/* The knife's own box holds its origin off the wall, so the hull
		 * landed a few units out. Slide it back until it touches. */
		tracebox(dst, o.mins, o.maxs, dst - wk.m_lastPlaneNormal * 32.0f, MOVE_NORMAL, o);
		if (!trace_startsolid && trace_fraction < 1.0f) {
			dst = trace_endpos;
		}
	}
	setorigin(o, dst);
	o.flags &= ~FL_ONGROUND;
	Stiletto_Combat_MarkTool(o);
	o.SetVelocity([0, 0, 0]);
	o.SetAngles(o.v_angle);

	if (verticalWall) {
		/* 2.5s to act on the wall before letting go (sokky, 2026-12-23) */
		o.m_stilettoAirStallTime = 2.5f;
		o.AddVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING);
		o.m_stilettoClingWindup = 0.0f;
		o.m_stilettoClingWindupAct = -1;	/* STILETTO_CLING_ACT_TOOLHELD */
		o.m_stilettoWallNorm = wk.m_lastPlaneNormal;
	} else {
		o.RemoveVFlags(VFL_WARP_CLING);
	}

	((ncProjectile)o.m_heroWarpKnife).Destroy();
	o.m_heroWarpKnife = __NULL__;
	o.m_heroWarpPickupHoldStart = 0;

	if (dist <= HERO_WARP_COOLDOWN_FLAT) {
		cd = HERO_WARP_COOLDOWN_MIN;
	} else {
		float n = bound(0, (dist - HERO_WARP_COOLDOWN_FLAT) / (HERO_WARP_COOLDOWN_DIST - HERO_WARP_COOLDOWN_FLAT), 1.0);
		cd = HERO_WARP_COOLDOWN_MIN + n * (HERO_WARP_COOLDOWN_MAX - HERO_WARP_COOLDOWN_MIN);
		/* Long warps freeze Vagrant, except onto a wall: the cling's
		 * windup is the cost there (sokky, 2026-12-23). */
		if (!verticalWall) {
			o.m_stilettoAirStallTime = max(o.m_stilettoAirStallTime, 1.3f);
			o.AddVFlags(VFL_FROZEN);
			freezer = spawn();
			if (freezer) {
				freezer.owner = o;
				freezer.nextthink = time + 1.3;
				freezer.think = HeroActions_WarpknifeFreezeEnd;
			}
		}
	}
	o.m_heroWarpNextTime = time + cd;
}

void
HeroActions_WarpknifePress(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	float d;

	if (!pl) {
		return;
	}

	if (!HeroActions_CanAttack(pl)) return;
	/* On the wall cling the tool button is the cling dash (predicted in
	 * stiletto_wallrun.qc); don't also throw a knife off it. */
	if ((pl.m_nuclideFlags & VFL_WARP_CLING) || pl.m_stilettoClingDashTime > 0.0f) {
		pl.m_heroToolHeld = true;
		return;
	}
	/* A planted EX Tether Knife takes the press: warp to it, no freeze. */
	if (HeroEXTether_Warp(pl)) {
		pl.m_heroToolHeld = true;
		return;
	}
	if (pl.m_heroWarpKnife) {
		if (wasfreed(pl.m_heroWarpKnife) || ((ncProjectile)pl.m_heroWarpKnife).removed)
			pl.m_heroWarpKnife = __NULL__;
	}
	if (pl.m_heroWarpKnife) {
		ncProjectile knife = (ncProjectile)pl.m_heroWarpKnife;
		if (knife.m_warpAttachedPlayer) {
			if (time >= pl.m_heroWarpNextTime) HeroActions_WarpChargeStart(pl, knife);
			return;
		}
		d = vlen(pl.origin - pl.m_heroWarpKnife.origin);
		if (d <= HERO_WARP_PICKUP_RANGE) {
			pl.m_heroWarpPickupHoldStart = time;
		} else if (time >= pl.m_heroWarpNextTime) {
			HeroActions_WarpknifeTeleport(pl, d);
		}
	} else {
		HeroActions_WarpknifeFire(pl);
	}
	pl.m_heroToolHeld = true;
}

void
HeroActions_WarpknifeRelease(entity player)
{
	ncPlayer pl = (ncPlayer)player;

	if (!pl) {
		return;
	}

	pl.m_heroToolHeld = false;
}

void
HeroActions_WarpknifeFrame(entity player)
{
	ncPlayer pl = (ncPlayer)player;

	if (!pl) {
		return;
	}

	if (pl.m_heroWarpKnife) {
		if (wasfreed(pl.m_heroWarpKnife) || ((ncProjectile)pl.m_heroWarpKnife).removed)
			pl.m_heroWarpKnife = __NULL__;
	}
	if (pl.m_heroWarpKnife && pl.m_heroToolHeld) {
		if (!((ncProjectile)pl.m_heroWarpKnife).m_warpAttachedPlayer
		    && vlen(pl.origin - pl.m_heroWarpKnife.origin) <= HERO_WARP_PICKUP_RANGE
		    && pl.m_heroWarpPickupHoldStart > 0
		    && (time - pl.m_heroWarpPickupHoldStart) >= HERO_WARP_PICKUP_HOLD) {
			((ncProjectile)pl.m_heroWarpKnife).Destroy();
			pl.m_heroWarpKnife = __NULL__;
			pl.m_heroWarpPickupHoldStart = 0;
			return;
		}
	} else {
		pl.m_heroWarpPickupHoldStart = 0;
	}

	if (!pl.m_heroWarpKnife) {
		return;
	}
	if (wasfreed(pl.m_heroWarpKnife)) {
		pl.m_heroWarpKnife = __NULL__;
		return;
	}
	if (pl.health <= 0) {
		HeroActions_WarpknifeClear(pl);
		return;
	}
	if (!((ncProjectile)pl.m_heroWarpKnife).m_warpAttachedPlayer
	    && pl.m_stilettoLastDamageTime > pl.m_heroWarpThrowTime) {
		HeroActions_WarpknifeClear(pl);
		return;
	}
	/* the knife is still out: keep it away, networked so the client's
	 * melee and HUD know too */
	if (autocvar_vagrant_oneKnifeOut) {
		pl.m_vagrantKnifeAway = max(pl.m_vagrantKnifeAway, 0.1f);
	}
}
#endif

#ifndef SERVER
.float warpGhostBorn;

static float
HeroActions_WarpknifeGhostDraw(void)
{
	float age = cltime - self.warpGhostBorn;
	if (age < 0.0f || age >= HERO_WARP_GHOST_DURATION) {
		if (self.skeletonindex) {
			skel_delete(self.skeletonindex);
			self.skeletonindex = 0;
		}
		remove(self);
		return PREDRAW_NEXT;
	}
	float fade = 1.0f - (age / HERO_WARP_GHOST_DURATION);
	self.alpha = 0.45f * fade;
	self.colormod = [0.65f, 0.85f, 1.0f];
	self.forceshader = shaderforname("textures/vfx/stiletto/onion");
	addentity(self);
	return PREDRAW_NEXT;
}

void
HeroActions_WarpknifeGhostParse(void)
{
	float entNum = readentitynum();
	float mdlIdx = readshort();
	vector org;
	vector ang;
	org[0] = readcoord();
	org[1] = readcoord();
	org[2] = readcoord();
	ang[0] = readangle();
	ang[1] = readangle();
	ang[2] = readangle();

	ncPlayer pl = (ncPlayer)findfloat(world, ::entnum, entNum);
	entity g = spawn();
	if (!g) {
		return;
	}

	g.classname = "warpknife_ghost";
	g.modelindex = (pl && pl.modelindex) ? pl.modelindex : mdlIdx;
	if (!g.modelindex) {
		remove(g);
		return;
	}

	if (pl && pl.GetDefBool("model_ground_crouch") && (pl.IsCrouching() || pl.HasVFlags(VFL_SLIDING))) {
		float standMinZ = pl.m_pmoveVars.GetStandingMins()[2];
		float crouchMinZ = pl.m_pmoveVars.GetCrouchMins()[2];
		if (crouchMinZ > standMinZ) {
			org[2] += (crouchMinZ - standMinZ);
		}
	}

	setsize(g, [-32, -32, -48], [32, 32, 48]);
	setorigin(g, org);
	g.angles = ang;
	g.scale = (pl && pl.scale > 0.0f) ? pl.scale : 1.0f;
	g.skin = pl ? pl.skin : 0;
	float dashFrame = frameforname(g.modelindex, "Esc_BoostDash_Air_Front");
	if (dashFrame >= 0) {
		g.frame = dashFrame;
		g.frame1time = 0.22f;
	} else {
		g.frame = pl ? pl.frame : 3;
		g.frame1time = pl ? pl.frame1time : 0.0f;
		if (pl && pl.skeletonindex) {
			g.skeletonindex = skel_create(g.modelindex);
			if (g.skeletonindex) {
				skel_copybones(g.skeletonindex, pl.skeletonindex, 0, 0);
			}
		}
	}
	g.solid = SOLID_NOT;
	g.movetype = MOVETYPE_NONE;
	g.effects = EF_FULLBRIGHT | EF_NOSHADOW;
	g.drawmask = MASK_ENGINE;
	g.warpGhostBorn = cltime;
	g.predraw = HeroActions_WarpknifeGhostDraw;
}

void HeroActions_WarpknifeClear(entity player) { }
void HeroActions_WarpknifeFrame(entity player) { }
void HeroActions_WarpknifePress(entity player) { }
void HeroActions_WarpknifeRelease(entity player) { }
#endif

/* Shared prediction uses the authoritative, moving destination. The server
 * refreshes it each movement step; duration is independent of travel distance. */
bool
HeroActions_WarpMove(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (pl.m_heroWarpTime <= 0) {
		pl.m_heroWarpRecovery = max(0, pl.m_heroWarpRecovery - input_timelength);
		return false;
	}
#ifdef SERVER
	ncPlayer target = (ncPlayer)pl.m_heroWarpTarget;
	bool valid = false;
	if (target && !wasfreed(target))
		valid = target.health > 0 && !target.HasVFlags(VFL_FAKESPEC);
	if (valid) HeroActions_WarpDestination(pl, target);
	else pl.m_heroWarpTime = min(pl.m_heroWarpTime, input_timelength);
#endif
	pl.m_heroWarpTime = max(0, pl.m_heroWarpTime - input_timelength);
	float fraction = 1 - pl.m_heroWarpTime / 1.6f;
	pl.solid = SOLID_NOT;
	pl.velocity = g_vec_null;
	pl.flags &= ~FL_ONGROUND;
	pl.m_stilettoDashAddVel = g_vec_null;
	pl.m_stilettoAirStallTime = 0;
	setorigin(pl, pl.m_heroWarpStart + (pl.m_heroWarpDestination - pl.m_heroWarpStart) * fraction);
	if (pl.m_heroWarpTime <= 0) {
#ifdef SERVER
		// A previously safe destination may have become occupied. Fall back to
		// the launch point if all current target-relative landing points fail.
		tracebox(pl.origin, pl.mins, pl.maxs, pl.origin, MOVE_NORMAL, pl);
		if (trace_startsolid || trace_allsolid) setorigin(pl, pl.m_heroWarpStart);
		pl.m_heroWarpTarget = __NULL__;
		pl.m_heroWarpNextTime = time + 4.0f;
		pl.m_heroWarpReloadEnd = pl.m_heroWarpNextTime;
#endif
		pl.solid = SOLID_SLIDEBOX;
		pl.m_heroWarpRecovery = 0.8f;
	}
	return true;
}

void
HeroActions_HeroToolPress(entity player)
{
	ncPlayer pl;
	string tool;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
	if (pl.m_stilettoPunishState) {
		return;
	}
	/* Before the Guard gate: a blocked hit lets him grab out of Guard. */
	if (ArchCharge_ToolPress(pl)) {
		return;
	}
	if (!HeroActions_CanAttack(pl)) {
		return;
	}

	/* Force-break zeros ActionHeld while RMB is still down. A repeated
	 * +hero_tool cmd must not spawn a new hook until they release. */
	if ((input_buttons & INPUT_HERO_TOOL) && !pl.m_stilettoGrappleActionHeld
	    && (pl.m_stilettoPrevButtons & INPUT_HERO_TOOL)) {
		return;
	}

	tool = pl.GetDefString("hero_tool");
	if (!STRING_SET(tool)) {
		tool = "grapple";
	}
	if (tool == "none") {
		return;
	}

	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] tool press player=%d tool=%s\n",
			num_for_edict(pl), tool));
	}

	/* Lunge is movement-affecting — replay on client and server. */
	if (tool == "lunge") {
#ifdef SERVER
		if (pl.m_stilettoGrappleActionHeld) {
			return;
		}
		pl.m_stilettoGrappleActionHeld = 1;
#endif
		Archstiletto_AbilityPress(pl);
		return;
	}

	/* Juliet's tool mode depends on held movement. Client prediction runs from
	 * the input frame; the server only gets the reliable cmd (button 11 does
	 * not reach it), so read the player's last usercmd movement there. */
	if (tool == "juliet") {
		vector move = input_movevalues;
#ifdef SERVER
		if (pl.m_stilettoGrappleActionHeld) {
			return;
		}
		pl.m_stilettoGrappleActionHeld = 1;
		if (!g_heroToolFromInputFrame) {
			move = pl.movement;
		}
#endif
		Juliet_ToolPress(pl, move);
		return;
	}

#ifdef SERVER
	/* Idempotent: cmd path and button-11 rising edge may both arrive. */
	if (pl.m_stilettoGrappleActionHeld) {
		return;
	}
	pl.m_stilettoGrappleActionHeld = 1;

	if (tool == "warpknife") {
		HeroActions_WarpknifePress(pl);
	} else {
		Stiletto_FireGrapple(pl);
	}
#endif
}

void
HeroActions_HeroToolRelease(entity player)
{
	ncPlayer pl;
	string tool;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
	tool = pl.GetDefString("hero_tool");
	if (!STRING_SET(tool)) {
		tool = "grapple";
	}
	if (tool == "none") {
		return;
	}

	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] tool release player=%d tool=%s\n",
			num_for_edict(pl), tool));
	}

	if (tool == "lunge") {
#ifdef SERVER
		if (!pl.m_stilettoGrappleActionHeld) {
			return;
		}
		pl.m_stilettoGrappleActionHeld = 0;
#endif
		Archstiletto_AbilityRelease(pl);
		return;
	}

	if (tool == "juliet") {
#ifdef SERVER
		pl.m_stilettoGrappleActionHeld = 0;
#endif
		return;
	}

#ifdef SERVER
	if (!pl.m_stilettoGrappleActionHeld) {
		return;
	}
	pl.m_stilettoGrappleActionHeld = 0;

	if (tool == "warpknife") {
		HeroActions_WarpknifeRelease(pl);
	}
#endif
}

void
HeroActions_ClearMeleeWeapon(entity player)
{
	ncPlayer pl;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	ncWeapon melee = pl.m_heroMeleeWeapon;
	pl.m_heroMeleeWeapon = __NULL__;
	if (melee && !wasfreed(melee) && is.Weapon(melee) && melee.owner == pl) {
		melee.Destroy();
	}
#endif
}

void
HeroActions_EnsureMeleeWeapon(entity player)
{
	ncPlayer pl;
	string meleeDef;
	ncWeapon w;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	meleeDef = pl.GetDefString("hero_tool") == "juliet"
		? Juliet_MeleeDef(pl) : pl.GetDefString("hero_melee_weapon");
	/* Keep the pending swing alive after spending the bank changes meleeDef. */
	if (!STRING_SET(meleeDef)) return;
	if (pl.m_heroMeleeWeapon && !wasfreed(pl.m_heroMeleeWeapon)) {
		if (pl.m_heroMeleeWeapon.declclass == meleeDef || pl.m_heroMeleeHolster > 0.0f) return;
		HeroActions_ClearMeleeWeapon(pl);
	}

	pl.m_heroMeleeWeapon = __NULL__;

	w = (ncWeapon)EntityDef_CreateClassname(meleeDef);
	if (!w) {
		if (autocvar_hero_actions_debug) {
			print(sprintf("[hero_actions] failed to create melee '%s'\n", meleeDef));
		}
		return;
	}

	w.SetOwner(pl);
	pl.m_heroMeleeWeapon = w;

	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] spawned melee '%s' for player=%d\n",
			meleeDef, num_for_edict(pl)));
	}
#endif
}

/* Vagrant has one knife (sokky 2027-01-01, melee tweaks 2027-01-02).
 * - Throwing it (primary or warpknife) sends it away: m_vagrantKnifeAway
 *   counts down vagrant_knifeCooldown (2 s) and the server keeps it up while
 *   the warpknife is out. No throw or warpknife throw while it is away.
 * - The melee still works while the knife is away, as the unarmed hit
 *   (1 HP, short reach, 0.8 s). With the knife it is 2 HP and 1 s; a
 *   backstab 2 s. m_heroMeleeCooldown is that melee cooldown, and it holds
 *   off the throws too (one resource).
 * Warping to a warpknife that is out, the phase charge and the wall cling
 * kick and dash are not knife uses. Both timers are networked countdowns. */
bool
HeroActions_VagrantKnifeAway(entity player)
{
	ncPlayer pl = (ncPlayer)player;

	if (!pl || pl.GetDefString("hero_tool") != "warpknife") {
		return (false);
	}
	if (pl.m_vagrantKnifeAway > 0.0f) {
		return (true);
	}
#ifdef SERVER
	if (autocvar_vagrant_oneKnifeOut && pl.m_heroWarpKnife && !wasfreed(pl.m_heroWarpKnife)
	    && !((ncProjectile)pl.m_heroWarpKnife).removed) {
		return (true);
	}
#endif
	return (false);
}

/* may not throw (primary or warpknife) now */
bool
HeroActions_VagrantKnifeBusy(entity player)
{
	ncPlayer pl = (ncPlayer)player;

	if (!pl || pl.GetDefString("hero_tool") != "warpknife") {
		return (false);
	}
	return (pl.m_heroMeleeCooldown > 0.0f || HeroActions_VagrantKnifeAway(pl));
}

/* seconds until a throw is possible, for the HUD */
float
HeroActions_VagrantKnifeWait(entity player)
{
	ncPlayer pl = (ncPlayer)player;

	if (!pl || pl.GetDefString("hero_tool") != "warpknife") {
		return (0.0f);
	}
	return (max(0.0f, max(pl.m_heroMeleeCooldown, pl.m_vagrantKnifeAway)));
}

/* a throw: the knife is away for vagrant_knifeCooldown */
void
HeroActions_VagrantKnifeSpend(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	float cd;

	if (!pl || pl.GetDefString("hero_tool") != "warpknife") {
		return;
	}
	cd = max(0.0f, autocvar_vagrant_knifeCooldown);
	pl.m_vagrantKnifeAway = max(pl.m_vagrantKnifeAway, cd);
#ifdef SERVER
	pl.m_heroWarpReloadEnd = max(pl.m_heroWarpReloadEnd, time + cd);
	if (pl.m_activeWeapon) {
		pl.hudReloadEnd = max(pl.hudReloadEnd, time + HeroActions_VagrantKnifeWait(pl));
		pl.hudReloadWeapon = pl.m_activeWeapon;
	}
#endif
}

/* a melee swing started: armed (knife in hand) or unarmed */
void
HeroActions_VagrantMeleeSpend(entity player, bool armed)
{
	ncPlayer pl = (ncPlayer)player;
	float cd;

	if (!pl || pl.GetDefString("hero_tool") != "warpknife") {
		return;
	}
	cd = armed ? autocvar_vagrant_meleeCooldown : autocvar_vagrant_unarmedCooldown;
	pl.m_heroMeleeCooldown = max(pl.m_heroMeleeCooldown, max(0.0f, cd));
#ifdef SERVER
	if (pl.m_activeWeapon) {
		pl.hudReloadEnd = max(pl.hudReloadEnd, time + HeroActions_VagrantKnifeWait(pl));
		pl.hudReloadWeapon = pl.m_activeWeapon;
	}
#endif
}

void
HeroActions_MeleePress(entity player)
{
	ncPlayer pl;
	ncWeapon melee;
	string meleeDef;
	float rate;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;

	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] melee press player=%d\n", num_for_edict(pl)));
	}

	if (!HeroActions_CanAttack(pl)) {
		return;
	}

	if (pl.m_archMove || pl.m_heroMeleeCooldown > 0.0f || pl.m_meleeClashLock > 0.0f) {
		return;
	}

	bool julietMelee = pl.GetDefString("hero_tool") == "juliet";
	meleeDef = julietMelee ? Juliet_MeleeDef(pl) : pl.GetDefString("hero_melee_weapon");
	if (!STRING_SET(meleeDef)) return;
	if (julietMelee && (pl.m_timeUntilNextAttack > 0.0f
	    || pl.m_heroMeleeHolster > 0.0f || (pl.gflags & GF_SEMI_TOGGLED))) return;

#ifdef SERVER
	/* Idempotent vs cmd + button-10 rising edge in the same beat. */
	if (time < pl.m_heroMeleeNextTime) {
		return;
	}
	pl.m_heroMeleeNextTime = time + 0.05;

	HeroActions_EnsureMeleeWeapon(pl);
	melee = pl.m_heroMeleeWeapon;
	if (!melee || wasfreed(melee)) {
		return;
	}

	melee._PrimaryAttack();
	/* PrimaryAttack has no return value; a positive new attack lock confirms
	 * acceptance. Refused attacks must retain the charge. */
	if (julietMelee && pl.m_timeUntilNextAttack > 0.0f) Juliet_MeleeConsume(pl);
#else
	/* Predict fire lock + gun holster; swing/damage stay server-only. */
	if (pl.m_timeUntilNextAttack > 0.0f) {
		return;
	}

	if (!STRING_SET(meleeDef)) {
		return;
	}

	rate = stof(EntityDef_GetKeyValue(meleeDef, "fireRate"));
	if (rate <= 0.0f) {
		rate = 0.5f;
	}
	/* Boss Installs shorten the cooldown; mirrors SetAttackNext and the holster. */
	rate /= ArchInstall_AttackSpeed(pl);

	pl.m_timeUntilNextAttack = rate;
	if (!STRING_SET(EntityDef_GetKeyValue(meleeDef, "model_view"))) {
		pl.m_heroMeleeHolster = rate;
	}
	if (julietMelee) {
		Juliet_MeleeConsume(pl);
		pl.PlayGesture(frameforname(pl.modelindex, EntityDef_GetKeyValue(meleeDef, "act_attack")), -1);
	}
#endif
}

void
HeroActions_InputFrame(entity player, int currentButtons, int previousButtons)
{
	ncPlayer pl;
	int toolNow;
	int toolPrev;
	int meleeNow;
	int meleePrev;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
	HeroActions_UpdateGuard(pl);
	toolNow = currentButtons & INPUT_HERO_TOOL;
	toolPrev = previousButtons & INPUT_HERO_TOOL;
	meleeNow = currentButtons & INPUT_MELEE;
	meleePrev = previousButtons & INPUT_MELEE;

	if (toolNow && !toolPrev) {
		g_heroToolFromInputFrame = true;
		HeroActions_HeroToolPress(pl);
		g_heroToolFromInputFrame = false;
	} else if (!toolNow && toolPrev) {
		HeroActions_HeroToolRelease(pl);
	}

	if (meleeNow && !meleePrev) {
		HeroActions_MeleePress(pl);
	}

#ifdef SERVER
	HeroActions_WarpknifeFrame(pl);
	ArchInstall_InputFrame(pl, currentButtons, previousButtons);
#endif
}

/* ===================== Phase 4+: Guard ===================== */

/* Guard can't go up during a movement ability or while stunned (tool punish
 * or Guard Break). */
bool
HeroActions_GuardLocked(entity player)
{
	if (!player) return (false);
	if (((ncPlayer)player).m_stilettoPunishState) return (true);
#ifdef SERVER
	/* landing recovery of the Seismic Vault cleave */
	if (time < ((ncPlayer)player).m_archCleaveRecoverEnd) return (true);
#endif
	return HeroActions_InMovementAbility(player);
}

/* Guard can't be raised, and drops, while a movement ability or tool is
 * running (sokky, 2026-12-23). Shared so the client stops predicting it. */
bool
HeroActions_InMovementAbility(entity player)
{
	if (!player) return (false);
	ncPlayer pl = (ncPlayer)player;

	/* ArchStiletto lunge: from launch until landing (crouch charge excluded). */
	if (pl.m_stilettoLungeLaunch || pl.m_stilettoLungeFlight) return (true);
	/* His shoulder charge, flurry, grab and stumble, and whoever he holds. */
	if (ArchCharge_Locked(pl)) return (true);
	/* EX Seismic Vault and its spike (and the boss piledrive). */
	if (pl.m_archSlam != ARCH_SLAM_NONE) return (true);
	/* Vagrant warpknife: target warp and its recovery, long-warp stun,
	 * wall cling with its windup and dash. */
	if (pl.m_heroWarpTime > 0 || pl.m_heroWarpRecovery > 0) return (true);
	if (pl.m_nuclideFlags & (VFL_FROZEN | VFL_WARP_CLING)) return (true);
	if (pl.m_stilettoClingWindup > 0.0f || pl.m_stilettoClingDashTime > 0.0f) return (true);
	/* Collier grapple: hook out or latched. */
	if (pl.m_pmoveHookVelocity != g_vec_null) return (true);
#ifdef SERVER
	if (((ncActor)pl).m_hook != __NULL__) return (true);
#endif
	/* Juliet: charge-cancel dodge. Guard while charging still stores the
	 * charge (sokky chose to keep that, 2026-12-23). */
	if (pl.m_julietDashRecovery > 0.0f) return (true);
	return (false);
}

void
HeroActions_ClearGuard(entity player)
{
    if (!player) return;
    ncPlayer pl = (ncPlayer)player;
    pl.m_heroGuardState = HERO_GUARD_OFF;
#ifdef SERVER
    pl.m_heroGuardHeld = false;
    pl.m_heroGuardExpire = 0;
    pl.m_heroGuardParryEnd = 0;
    pl.m_heroGuardReleaseEnd = 0;
#endif
}

void
HeroActions_UpdateGuard(entity player)
{
#ifdef SERVER
    if (!player) return;
    ncPlayer pl = (ncPlayer)player;
    /* Check before damage and attack gates too, regardless of input ordering. */
    if ((pl.m_heroGuardHeld && pl.m_heroGuardExpire > 0 && time >= pl.m_heroGuardExpire)
        || (pl.m_heroGuardState == HERO_GUARD_LINGER && time >= pl.m_heroGuardReleaseEnd)) {
        HeroActions_ClearGuard(pl);
    }
    /* A movement ability drops guard at once, with no release linger. */
    if (pl.m_heroGuardState != HERO_GUARD_OFF && HeroActions_GuardLocked(pl)) {
        HeroActions_ClearGuard(pl);
    }
#endif
}

void
HeroActions_SetGuardHeld(entity player, bool held)
{
    if (!player) return;
    ncPlayer pl = (ncPlayer)player;
#ifdef SERVER
	HeroActions_UpdateGuard(pl);
	/* Guard backs Collier out of the Magnum zoom (like the Groove button) */
	if (held && HeroEXMagnum_Zoomed(pl)) HeroEXMagnum_Cancel(pl, autocvar_ex_magnum_cancelKeep);
	if (held && pl.m_exLaserCastEnd > 0) return;
	if (held && pl.m_julietDashRecovery > 0.0f) return;
	/* Guard while ArchStiletto charges only lets the charge go */
	if (held) {
		if (ArchCharge_Cancel(pl)) return;
	}
	if (held && HeroActions_GuardLocked(pl)) return;

    if (held) {
        if (pl.m_heroGuardState == HERO_GUARD_OFF) {
            /* Six 60-Hz frames from raising guard, not a heartbeat or a
             * re-press while the previous guard is still lingering. */
            pl.m_heroGuardParryEnd = time + HERO_GUARD_PARRY_TIME;
            pl.m_heroGuardState = HERO_GUARD_HELD;
            if (pl.m_activeWeapon) pl.m_activeWeapon.Release();
            /* Preserve per-life guard HP and already-fired shot audio. */
            if (pl.m_julietCharging) pl.StopSound(CHAN_WEAPON, true);
            pl.m_julietCharging = 0;
            pl.m_julietMoveLatch = 0;
            pl.SendFlags |= PLAYER_STILETTO;
        } else if (pl.m_heroGuardState == HERO_GUARD_LINGER) {
            pl.m_heroGuardState = HERO_GUARD_HELD;
        }
        pl.m_heroGuardHeld = true;
        pl.m_heroGuardExpire = time + 1.5;
        pl.m_heroGuardReleaseEnd = 0;
    } else if (pl.m_heroGuardHeld) {
        pl.m_heroGuardHeld = false;
        pl.m_heroGuardExpire = 0;
        if (pl.m_heroGuardState == HERO_GUARD_PARRIED) {
            HeroActions_ClearGuard(pl);
        } else {
            pl.m_heroGuardState = HERO_GUARD_LINGER;
            pl.m_heroGuardReleaseEnd = time + HERO_GUARD_RELEASE_TIME;
        }
    }
    /* Repeated release commands must not extend linger. */
    if (autocvar_hero_actions_debug) {
        print(sprintf("[hero_actions] guard=%d player=%d hp=%i\n",
            held, num_for_edict(pl), pl.m_heroGuardHP));
    }
#endif
}

bool
HeroActions_IsGuardActive(entity player)
{
    if (!player) return (false);
    ncPlayer pl = (ncPlayer)player;
    HeroActions_UpdateGuard(pl);
#ifdef CLIENT
    if (pSeat && pl == pSeat->m_ePlayer) {
        if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC) || pl.m_julietDashRecovery > 0.0f)
            return (false);
        if (HeroActions_GuardLocked(pl))
            return (false);
        if (pSeat->m_iInputHeroGuard) return (true);
        /* A confirmed perfect parry can release locally at once. Normal
         * guard follows server state through the active release linger. */
        return (pl.m_heroGuardState == HERO_GUARD_HELD || pl.m_heroGuardState == HERO_GUARD_LINGER);
    }
#endif
    return (pl.m_heroGuardState != HERO_GUARD_OFF);
}

bool
HeroActions_CanAttack(entity player)
{
	ncPlayer pl;

	if (!player) {
		return (false);
	}

	pl = (ncPlayer)player;
	/* Dead bodies and temp spectators keep the ncPlayer class, so the
	 * reliable +hero_tool / hero_melee / hero_guard cmds reach here with
	 * only is.Player() in front of them. Mirror the RequestSlot gate. */
	if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)) {
		return (false);
	}
#ifdef SERVER
	/* a rules progs holds a living player in place with MOVETYPE_NONE
	   (Freeze Tag statues): no melee or hero abilities from a statue */
	if (pl.movetype == MOVETYPE_NONE) {
		return (false);
	}
	if (pl.m_exLaserCastEnd > 0) return false;
#endif
	if (HeroActions_IsGuardActive(pl) || ArchCharge_BlocksAttacks(pl)
	    || ArchGrab_EscapeLocked(pl)) {
		return (false);
	}
	if (pl.m_heroWarpTime > 0 || pl.m_heroWarpRecovery > 0) return false;
	if (pl.m_archSlam == ARCH_SLAM_VAULT || ArchVault_Armored(pl)) return false;
	if (pl.m_julietDashRecovery > 0.0f) {
		return (false);
	}
	return (true);
}

float
HeroActions_ApplyGuardDamageRules(entity victim, entity attacker, float damage, bool parryable)
{
	ncPlayer pl;
	vector toAtk;
	vector fwd;
	float facing;
	int absorb;
	int resourcePips;

	if (damage <= 0) {
		return damage;
	}

	pl = (ncPlayer)victim;
	if (!pl || !HeroActions_IsGuardActive(pl)) {
		return damage;
	}

	/* Directional block: must roughly face the attacker. */
	if (attacker && attacker != world && attacker != victim) {
		toAtk = attacker.origin - pl.origin;
		toAtk_z = 0;
		if (vlen(toAtk) > 1) {
			fwd = anglesToForward(pl.v_angle);
			fwd_z = 0;
			facing = normalize(toAtk) * normalize(fwd);
			if (facing < 0.25) {
				return damage;
			}
		}
	}

#ifdef SERVER
	/* Perfect parries absorb the entire hit even with empty guard/Drive pools. */
	if (parryable && pl.m_heroGuardParryEnd > 0
		&& time <= pl.m_heroGuardParryEnd) {
		if (autocvar_hero_actions_debug) {
			print(sprintf("[hero_actions] perfect parry player=%d damage=%g hp=%i\n",
				num_for_edict(pl), damage, pl.m_heroGuardHP));
		}
		if (pl.m_heroGuardHeld) {
			pl.m_heroGuardState = HERO_GUARD_PARRIED;
		} else {
			/* A tap can parry during linger; success cancels that linger. */
			HeroActions_ClearGuard(pl);
		}
		return 0;
	}

	/* Guard Break (sokky, 2026-12-29): each Guard HP blocks one hit for
	 * free; the next hit taken with guard up and no Guard HP left breaks
	 * guard. That hit is blocked too, then the 3s stun. Guard HP has no
	 * regen; it refills when the stun ends (stiletto_combat.qc). Bosses
	 * never break, so for them an empty guard lets the hit through. */
	if (pl.m_heroGuardHP <= 0) {
		if (Stiletto_Combat_GuardBreak(pl)) {
			damage = 0;
		}
		if (autocvar_hero_actions_debug) {
			print(sprintf("[hero_actions] guard empty player=%d damage=%g\n",
				num_for_edict(pl), damage));
		}
		return damage;
	}

	/* Block the entire hit for one Guard HP, regardless of damage amount.
	 * With groove_drive_guardCost 1 Drive also pays one charge per blocked
	 * hit; by default (sokky 2027-01-02) Guard is free on both types. */
	absorb = min(1, pl.m_heroGuardHP);
	if (pl.m_heroGrooveType == HERO_GROOVE_DRIVE && autocvar_groove_drive_guardCost != 0) {
		resourcePips = (int)floor(pl.m_drive / HERO_DRIVE_PIP_COST);
		absorb = min(absorb, resourcePips);
		if (absorb > 0) {
			HeroActions_SpendDrive(pl, absorb * HERO_DRIVE_PIP_COST);
		}
	}

	if (absorb > 0) {
		pl.m_heroGuardHP -= absorb;
		damage = 0;

		if (autocvar_hero_actions_debug) {
			print(sprintf("[hero_actions] guard absorbed=%i remaining=%i damage=%g\n",
				absorb, pl.m_heroGuardHP, damage));
		}
	}
#endif
	return damage;
}

#ifdef SERVER
/* Drive charges last the whole set (sokky 2027-01-02): what's left is kept
 * in userinfo *drive, with the map it belongs to in *drivemap, so respawns,
 * rounds, games of a set and a hero change keep it. The arena rules set
 * *drivereset when a set (or a match outside sets) starts; a new map starts
 * full too. Units, HERO_DRIVE_PIP_COST a charge. */
static int
HeroActions_DrivePool(ncPlayer pl)
{
	int full = pl.m_driveMax;
	if (userinfo.GetInteger(pl, "*drivereset") != 0i
	    || userinfo.GetString(pl, "*drivemap") != mapname
	    || !STRING_SET(userinfo.GetString(pl, "*drive"))) {
		userinfo.SetString(pl, "*drivereset", "");
		userinfo.SetString(pl, "*drivemap", mapname);
		userinfo.SetInteger(pl, "*drive", full);
		return (full);
	}
	return (bound(0i, userinfo.GetInteger(pl, "*drive"), full));
}

static void
HeroActions_SaveDrivePool(ncPlayer pl)
{
	userinfo.SetString(pl, "*drivemap", mapname);
	userinfo.SetInteger(pl, "*drive", pl.m_drive);
}

/* "cmd groove_type ex|drive": used from the next spawn on. The hero select
 * of a set sends it just before it locks the hero. */
void
HeroActions_SetGrooveType(entity player, string type)
{
	if (!player || (type != "ex" && type != "drive")) return;
	userinfo.SetString(player, "*groove", type);
	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] groove type %s player=%d\n", type, num_for_edict(player)));
	}
}
#endif

void
HeroActions_InitResources(entity player)
{
	ncPlayer pl;
	int dmax;
	int emax;
	int guardMax;
	string grooveType;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
	dmax = pl.GetDefInt("groove_drive_max");
	emax = pl.GetDefInt("groove_ex_max");
	guardMax = pl.GetDefInt("hero_guard_hp");
	grooveType = pl.GetDefString("groove_type");
	if (dmax <= 0) {
		dmax = 1000;
	}
	if (emax <= 0) {
		emax = 100;
	}
	if (guardMax <= 0) {
		guardMax = 2;
	}

	pl.m_driveMax = dmax;
	pl.m_exMax = emax;
	pl.m_heroGuardHPMax = guardMax;
	pl.m_heroGuardHP = guardMax;
	/* Drive is groove_drive_charges charges of HERO_DRIVE_PIP_COST each */
	if (autocvar_groove_drive_charges >= 1) {
		pl.m_driveMax = (int)floor(autocvar_groove_drive_charges) * HERO_DRIVE_PIP_COST;
	}
#ifdef SERVER
	/* the player's Groove Type pick (cmd groove_type) beats the hero def,
	 * except for the boss, whose gauge is its Rage meter */
	if (grooveType != "rage") {
		string picked = userinfo.GetString(pl, "*groove");
		if (picked == "drive" || picked == "ex") {
			grooveType = picked;
		}
	}
#endif
	if (grooveType == "drive") {
		pl.m_heroGrooveType = HERO_GROOVE_DRIVE;
	} else if (grooveType == "rage") {
		pl.m_heroGrooveType = HERO_GROOVE_RAGE;
	} else {
		pl.m_heroGrooveType = HERO_GROOVE_EX;
	}
	float exCarried = pl.m_ex;
	pl.m_drive = 0;
	pl.m_ex = 0;
#ifdef SERVER
	/* EX meter (sokky 2027-01-02): it carries over respawns and rounds.
	 * The arena rules zero it when a match starts (*exreset) and add the
	 * round-loss bonus (*exbonus) just before they respawn the fighters. */
	if (pl.m_heroGrooveType == HERO_GROOVE_EX) {
		pl.m_ex = bound(0.0f, exCarried, pl.m_exMax);
		/* a different hero starts empty */
		if (STRING_SET(pl.m_exHero) && pl.m_exHero != pl.classname) pl.m_ex = 0;
		pl.m_exHero = pl.classname;
		if (userinfo.GetInteger(pl, "*exreset") != 0i) {
			pl.m_ex = 0;
			userinfo.SetString(pl, "*exreset", "");
		}
		int exBonus = userinfo.GetInteger(pl, "*exbonus");
		if (exBonus != 0i) {
			pl.m_ex = bound(0.0f, pl.m_ex + exBonus, pl.m_exMax);
			userinfo.SetString(pl, "*exbonus", "");
		}
	}
	/* Drive charges last the whole set (*drivereset, arena rules) */
	if (pl.m_heroGrooveType == HERO_GROOVE_DRIVE) {
		pl.m_drive = HeroActions_DrivePool(pl);
	}
	/* Death can be followed by a temporary spectator reset before respawn. */
	if (pl.m_exDeathAwardPending && pl.health > 0 && !pl.IsFakeSpectator())
		pl.m_exDeathAwardPending = false;
	if (pl.m_infiniteGroove && cvar("sv_cheats") == 1) {
		pl.m_drive = pl.m_driveMax;
		pl.m_ex = pl.m_exMax;
	}
#endif
	pl.m_heroWeaponMode = 0;
	pl.m_heroMeleeHolster = 0.0f;
	pl.m_heroMeleeCooldown = 0.0f;
	pl.m_vagrantKnifeAway = 0.0f;
	pl.m_meleeClashLock = 0.0f;
	HeroActions_ClearGuard(pl);
}

#ifdef SERVER
void
HeroActions_FillEXOnDeath(entity player)
{
	if (!player) return;
	ncPlayer pl = (ncPlayer)player;
	if (pl.m_heroGrooveType != HERO_GROOVE_EX || pl.m_exMax <= 0) return;
	/* In arena rounds the rules give the loser's bonus at the next round
	 * (a time-up loss has no death). Elsewhere a death counts as a lost
	 * round. Death and Incapacitate both land here: pay once. */
	if (userinfo.GetInteger(pl, "*exrounds") != 0i || pl.m_exDeathAwardPending) return;
	pl.m_exDeathAwardPending = true;
	HeroActions_GainEX(pl, autocvar_groove_ex_onRoundLoss, "lost");
}

/* EX meter gains (sokky 2027-01-02): 25 when hit, 25 per bullet or melee
 * clash, 10 per blocked attack, 50 for losing a round. */
void
HeroActions_GainEX(entity player, float amount, string why)
{
	ncPlayer pl = (ncPlayer)player;
	if (!pl || amount <= 0 || !is.Player(pl) || pl.m_heroGrooveType != HERO_GROOVE_EX || pl.m_exMax <= 0) return;
	pl.m_ex = bound(0.0f, pl.m_ex + amount, pl.m_exMax);
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
	if (autocvar_hero_actions_debug)
		print(sprintf("[hero_actions] ex +%g (%s) = %g/%i player=%d\n", amount, why, pl.m_ex, pl.m_exMax, num_for_edict(pl)));
}

/* A clash pays each side once, at most every groove_ex_clashCooldown s,
 * so a stream of bullets trading or a ball eating a spray can't fill the
 * bar in a second. */
void
HeroActions_ClashEX(entity a, entity b)
{
	entity side[2];
	side[0] = a; side[1] = b;
	if (!a || !b || a == b || !is.Player(a) || !is.Player(b)) return;
	for (int i = 0; i < 2; i++) {
		ncPlayer pl = (ncPlayer)side[i];
		if (pl.m_exClashNext > time) continue;
		pl.m_exClashNext = time + autocvar_groove_ex_clashCooldown;
		HeroActions_GainEX(pl, autocvar_groove_ex_onClash, "clash");
	}
}
#endif

/* ===================== Phase 5: Weapon mode ===================== */

void
HeroActions_CycleWeaponMode(entity player)
{
	ncPlayer pl;
	int modes;
	ncWeapon w;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	if (!HeroActions_CanAttack(pl)) {
		return;
	}

	w = pl.m_activeWeapon;
	modes = 0;
	if (w) {
		modes = w.GetDefInt("weapon_modes");
	}
	if (modes <= 0) {
		modes = pl.GetDefInt("hero_weapon_modes");
	}
	if (modes <= 1) {
		pl.m_heroWeaponMode = 0;
		if (autocvar_hero_actions_debug) {
			print("[hero_actions] weapon_mode unsupported (stay 0)\n");
		}
		return;
	}

	pl.m_heroWeaponMode = (pl.m_heroWeaponMode + 1) % modes;
	if (w) {
		w.OnWeaponModeChanged(pl.m_heroWeaponMode);
	}

	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] weapon_mode=%i / %i\n",
			pl.m_heroWeaponMode, modes));
	}
#endif
}

/* ===================== Phase 6: Drive / EX ===================== */

/* World-space origin distance, linear between contact and 300 units. */
float
HeroActions_EXRegenRate(float distance)
{
	return 1.0f + 2.0f * (1.0f - bound(0.0f, distance / 300.0f, 1.0f));
}

void
HeroActions_UpdateGauge(entity player, float delta)
{
#ifdef SERVER
	if (!player || delta <= 0.0f) return;
	ncPlayer pl = (ncPlayer)player;
	if (cvar("sv_cheats") != 1) pl.m_infiniteGroove = false;
	if (pl.m_infiniteGroove) {
		pl.m_drive = pl.m_driveMax;
		pl.m_ex = pl.m_exMax;
		return;
	}
	if (!pl._isPlayer || pl.classname == "spectator" || pl.health <= 0 || pl.IsFakeSpectator()
		|| pl.IsRealSpectator() || pl.m_heroGrooveType != HERO_GROOVE_EX
		|| pl.m_exMax <= 0 || pl.m_ex >= pl.m_exMax) return;

	float nearest = 300.0f;
	ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
	bool teamplay = false;
	if (rules) teamplay = rules.IsTeamplay();
	for (entity other = world; (other = next.Player(other));) {
		if (other == pl || other.classname == "spectator") continue;
		ncPlayer opponent = (ncPlayer)other;
		if (opponent.health <= 0 || opponent.IsFakeSpectator() || opponent.IsRealSpectator()) continue;
		if (teamplay && pl.team == opponent.team) continue;
		if (!PP_Compatible(pl, opponent)) continue;
		nearest = min(nearest, vlen(opponent.origin - pl.origin));
	}
	pl.m_ex = bound(0.0f, pl.m_ex + HeroActions_EXRegenRate(nearest) * delta, pl.m_exMax);
#endif
}


void
HeroActions_AddDrive(entity player, int amount)
{
	ncPlayer pl;

	if (!player || amount == 0) {
		return;
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	pl.m_drive = bound(0, pl.m_drive + amount, pl.m_driveMax);
	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] drive=%i/%i\n", pl.m_drive, pl.m_driveMax));
	}
#endif
}

bool
HeroActions_SpendDrive(entity player, int amount)
{
	ncPlayer pl;

	if (!player || amount <= 0) {
		return (false);
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	if (pl.m_infiniteGroove && cvar("sv_cheats") == 1) return (true);
	if (pl.m_drive < amount) {
		return (false);
	}
	pl.m_drive -= amount;
	HeroActions_SaveDrivePool(pl);
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
	return (true);
#else
	return (false);
#endif
}

void
HeroActions_AddEX(entity player, int amount)
{
	ncPlayer pl;

	if (!player || amount == 0) {
		return;
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	pl.m_ex = bound(0, pl.m_ex + amount, pl.m_exMax);
	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] ex=%g/%i\n", pl.m_ex, pl.m_exMax));
	}
#endif
}

bool
HeroActions_SpendEX(entity player, int amount)
{
	ncPlayer pl;

	if (!player || amount <= 0) {
		return (false);
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	if (pl.m_infiniteGroove && cvar("sv_cheats") == 1) return (true);
	if (pl.m_ex < amount) {
		return (false);
	}
	pl.m_ex -= amount;
	return (true);
#else
	return (false);
#endif
}

int
HeroActions_DriveCharges(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (!pl || pl.m_heroGrooveType != HERO_GROOVE_DRIVE) return (0i);
	return ((int)floor(pl.m_drive / HERO_DRIVE_PIP_COST));
}

/* The hero's EX move is ready: EX needs a full bar, Drive one charge. */
bool
HeroActions_GrooveReady(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (!pl) return (false);
	if (pl.m_heroGrooveType == HERO_GROOVE_EX)
		return (pl.m_exMax > 0 && pl.m_ex >= pl.m_exMax);
	if (pl.m_heroGrooveType == HERO_GROOVE_DRIVE)
		return (pl.m_drive >= HERO_DRIVE_PIP_COST);
	return (false);
}

/* Pays for the hero's EX move: the whole EX bar, or one Drive charge. */
bool
HeroActions_SpendGroove(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (!pl) return (false);
	if (pl.m_heroGrooveType == HERO_GROOVE_EX)
		return (HeroActions_SpendEX(pl, pl.m_exMax));
	if (pl.m_heroGrooveType == HERO_GROOVE_DRIVE)
		return (HeroActions_SpendDrive(pl, HERO_DRIVE_PIP_COST));
	return (false);
}

/* Gives back part of an EX move that was backed out of (the Magnum zoom):
 * EX keeps that share of a bar; Drive gets the charge back only when keep
 * is at least half, since a charge can't be split. */
void
HeroActions_RefundGroove(entity player, float keep)
{
	ncPlayer pl = (ncPlayer)player;
	if (!pl || keep <= 0 || pl.health <= 0) return;
#ifdef SERVER
	if (pl.m_heroGrooveType == HERO_GROOVE_EX) {
		pl.m_ex = min(pl.m_exMax, pl.m_ex + pl.m_exMax * keep);
	} else if (pl.m_heroGrooveType == HERO_GROOVE_DRIVE && keep >= 0.5f) {
		pl.m_drive = min(pl.m_driveMax, pl.m_drive + HERO_DRIVE_PIP_COST);
		HeroActions_SaveDrivePool(pl);
	}
#endif
}

bool
HeroActions_CanUseAction(entity player, string actionId)
{
	ncPlayer pl;

	if (!player || !STRING_SET(actionId)) {
		return (false);
	}

	pl = (ncPlayer)player;
	if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)) {
		return (false);
	}
	if (HeroActions_IsGuardActive(pl)) {
		return (false);
	}
	if (actionId == "drive_pulse") {
		return (pl.m_heroGrooveType == HERO_GROOVE_DRIVE && pl.m_drive >= 200);
	}
	if (actionId == "ex_pulse" || actionId == "double_laser"
	    || HeroEX_IsMove(actionId)) {
		return (HeroActions_GrooveReady(pl));
	}
	return (false);
}

/* ===================== Phase 7: Slot protocol ===================== */

#ifdef SERVER
/* Announce a committed Groove Action to every client that can see the player. */
void
HeroActions_MarkGrooveAction(entity player, int kind)
{
	if (!player) return;
	ncPlayer pl = (ncPlayer)player;
	pl.m_heroGrooveActionSequence++;
	pl.m_heroGrooveActionKind = kind;
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
	GrooveSlowmo_Start(pl);
}

void
HeroActions_RequestGrooveRelease(entity player)
{
	if (!player) return;
	ncPlayer pl = (ncPlayer)player;
	if (!pl._isPlayer || pl.classname == "spectator" || pl.health <= 0
		|| pl.IsFakeSpectator() || pl.IsRealSpectator()) return;
	/* The Groove button again backs out of the Magnum zoom, keeping 25%. */
	if (HeroEXMagnum_Zoomed(pl)) {
		HeroEXMagnum_Cancel(pl, autocvar_ex_magnum_cancelKeep);
		return;
	}
	/* The boss's Gauge Action starts Rage Install early instead. */
	if (ArchInstall_GrooveRelease(pl)) return;
	/* Shift release is an automatic Groove-Z action only at full charge. */
	if (pl.m_heroGrooveType == HERO_GROOVE_EX) {
		if (pl.m_exMax <= 0 || pl.m_ex < pl.m_exMax) return;
	} else if (pl.m_heroGrooveType == HERO_GROOVE_DRIVE) {
		/* Drive: any charge left pays for it */
		if (pl.m_drive < HERO_DRIVE_PIP_COST) return;
	} else return;
	HeroActions_RequestSlot(pl, 0, "groove");
}
#endif

void
HeroActions_RequestSlot(entity player, int slot, string context)
{
	ncPlayer pl;
	string key;
	string actionId;
	float now;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
#ifdef SERVER
	now = time;
	if (now < pl.m_heroActionNextTime) {
		if (autocvar_hero_actions_debug) {
			print("[hero_actions] slot rate-limited\n");
		}
		return;
	}

	if (slot < 0 || slot > 2) {
		return;
	}
	if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC) || pl.m_archMove) {
		return;
	}
	if (!STRING_SET(context)) {
		context = "normal";
	}

	/* Resolve whitelisted action from hero def only — never from client. */
	if (context == "groove") {
		if (slot == 0) key = "groove_action_z";
		else if (slot == 1) key = "groove_action_x";
		else key = "groove_action_c";
	} else {
		if (slot == 0) key = "groove_normal_action_z";
		else if (slot == 1) key = "groove_normal_action_x";
		else key = "groove_normal_action_c";
	}

	actionId = pl.GetDefString(key);
	if (!STRING_SET(actionId)) {
		if (autocvar_hero_actions_debug) {
			print(sprintf("[hero_actions] empty action slot=%d ctx=%s\n", slot, context));
		}
		return;
	}

	/* Whitelist */
	if (actionId != "drive_pulse" && actionId != "ex_pulse" && actionId != "double_laser"
	    && !HeroEX_IsMove(actionId)) {
		if (autocvar_hero_actions_debug) {
			print(sprintf("[hero_actions] rejected action '%s'\n", actionId));
		}
		return;
	}

	if (!HeroActions_CanUseAction(pl, actionId)) {
		return;
	}

	if (actionId == "double_laser") {
		HeroDoubleLaser_Fire(pl);
		return;
	}
	if (HeroEX_IsMove(actionId)) {
		HeroEX_Fire(pl, actionId);
		return;
	}

	if (actionId == "drive_pulse") {
		if (!HeroActions_SpendDrive(pl, 200)) {
			return;
		}
		pl.AddVelocity(anglesToForward(pl.v_angle) * 320);
		HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_DRIVE_PULSE);
	} else if (actionId == "ex_pulse") {
		if (!HeroActions_SpendEX(pl, pl.m_exMax)) {
			return;
		}
		if (pl.health < pl.max_health) {
			pl.SetHealth(min(pl.max_health, pl.health + 1));
		}
		HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_EX_PULSE);
	}

	pl.m_heroActionNextTime = now + 0.35;

	if (autocvar_hero_actions_debug) {
		print(sprintf("[hero_actions] ran '%s' slot=%d ctx=%s\n",
			actionId, slot, context));
	}
#endif
}

/* Use the same thresholds for banked melee and native ability pips. */
int
Juliet_StoredStage(float charge)
{
	if (charge >= 0.85f) return 3i;
	if (charge >= 0.55f) return 2i;
	if (charge >= 0.25f) return 1i;
	return 0i;
}

int
Juliet_ChargePercent(float charge)
{
	return (int)floor(bound(0, charge, 1) * 100);
}

#ifdef CLIENT
void
HeroActions_PublishHud(entity player)
{
	ncPlayer pl;
	int speed;

	if (!player) {
		return;
	}

	pl = (ncPlayer)player;
	/* Publish from the predicted CSQC player; these values change per-frame. */
	/* Horizontal Quake units/sec (same scale as classic speedometers). */
	speed = floor(sqrt(pl.velocity[0] * pl.velocity[0] + pl.velocity[1] * pl.velocity[1]));
	cvar_set("webcore_hud_speed", itos(speed));
	bool juliet = pl.declclass == "hero_juliet";
	cvar_set("webcore_hud_charges", itos(juliet ? Juliet_StoredStage(pl.m_julietStoredCharge) : pl.m_stilettoGrappleCharges));
	/* Juliet uses the ammo readout for charge. Native HUDs without an
	 * ability percentage show the bank in the smaller reserve slot. */
	if (juliet) {
		cvar_set("webcore_hud_clip", itos(Juliet_ChargePercent(pl.m_julietChargeLevel)));
		cvar_set("webcore_hud_ammo_max", itos(Juliet_ChargePercent(pl.m_julietStoredCharge)));
	} else if (pl.m_activeWeapon && pl.m_activeWeapon._isWeapon) {
		cvar_set("webcore_hud_clip", itos(pl.m_activeWeapon.GetClip()));
		cvar_set("webcore_hud_ammo_max", itos(pl.m_activeWeapon.GetClipSize()));
	} else {
		cvar_set("webcore_hud_clip", "0");
		cvar_set("webcore_hud_ammo_max", "0");
	}
	/* Vagrant's one knife: the shared throw/warpknife/melee cooldown, for the
	 * HUD's greyed-out counter and its timer */
	cvar_set("webcore_hud_knife_cooldown", ftos(HeroActions_VagrantKnifeWait(pl)));
	cvar_set("webcore_hud_health", itos(floor(pl.health)));
	/* max_health is not networked to CSQC; the server mirrors it in a stat.
	 * Publishing the local field fought the HUD module over this cvar. */
	cvar_set("webcore_hud_health_max", itos(floor(getstatf(STAT_USER + 3))));
	cvar_set("webcore_hud_drive", ftos(pl.m_drive));
	cvar_set("webcore_hud_drive_max", ftos(pl.m_driveMax));
	cvar_set("webcore_hud_ex", ftos(pl.m_ex));
	cvar_set("webcore_hud_ex_max", ftos(pl.m_exMax));
	cvar_set("webcore_hud_guard", ftos(HeroActions_IsGuardActive(pl)));
	cvar_set("webcore_hud_guard_hp", ftos(pl.m_heroGuardHP));
	cvar_set("webcore_hud_guard_hp_max", ftos(pl.m_heroGuardHPMax));
	cvar_set("webcore_hud_groove", ftos(pl.m_heroGrooveType));
	cvar_set("webcore_hud_mode", ftos(pl.m_heroWeaponMode));
	/* ArchStiletto's grab stacks above the EX gauge; -1 hides them */
	cvar_set("webcore_hud_grab_stacks", pl.GetDefBool("arch_charge")
		? ftos(getplayerkeyfloat(pl.entnum - 1, ARCHGRAB_STACKKEY)) : "-1");
	/* "<sequence> <kind>" of the local player's last committed Groove
	 * Action (HERO_GROOVE_ACTION_*). The HUD plays its portrait cut-in
	 * when the sequence moves on; the first value it sees is adopted
	 * silently, so joining never replays an old action. */
	cvar_set("webcore_hud_groove_action", sprintf("%i %i",
		pl.m_heroGrooveActionSequence, pl.m_heroGrooveActionKind));
}
#endif
