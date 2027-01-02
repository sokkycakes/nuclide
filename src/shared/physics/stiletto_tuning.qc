/*
 * Stiletto prototype movement: wall contact/slide/jump, grapple tuning,
 * air dodge + air stall, short parry window. Constants live here (no decl
 * tuning layer).
 *
 * Input model:
 *   INPUT_JUMP (jump) is the context-sensitive air button. While airborne and
 *   off a wall, a fresh jump press performs an air dash (if there is movement
 *   wish) or an air stall (if not). On a wall, the jump press is consumed by
 *   the wall jump instead, so dash/stall do not fire.
 *
 *   INPUT_STILETTO_DASH (MOUSE4) is now a held "acro" modifier (shift-style),
 *   not a standalone action. While it is held:
 *     - wall jump launches at a fixed steep upward angle;
 *     - air dash (with movement wish) angles diagonally downward;
 *     - jump with no movement wish becomes a drop dash (straight down).
 */

#define STILETTO_GRAPPLE_PULL			600.0f
#define STILETTO_GRAPPLE_CHARGE_MAX		3
#define STILETTO_GRAPPLE_RECHARGE_GROUNDED	1.2f
#define STILETTO_GRAPPLE_RECHARGE_AIRBORNE	1.2f
#define STILETTO_GRAPPLE_RECHARGE_WALL		2.0f
#define STILETTO_GRAPPLE_HOP_FORWARD		480.0f
#define STILETTO_GRAPPLE_HOP_UP			315.0f

// Godot snaps when we get within ~0.5m of the anchor point.
#define STILETTO_GRAPPLE_SNAP_DIST_QUAKE	20.0f

#define STILETTO_GRAPPLE_METERS_TO_QUAKE	39.37008f
#define STILETTO_GRAPPLE_MAX_DIST_METERS	30.0f
#define STILETTO_GRAPPLE_HOOK_SPEED_MS		40.0f
#define STILETTO_GRAPPLE_SPEED_LO_MS		5.0f
#define STILETTO_GRAPPLE_SPEED_HI_MS		20.0f
#define STILETTO_GRAPPLE_DIST_MULT_MAX		2.0f

#define STILETTO_WALL_PROBE			40.0f
#define STILETTO_WALL_CONTACT_DIST		14.0f
#define STILETTO_WALL_FAN_DIRS			12
#define STILETTO_WALL_MAX_Z_NORMAL		0.35f
#define STILETTO_WALL_ORIGIN_VEL_SCALE		0.018f
#define STILETTO_WALL_ORIGIN_VEL_CAP		10.0f
#define STILETTO_WALL_VEL_BLEND_MIN		64.0f
#define STILETTO_WALL_CLING_GRAV_SCALE		0.5f
#define STILETTO_WALL_JUMP_HORIZ		260.0f
#define STILETTO_WALL_JUMP_UP			240.0f
#define STILETTO_WALL_JUMP_COOLDOWN		0.22f

/* acro modifier (MOUSE4 held): fixed steep launch off the wall, applied as an
 * override so the takeoff angle is consistent regardless of incoming speed. */
#define STILETTO_WALL_JUMP_ACRO_HORIZ		140.0f
#define STILETTO_WALL_JUMP_ACRO_UP		360.0f
#define STILETTO_WALL_SLIDE_MAX_FALL		420.0f
#define STILETTO_WALL_CLING_MAX_FALL		140.0f

#define STILETTO_AIR_DASH_SPEED			440.0f
#define STILETTO_MAX_AIR_DODGES			1.0f
#define STILETTO_MAX_AIR_STALLS			1.0f
#define STILETTO_AIR_MOVE_INPUT_THRESH		8.0f

/* acro modifier (MOUSE4 held): air dash angles downward (vertical velocity is
 * overridden so the dive angle is consistent), and a no-movement jump becomes a
 * drop dash straight down. */
#define STILETTO_AIR_DASH_DOWN_SPEED		300.0f
#define STILETTO_DROP_DASH_SPEED		600.0f

/* Air dash is a purely additive impulse that exists for only an extremely short
 * time. The dash velocity (dodgeDir * STILETTO_AIR_DASH_SPEED) is added to the
 * current velocity, then that same contribution is bled back out linearly over
 * STILETTO_AIR_DASH_ADD_TIME. This is independent of ground/run speed caps: it
 * just shifts your position and ekes a little distance, then leaves your
 * underlying velocity (and air control) untouched, so it can't stack speed. */
#define STILETTO_AIR_DASH_ADD_TIME		0.5f

#define STILETTO_AIR_STALL_TIME			0.2f
#define STILETTO_AIR_STALL_GRAV_SCALE		0.0f

#define STILETTO_PARRY_TIME			0.28f

/* Wall stick: airborne against a wall you cling and slide slowly (half
 * gravity, 140u/s fall cap, pulled back to the wall) with no button held.
 * This used to need crouch held; crouch is now the faster slide down. Jump
 * kicks off, steering away from the wall lets go. Heroes opt out with
 * "stiletto_no_wallstick" "1". */
bool
Stiletto_WallStickActive(entity e, int buttons, vector moveWish)
{
	ncPlayer pl = (ncPlayer)e;
	vector n;
	vector wish;

	if (!(pl.m_nuclideFlags & VFL_STILETTO_WALL) || (pl.flags & FL_ONGROUND)) {
		return false;
	}
	if (pl.m_nuclideFlags & (VFL_WALLDROP | VFL_WALLRUN | VFL_WARP_CLING)) {
		return false;
	}
	if (buttons & INPUT_CROUCH) {
		return false;
	}
	/* don't cancel the push-off of a wall jump that just happened */
	if (pl.m_stilettoWallJumpCooldown > 0.0f) {
		return false;
	}
	if (pl.GetDefFloat("stiletto_no_wallstick")) {
		return false;
	}

	n = pl.m_stilettoWallNorm;
	n[2] = 0.0f;
	if (vlen(n) < 0.125f) {
		return false;
	}
	n = normalize(n);

	makevectors([0, input_angles[1], 0]);
	wish = (v_forward * moveWish[0]) + (v_right * moveWish[1]);
	wish[2] = 0.0f;
	if (vlen(wish) >= 8.0f && (normalize(wish) * n) > 0.5f) {
		return false;	/* steering away from the wall lets go */
	}
	return true;
}

void
Stiletto_ApplyMoveTuning(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	float addMag;
	float step;
	vector addDelta;
	/* Stuns cancel all ability gravity/impulse modifiers. */
	if (pl.m_stilettoPunishState) return;

	if ((pl.m_nuclideFlags & VFL_WARP_CLING) && pl.m_stilettoAirStallTime > 0.0f) {
		pl.gravity = 0.0f;
		pl.velocity = g_vec_null;
		return;
	}

	if (pl.m_stilettoAirStallTime > 0.0f) {
		pl.gravity *= STILETTO_AIR_STALL_GRAV_SCALE;
		
		/* Godot-style: completely nullify downward velocity during stall */
		if (pl.velocity[2] < 0.0f) {
			pl.velocity[2] = 0.0f;
		}
	}

	/* air dash bleed: remove the additive dash contribution over a very short
	 * window, so the dash is a brief positional shift rather than a permanent
	 * speed add. This subtracts only the dash's own impulse and never references
	 * run-speed caps, leaving the player's underlying velocity / air control
	 * intact. (Air dash is single-charge per airtime, so the stored contribution
	 * is never clobbered mid-bleed.) */
	if (pl.m_stilettoDashAddVel != g_vec_null) {
		/* Collision response (PMoveCustom_Rebound) may have already removed
		 * components of the dash impulse from velocity (e.g. when dashing into
		 * a wall). Clip the stored additive velocity per axis so the bleed does
		 * not subtract components that are no longer present — which would
		 * reverse the player away from the wall for the entire bleed window. */
		if (pl.m_stilettoDashAddVel[0] > 0.0f && pl.velocity[0] <= 0.0f) {
			pl.m_stilettoDashAddVel[0] = 0.0f;
		} else if (pl.m_stilettoDashAddVel[0] < 0.0f && pl.velocity[0] >= 0.0f) {
			pl.m_stilettoDashAddVel[0] = 0.0f;
		}
		if (pl.m_stilettoDashAddVel[1] > 0.0f && pl.velocity[1] <= 0.0f) {
			pl.m_stilettoDashAddVel[1] = 0.0f;
		} else if (pl.m_stilettoDashAddVel[1] < 0.0f && pl.velocity[1] >= 0.0f) {
			pl.m_stilettoDashAddVel[1] = 0.0f;
		}

		addMag = vlen(pl.m_stilettoDashAddVel);

		/* reduced gravity that decays back to normal alongside the dash bleed.
		 * remaining frac drives a lerp from 0.3→1.0 over the dash window. */
		pl.gravity *= 0.3f + (0.7f * bound(0.0f,
		    1.0f - addMag / STILETTO_AIR_DASH_SPEED, 1.0f));

		step = (STILETTO_AIR_DASH_SPEED / STILETTO_AIR_DASH_ADD_TIME) * input_timelength;

		if (addMag <= 0.0f || step >= addMag) {
			/* final frame: subtract whatever remains */
			pl.velocity -= pl.m_stilettoDashAddVel;
			pl.m_stilettoDashAddVel = g_vec_null;
		} else {
			addDelta = pl.m_stilettoDashAddVel * (step / addMag);
			pl.velocity -= addDelta;
			pl.m_stilettoDashAddVel -= addDelta;
		}
	}

	if (Stiletto_WallStickActive(pl, input_buttons, input_movevalues)) {
		pl.gravity *= STILETTO_WALL_CLING_GRAV_SCALE;
	}
}

float
Stiletto_GrapplePullSpeed(void)
{
	return (STILETTO_GRAPPLE_PULL);
}

float
Stiletto_GrappleMaxRange(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	float horiz;
	float t;
	float mult;
	float base;

	base = STILETTO_GRAPPLE_MAX_DIST_METERS * STILETTO_GRAPPLE_METERS_TO_QUAKE;

	if (pl.flags & FL_ONGROUND) {
		return (base);
	}

	horiz = sqrt(pl.velocity[0] * pl.velocity[0] + pl.velocity[1] * pl.velocity[1]);
	if (horiz <= STILETTO_GRAPPLE_SPEED_LO_MS * STILETTO_GRAPPLE_METERS_TO_QUAKE) {
		return (base);
	}

	if (horiz >= STILETTO_GRAPPLE_SPEED_HI_MS * STILETTO_GRAPPLE_METERS_TO_QUAKE) {
		return (base * STILETTO_GRAPPLE_DIST_MULT_MAX);
	}

	t = (horiz - STILETTO_GRAPPLE_SPEED_LO_MS * STILETTO_GRAPPLE_METERS_TO_QUAKE) /
	    (STILETTO_GRAPPLE_SPEED_HI_MS * STILETTO_GRAPPLE_METERS_TO_QUAKE -
	     STILETTO_GRAPPLE_SPEED_LO_MS * STILETTO_GRAPPLE_METERS_TO_QUAKE);
	mult = 1.0f + (STILETTO_GRAPPLE_DIST_MULT_MAX - 1.0f) * t;
	return (base * mult);
}

void
Stiletto_Grapple_CheckFlyingMiss(entity e)
{
#ifdef SERVER
	ncPlayer pl = (ncPlayer)e;
	ncActor act = (ncActor)pl;
	entity hk;
	float maxR;
	float rope;

	if (pl.m_pmoveHookVelocity != g_vec_null) {
		return;
	}

	hk = act.m_hook;
	if (hk == __NULL__) {
		return;
	}

	maxR = Stiletto_GrappleMaxRange(pl);
	rope = vlen(hk.origin - pl.GetEyePos());
	if (rope > maxR * 1.05f) {
		Grapple_Clear(pl);
	}
#endif
}

void
Stiletto_GrappleHop(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	vector anchor;
	vector rope;
	vector fwd;
	vector dir;
	float dist;

	if (pl.m_stilettoGrappleHeld) {
		return;
	}

#ifdef SERVER
	ncActor act = (ncActor)pl;

	if (act.m_hook == __NULL__ && pl.m_pmoveHookVelocity == g_vec_null) {
		return;
	}

	anchor = pl.m_pmoveHookVelocity;
	if (act.m_hook != __NULL__) {
		anchor = act.m_hook.origin;
	}
#else
	if (pl.m_pmoveHookVelocity == g_vec_null) {
		return;
	}

	anchor = pl.m_pmoveHookVelocity;
#endif

	rope = anchor - pl.origin;
	dist = vlen(rope);
	if (dist < 1.0f) {
		rope = anglesToForward(pl.v_angle);
	} else {
		rope = rope * (1.0f / dist);
	}

	fwd = anglesToForward(pl.v_angle);
	dir = normalize(fwd * 0.55f + rope * 0.45f);
	pl.velocity += dir * STILETTO_GRAPPLE_HOP_FORWARD + [0, 0, STILETTO_GRAPPLE_HOP_UP];
	Stiletto_Combat_MarkTool(pl);
	pl.m_stilettoGrappleHeld = 0;
}

void
Stiletto_Server_GrappleRecharge(entity e)
{
#ifdef SERVER
	ncPlayer pl = (ncPlayer)e;
	float rechargeTime;
	int i;
	bool isGrounded;
	bool isOnWall;

	/* Check if all charges are full */
	if (pl.m_stilettoGrappleCharges >= STILETTO_GRAPPLE_CHARGE_MAX) {
		/* Reset all timers when full */
		for (i = 0; i < STILETTO_GRAPPLE_CHARGE_MAX; i++) {
			pl.m_stilettoGrappleChargeTimers[i] = 0.0f;
		}
		return;
	}

	/* Determine player state */
	isGrounded = (pl.flags & FL_ONGROUND) ? true : false;
	isOnWall = (pl.m_nuclideFlags & VFL_STILETTO_WALL) ? true : false;

	/* Wall recharge: only recharge up to 1 charge, takes 2 seconds.
	 * Grounded + wall-touch is still grounded — don't apply the wall penalty. */
	if (isOnWall && !isGrounded) {
		/* Reset midair flag when touching wall */
		pl.m_stilettoGrappleUsedInMidair = false;

		/* Only recharge the first charge slot if we have less than 1 charge */
		if (pl.m_stilettoGrappleCharges < 1) {
			if (pl.m_stilettoGrappleChargeTimers[0] > 0.0f) {
				/* Progress existing timer */
				pl.m_stilettoGrappleChargeTimers[0] -= input_timelength;
				if (pl.m_stilettoGrappleChargeTimers[0] <= 0.0f) {
					pl.m_stilettoGrappleChargeTimers[0] = 0.0f;
					if (pl.m_stilettoGrappleCharges < 1) {
						pl.m_stilettoGrappleCharges = 1;
					}
				}
			} else if (!pl.m_stilettoGrappleUsedInMidair) {
				/* Start recharging the first charge */
				pl.m_stilettoGrappleChargeTimers[0] = STILETTO_GRAPPLE_RECHARGE_WALL;
			}
		}
		/* Don't recharge other charges while on wall */
		for (i = 1; i < STILETTO_GRAPPLE_CHARGE_MAX; i++) {
			pl.m_stilettoGrappleChargeTimers[i] = 0.0f;
		}
	}
	/* Ground recharge: recharge each charge one by one */
	else if (isGrounded) {
		/* Reset midair flag when touching ground */
		pl.m_stilettoGrappleUsedInMidair = false;

		rechargeTime = STILETTO_GRAPPLE_RECHARGE_GROUNDED;
		for (i = 0; i < STILETTO_GRAPPLE_CHARGE_MAX; i++) {
			if (pl.m_stilettoGrappleChargeTimers[i] > 0.0f) {
				/* Progress existing timer */
				pl.m_stilettoGrappleChargeTimers[i] -= input_timelength;
				if (pl.m_stilettoGrappleChargeTimers[i] <= 0.0f) {
					pl.m_stilettoGrappleChargeTimers[i] = 0.0f;
					if (pl.m_stilettoGrappleCharges < STILETTO_GRAPPLE_CHARGE_MAX) {
						pl.m_stilettoGrappleCharges += 1;
					}
				}
			} else if (pl.m_stilettoGrappleCharges <= i && !pl.m_stilettoGrappleUsedInMidair) {
				/* Start recharging this charge slot if we need it */
				bool canStart = false;
				if (i == 0) {
					canStart = true;
				} else if (i > 0) {
					/* Previous charge must be done and we must have at least i charges */
					canStart = (pl.m_stilettoGrappleChargeTimers[i - 1] <= 0.0f) && (pl.m_stilettoGrappleCharges >= i);
				}

				if (canStart) {
					pl.m_stilettoGrappleChargeTimers[i] = rechargeTime;
				}
			}
		}
	}
	/* In midair: progress existing timers but don't start new ones if grapple was used in midair */
	else {
		rechargeTime = STILETTO_GRAPPLE_RECHARGE_AIRBORNE;
		for (i = 0; i < STILETTO_GRAPPLE_CHARGE_MAX; i++) {
			if (pl.m_stilettoGrappleChargeTimers[i] > 0.0f) {
				/* Progress existing timer even in midair */
				pl.m_stilettoGrappleChargeTimers[i] -= input_timelength;
				if (pl.m_stilettoGrappleChargeTimers[i] <= 0.0f) {
					pl.m_stilettoGrappleChargeTimers[i] = 0.0f;
					if (pl.m_stilettoGrappleCharges < STILETTO_GRAPPLE_CHARGE_MAX) {
						pl.m_stilettoGrappleCharges += 1;
					}
				}
			}
		}
	}
#endif
}

void
Stiletto_OnPhysicsStart(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (pl.flags & FL_ONGROUND) {
		if (pl.GetDefFloat("stiletto_air_dodge")) {
			pl.m_stilettoAirDodgeCharges = STILETTO_MAX_AIR_DODGES;
		} else {
			pl.m_stilettoAirDodgeCharges = 0.0f;
		}
		if (pl.GetDefFloat("stiletto_air_stall")) {
			pl.m_stilettoAirStallCharges = STILETTO_MAX_AIR_STALLS;
		} else {
			pl.m_stilettoAirStallCharges = 0.0f;
		}
		if (pl.GetDefFloat("stiletto_double_jump")) {
			pl.m_stilettoDoubleJumpCharges = 1.0f;
		} else {
			pl.m_stilettoDoubleJumpCharges = 0.0f;
		}
		pl.m_stilettoAirTime = 0.0f;
	} else {
		pl.m_stilettoAirTime += input_timelength;
	}
}

/* Called after the physics step when the player first leaves the ground (jump / fall).
 * Resets elapsed airborne duration so later commands accumulate via input_timelength. */
void
Stiletto_LeaveGround(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	pl.m_stilettoAirTime = 0.0f;
}

void
Stiletto_ParryWindow(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (pl.m_stilettoParryTime <= 0.0f) {
		pl.RemoveVFlags(VFL_STILETTO_PARRY);
	}

	if ((input_buttons & INPUT_RELOAD) && !(pl.m_stilettoPrevButtons & INPUT_RELOAD)) {
		pl.m_stilettoParryTime = STILETTO_PARRY_TIME;
		pl.AddVFlags(VFL_STILETTO_PARRY);
	}
}

void
Stiletto_UpdateWallState(entity e, vector moveWish)
{
	ncPlayer pl = (ncPlayer)e;
	vector wish;
	vector velFlat;
	vector start;
	vector end;
	vector dir;
	vector bestNorm;
	float baseYaw;
	float bestFrac;
	float y;
	float nz;
	float vb;
	float hitDist;
	int i;

	/* Keep warpknife wall cling pinned to the wall until its timer expires. */
	if ((pl.m_nuclideFlags & VFL_WARP_CLING) && pl.m_stilettoAirStallTime > 0.0f
	    && vlen(pl.m_stilettoWallNorm) > 0.0625f) {
		pl.AddVFlags(VFL_STILETTO_WALL);
		return;
	}

	pl.RemoveVFlags(VFL_STILETTO_WALL);
	pl.m_stilettoWallNorm = g_vec_null;

	if (pl.GetMovetype() != MOVETYPE_WALK) {
		return;
	}

	if (pl.waterlevel != WATERLEVEL_OUTSIDE) {
		return;
	}

#ifdef SERVER
	if (((ncActor)pl).m_hook != __NULL__ || pl.m_pmoveHookVelocity != g_vec_null) {
#else
	if (pl.m_pmoveHookVelocity != g_vec_null) {
#endif
		return;
	}

	makevectors(input_angles);
	wish = (v_forward * moveWish[0]) + (v_right * moveWish[1]);
	wish[2] = 0.0f;

	if (vlen(wish) < 8.0f) {
		wish = v_forward;
		wish[2] = 0.0f;
		if (vlen(wish) > 0.125f) {
			wish = normalize(wish);
		} else {
			wish = [1, 0, 0];
		}
	} else {
		wish = normalize(wish);
	}

	velFlat = pl.velocity;
	velFlat[2] = 0.0f;

	if (vlen(velFlat) >= STILETTO_WALL_VEL_BLEND_MIN) {
		wish = normalize(wish * 0.55f + normalize(velFlat) * 0.45f);
	}

	baseYaw = vectoyaw(wish);

	start = pl.origin + [0, 0, 8];
	if (vlen(velFlat) > 4.0f) {
		dir = normalize(velFlat);
		vb = vlen(velFlat) * STILETTO_WALL_ORIGIN_VEL_SCALE;
		if (vb > STILETTO_WALL_ORIGIN_VEL_CAP) {
			vb = STILETTO_WALL_ORIGIN_VEL_CAP;
		}
		/* don't let the lead push the probe origin into the wall we're
		 * pressed against (every fan trace would then start solid) */
		tracebox(start, pl.mins, pl.maxs, start + dir * vb, MOVE_NORMAL, pl);
		start = trace_endpos;
	}

	bestFrac = 2.0f;
	bestNorm = g_vec_null;

	for (i = 0; i < STILETTO_WALL_FAN_DIRS; i++) {
		y = baseYaw + ((float)i * (360.0f / (float)STILETTO_WALL_FAN_DIRS));
		makevectors([0, y, 0]);
		dir = v_forward;
		dir[2] = 0.0f;
		if (vlen(dir) < 0.0625f) {
			continue;
		}
		dir = normalize(dir);
		end = start + dir * STILETTO_WALL_PROBE;
		tracebox(start, pl.mins, pl.maxs, end, MOVE_NORMAL, pl);
		if (trace_fraction >= 1.0f) {
			continue;
		}
		nz = fabs(trace_plane_normal[2]);
		if (nz >= STILETTO_WALL_MAX_Z_NORMAL) {
			continue;
		}
		if (trace_fraction < bestFrac) {
			bestFrac = trace_fraction;
			bestNorm = trace_plane_normal;
		}
	}

	if (bestFrac >= 1.0f || vlen(bestNorm) < 0.0625f) {
		return;
	}

	hitDist = bestFrac * STILETTO_WALL_PROBE;
	if (hitDist > STILETTO_WALL_CONTACT_DIST) {
		return;
	}

	pl.m_stilettoWallNorm = bestNorm;
	pl.AddVFlags(VFL_STILETTO_WALL);
}

/* Command IDs stay distinct after a rejected prediction; bots/unsequenced
 * movement use a counter. Physics only records state, never spawns render FX. */
static void
Stiletto_MarkAirEcho(ncPlayer pl, int kind)
{
    if (input_sequence > 0) {
        pl.m_stilettoEchoSequence = (int)input_sequence;
    } else {
        pl.m_stilettoEchoSequence++;
    }
    pl.m_stilettoEchoKind = kind;
}

void
Stiletto_PmGunjumpAir(entity e, int curButtons, vector moveWish)
{
	ncPlayer pl = (ncPlayer)e;
	float horiz;
	float acro;
	vector dodgeDir;
	vector fwd;
	vector right;

	if (pl.flags & FL_ONGROUND) {
		return;
	}

	if (pl.waterlevel != WATERLEVEL_OUTSIDE) {
		return;
	}

	/* on a wall or locked in warpknife wall cling: no air dash/stall */
	if (pl.m_nuclideFlags & (VFL_STILETTO_WALL | VFL_WARP_CLING)) {
		return;
	}

	/* jump is now the context-sensitive air button (fresh press only) */
	if (!(curButtons & INPUT_JUMP)) {
		return;
	}

	if (pl.m_stilettoPrevButtons & INPUT_JUMP) {
		return;
	}

#ifdef SERVER
	if (((ncActor)pl).m_hook != __NULL__ || pl.m_pmoveHookVelocity != g_vec_null) {
#else
	if (pl.m_pmoveHookVelocity != g_vec_null) {
#endif
		return;
	}

	/* MOUSE4 held = acro modifier (no edge requirement, it is a held shift) */
	acro = (curButtons & INPUT_STILETTO_DASH) ? 1.0f : 0.0f;

	horiz = sqrt(moveWish[0] * moveWish[0] + moveWish[1] * moveWish[1]);

	if (horiz > STILETTO_AIR_MOVE_INPUT_THRESH
	    && pl.m_stilettoAirDodgeCharges >= 1.0f
	    && pl.m_julietOrbDebuffTime <= 0.0f && pl.m_stilettoSnareInside <= 0.0f) {
		makevectors(input_angles);
		fwd = v_forward;
		right = v_right;
		fwd[2] = 0.0f;
		right[2] = 0.0f;

		if (vlen(fwd) > 0.125f) {
			fwd = normalize(fwd);
		} else {
			fwd = g_vec_null;
		}

		if (vlen(right) > 0.125f) {
			right = normalize(right);
		} else {
			right = g_vec_null;
		}

		dodgeDir = (fwd * moveWish[0]) + (right * moveWish[1]);
		dodgeDir[2] = 0.0f;

		if (vlen(dodgeDir) >= 0.125f) {
			pl.m_stilettoAirDodgeCharges -= 1.0f;
			Stiletto_MarkAirEcho(pl, 1);

#ifdef SERVER
			pl.StartSoundDef("Player.AirDash", CHAN_AUTO, true);
#endif

			dodgeDir = normalize(dodgeDir);
			pl.m_stilettoDashAddVel = dodgeDir * STILETTO_AIR_DASH_SPEED;
			pl.m_stilettoDashAddVel[2] = 0.0f;
			pl.velocity += pl.m_stilettoDashAddVel;
			Stiletto_Combat_MarkTool(pl);

			if (acro) {
				pl.velocity[2] = -STILETTO_AIR_DASH_DOWN_SPEED;
			}
			return;
		}
	} else if (horiz <= STILETTO_AIR_MOVE_INPUT_THRESH
	    && pl.m_stilettoAirStallCharges >= 1.0f
	    && pl.m_julietOrbDebuffTime <= 0.0f && pl.m_stilettoSnareInside <= 0.0f) {
		pl.m_stilettoAirStallCharges -= 1.0f;
		Stiletto_MarkAirEcho(pl, acro ? 1 : 2);
		Stiletto_Combat_MarkTool(pl);

		if (acro) {
#ifdef SERVER
			pl.StartSoundDef("Player.AirDash", CHAN_AUTO, true);
#endif
			pl.velocity[0] = 0.0f;
			pl.velocity[1] = 0.0f;
			pl.velocity[2] = -STILETTO_DROP_DASH_SPEED;
		} else {
#ifdef SERVER
			pl.StartSoundDef("Player.AirStall", CHAN_AUTO, true);
#endif
			pl.m_stilettoAirStallTime = STILETTO_AIR_STALL_TIME;
		}
		return;
	}

	/* An EX snare grounds them: no double jump either (HeroEXActions.qc). */
	if (pl.GetDefFloat("stiletto_double_jump")
	    && pl.m_stilettoDoubleJumpCharges >= 1.0f && pl.m_stilettoSnareInside <= 0.0f) {
		float jumpH = 270.0f;
		float defJumpH;

		pl.m_stilettoDoubleJumpCharges -= 1.0f;
		if (pl.m_pmoveVars && pl.m_pmoveVars.pm_jumpheight > 0.0f) {
			jumpH = pl.m_pmoveVars.pm_jumpheight;
		}
		defJumpH = pl.GetDefFloat("stiletto_double_jump_height");
		if (defJumpH > 0.0f) {
			jumpH = defJumpH;
		}
		if (pl.velocity[2] < jumpH) {
			pl.velocity[2] = jumpH;
		}
#ifdef SERVER
		pl.StartSoundDef("Player.Jump", CHAN_BODY, true);
#endif
	}
}

void
Stiletto_WallJump(entity e, int curButtons)
{
	ncPlayer pl = (ncPlayer)e;
	vector away;
	float along;

	if (!(pl.m_nuclideFlags & VFL_STILETTO_WALL)) {
		return;
	}

	/* Cannot jump off the wall while locked in warpknife wall cling. */
	if (pl.m_nuclideFlags & VFL_WARP_CLING) {
		return;
	}

	if (pl.flags & FL_ONGROUND) {
		return;
	}

	if (pl.m_stilettoWallJumpCooldown > 0.0f) {
		return;
	}

	if (!(curButtons & INPUT_JUMP)) {
		return;
	}

	if (pl.m_stilettoPrevButtons & INPUT_JUMP) {
		return;
	}

	away = pl.m_stilettoWallNorm;
	away[2] = 0.0f;
	if (vlen(away) < 0.125f) {
		return;
	}
	away = normalize(away);

	if (curButtons & INPUT_STILETTO_DASH) {
		/* acro modifier: fixed steep upward launch, applied as an override so
		 * the takeoff angle is consistent regardless of incoming velocity */
		pl.velocity[0] = away[0] * STILETTO_WALL_JUMP_ACRO_HORIZ;
		pl.velocity[1] = away[1] * STILETTO_WALL_JUMP_ACRO_HORIZ;
		pl.velocity[2] = STILETTO_WALL_JUMP_ACRO_UP;
	} else {
		along = (pl.velocity[0] * away[0]) + (pl.velocity[1] * away[1]);
		if (along < 0.0f) {
			pl.velocity[0] -= away[0] * along;
			pl.velocity[1] -= away[1] * along;
		}

		pl.velocity += away * STILETTO_WALL_JUMP_HORIZ + [0, 0, STILETTO_WALL_JUMP_UP];
	}

	pl.flags &= ~FL_ONGROUND;
	pl.m_stilettoWallJumpCooldown = STILETTO_WALL_JUMP_COOLDOWN;
	pl.RemoveVFlags(VFL_STILETTO_WALL);
	pl.m_stilettoWallNorm = g_vec_null;
	pl.StartSoundDef("Player.WallJump", CHAN_AUTO, true);
}

void
Stiletto_WallSlidePostMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	float cap;
	vector wallNorm;
	vector velFlat;
	float awayDot;
	bool stick;
	if (pl.m_stilettoPunishState) return;

	if (!(pl.m_nuclideFlags & VFL_STILETTO_WALL)) {
		return;
	}

	/* Pin velocity to zero while locked in warpknife wall cling. */
	if ((pl.m_nuclideFlags & VFL_WARP_CLING) && pl.m_stilettoAirStallTime > 0.0f) {
		pl.velocity = g_vec_null;
		return;
	}

	/* the wall drop owns the fall speed; the wall run caps its own */
	if (pl.m_nuclideFlags & (VFL_WALLDROP | VFL_WALLRUN)) {
		return;
	}

	cap = STILETTO_WALL_SLIDE_MAX_FALL;
	stick = Stiletto_WallStickActive(pl, input_buttons, input_movevalues);
	if (stick) {
		cap = STILETTO_WALL_CLING_MAX_FALL;
	}
	/* Stick to the wall while clinging, and while crouch-sliding down it.
	 * Not right after a wall jump, which would cancel the kick. */
	if (stick || ((input_buttons & INPUT_CROUCH) && pl.m_stilettoWallJumpCooldown <= 0.0f
	    && !(pl.flags & FL_ONGROUND))) {
		/* Pull back toward the wall: cancel motion away from it */
		wallNorm = pl.m_stilettoWallNorm;
		wallNorm[2] = 0.0f;
		
		if (vlen(wallNorm) > 0.125f) {
			wallNorm = normalize(wallNorm);
			
			/* Get horizontal velocity */
			velFlat = pl.velocity;
			velFlat[2] = 0.0f;
			
			/* Check if moving away from wall */
			awayDot = (velFlat[0] * wallNorm[0]) + (velFlat[1] * wallNorm[1]);
			
			/* If moving away from wall, cancel that component */
			if (awayDot > 0.0f) {
				pl.velocity[0] -= wallNorm[0] * awayDot;
				pl.velocity[1] -= wallNorm[1] * awayDot;
			}
		}
	}

	if (pl.velocity[2] < -cap) {
		pl.velocity[2] = -cap;
	}
}

void
Stiletto_EndPhysicsFrame(entity e, int curButtons)
{
	ncPlayer pl = (ncPlayer)e;

	pl.m_stilettoWallJumpCooldown = max(0.0f, pl.m_stilettoWallJumpCooldown - input_timelength);
	pl.m_limbDisarmTime = max(0.0f, pl.m_limbDisarmTime - input_timelength);
	pl.m_archEscapeLock = max(0.0f, pl.m_archEscapeLock - input_timelength);
	pl.m_limbSlowTime = max(0.0f, pl.m_limbSlowTime - input_timelength);
	pl.m_stilettoParryTime = max(0.0f, pl.m_stilettoParryTime - input_timelength);
	pl.m_stilettoAirStallTime = max(0.0f, pl.m_stilettoAirStallTime - input_timelength);
	if ((pl.m_nuclideFlags & VFL_WARP_CLING)
	    && (pl.m_stilettoAirStallTime <= 0.0f || (pl.flags & FL_ONGROUND))) {
		pl.RemoveVFlags(VFL_WARP_CLING);
	}
	pl.m_stilettoLungeCooldown = max(0.0f, pl.m_stilettoLungeCooldown - input_timelength);
	/* Archstiletto: crouch starts the lunge charge, standing up cancels it. */
	Archstiletto_CrouchChargeFrame(pl);
	if (pl.m_stilettoLungeCharging) {
		/* Vanish Install (arch_install.qc) charges the lunge faster. */
		pl.m_stilettoLungeCharge = min(STILETTO_LUNGE_CHARGE_TIME,
			pl.m_stilettoLungeCharge + input_timelength * ArchInstall_LungeChargeScale(pl));
	}

	ArchCharge_EndFrame(pl);

	pl.m_stilettoPrevButtons = curButtons;
}

void
Stiletto_Lunge_Clear(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	pl.m_stilettoLungeCharging = 0;
	pl.m_stilettoLungeCharge = 0.0f;
	pl.m_stilettoLungeSeqStrength = 0.0f;
	pl.m_stilettoLungeFlight = 0;
	pl.m_stilettoLungeLaunch = 0;
	pl.m_stilettoLungeQuickTime = 0.0f;
}

void
Stiletto_Lunge_RequestLaunch(entity e, float strength)
{
	ncPlayer pl = (ncPlayer)e;

	if (strength < STILETTO_LUNGE_MIN_STRENGTH) {
		strength = STILETTO_LUNGE_MIN_STRENGTH;
	}
	if (strength > 1.0f) {
		strength = 1.0f;
	}

	pl.m_stilettoLungeSeqStrength = strength;
	pl.m_stilettoLungeLaunch = 1;
}

void
Stiletto_Lunge_PreMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	float speed;
	vector dir;

	if (pl.m_stilettoLungeCharging) {
		input_movevalues[0] *= STILETTO_LUNGE_MOVE_SCALE;
		input_movevalues[1] *= STILETTO_LUNGE_MOVE_SCALE;
	}

	if (!pl.m_stilettoLungeLaunch) {
		return;
	}

	makevectors(pl.v_angle);
	dir = v_forward;

	/* Quick lunge: fixed speed along the look direction, pitch limited so it
	 * stays a lunge rather than a launch, plus lift so it arcs. The fast part
	 * only lasts STILETTO_LUNGE_QUICK_TIME (see PostMove). */
	if (pl.m_stilettoLungeLaunch == STILETTO_LUNGE_LAUNCH_QUICK) {
		vector vel = dir * STILETTO_LUNGE_QUICK_SPEED;

		pl.m_stilettoLungeLaunch = 0;
		vel[2] = bound(-STILETTO_LUNGE_QUICK_SPEED * 0.5f, vel[2],
			STILETTO_LUNGE_QUICK_SPEED * 0.5f);
		if (pl.flags & FL_ONGROUND) {
			vel[2] = max(vel[2], 0.0f);
		}
		vel[2] += STILETTO_LUNGE_QUICK_LIFT;
		pl.velocity = vel;
		pl.m_stilettoLungeFlight = STILETTO_LUNGE_FLIGHT_QUICK;
		pl.m_stilettoLungeQuickTime = STILETTO_LUNGE_QUICK_TIME;
		pl.RemoveFlags(FL_ONGROUND);
		Stiletto_Combat_MarkTool(pl);
		return;
	}

	float powerScale = pl.m_stilettoLungeLaunch == STILETTO_LUNGE_LAUNCH_AIR ? 0.5f : 1.0f;
	pl.m_stilettoLungeLaunch = 0;
	pl.m_stilettoLungeQuickTime = 0.0f;
	speed = STILETTO_LUNGE_IMPULSE_MIN
	    + (STILETTO_LUNGE_IMPULSE_MAX - STILETTO_LUNGE_IMPULSE_MIN)
	    * pl.m_stilettoLungeSeqStrength;

	pl.velocity = dir * speed * powerScale;
	pl.m_stilettoLungeFlight = 1;
	pl.RemoveFlags(FL_ONGROUND);
	Stiletto_Combat_MarkTool(pl);
}

void
Stiletto_Lunge_PostMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!pl.m_stilettoLungeFlight && pl.m_stilettoLungeSeqStrength <= 0.0f) {
		return;
	}

	/* Quick lunge: once the burst runs out, bleed horizontal speed down to
	 * the carry speed so the arc stays mid range. */
	if (pl.m_stilettoLungeQuickTime > 0.0f) {
		pl.m_stilettoLungeQuickTime -= input_timelength;
		if (pl.m_stilettoLungeQuickTime <= 0.0f) {
			vector flat = [pl.velocity[0], pl.velocity[1], 0];
			float flatSpeed = vlen(flat);

			pl.m_stilettoLungeQuickTime = 0.0f;
			if (flatSpeed > STILETTO_LUNGE_QUICK_CARRY) {
				flat = flat * (STILETTO_LUNGE_QUICK_CARRY / flatSpeed);
				pl.velocity[0] = flat[0];
				pl.velocity[1] = flat[1];
			}
		}
	}

	/* Grounded: leave flight (no longer tool-punishable). Keep sequence
	 * strength only while wall-touching so wall re-lunge still works. */
	if (pl.flags & FL_ONGROUND) {
		pl.m_stilettoLungeFlight = 0;
		pl.m_stilettoLungeQuickTime = 0.0f;
		if (!(pl.m_nuclideFlags & VFL_STILETTO_WALL)) {
			pl.m_stilettoLungeSeqStrength = 0.0f;
		}
	}
}

#ifdef SERVER
void
Stiletto_FireGrapple(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!is.Player(pl)) {
		return;
	}

	ncAttack_SpawnDef("attack_stiletto_grapple_hook", (ncActor)pl);
	Stiletto_Combat_MarkTool(pl);
}

void
Stiletto_ReleaseGrapple(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!is.Player(pl)) {
		return;
	}

	if (pl.m_pmoveHookVelocity != g_vec_null) {
		Stiletto_GrappleHop(pl);
		Grapple_Clear(pl);
	}
}
#endif
