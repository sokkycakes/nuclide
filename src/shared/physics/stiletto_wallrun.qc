/*
 * Stiletto wall moves: Vagrant's warpknife wall cling actions, wall running,
 * crouch wall slide and the double-tap wall drop. Shared (predicted) code;
 * every field it touches is networked in PLAYER_STILETTO and rolled back.
 *
 * Warpknife wall cling (Smash-style). Warping onto a vertical wall pins
 * Vagrant flush against it (VFL_WARP_CLING, timer in m_stilettoAirStallTime)
 * with free look. No stun: jump and tool each start a 0.6s windup on the wall
 * (sokky, 2026-12-23), then:
 *   jump        wall kick: stronger than a normal wall jump, aimed where you
 *               look but never into the wall;
 *   hero tool   linear dash along the look vector (never into the wall).
 *               Constant speed, no gravity, then it hands a carry speed back.
 *               Dashing along a wall drops straight into a wall run.
 *   crouch      lets go into the crouch wall slide.
 *
 * Wall running (sokky, 2026-12-23) is the wall stick in stiletto_tuning.qc:
 * touching a wall in the air clings by itself (half gravity, 140u/s fall
 * cap, pulled to the wall), keeping horizontal speed along it. It used to
 * need crouch held.
 *   jump              kicks off (the normal wall jump);
 *   crouch held       slides down faster (420u/s cap), still on the wall;
 *   crouch double-tap drops straight down while staying on the wall.
 *
 * The first version's held-speed run (Titanfall-style start, speed held
 * along the wall, gravity fading back in) is still here but off: a hero
 * turns it on with "stiletto_speed_wallrun" "1".
 *
 * Heroes opt out of the wall stick with "stiletto_no_wallstick" "1".
 */

/* Vagrant cling kick: a normal wall jump is 260 out / 240 up. */
#define STILETTO_CLING_KICK_HORIZ		340.0f
#define STILETTO_CLING_KICK_UP			300.0f
/* how much the kick follows the look direction vs straight out of the wall */
#define STILETTO_CLING_KICK_LOOK_BLEND		0.65f

/* jump/tool on the cling wind up this long before the kick/dash fires */
#define STILETTO_CLING_WINDUP			0.6f
#define STILETTO_CLING_ACT_KICK			1
#define STILETTO_CLING_ACT_DASH			2
/* set by the warp: the tool must be let go before it can dash */
#define STILETTO_CLING_ACT_TOOLHELD		-1

#define STILETTO_CLING_DASH_SPEED		900.0f
#define STILETTO_CLING_DASH_TIME		0.22f
#define STILETTO_CLING_DASH_CARRY		560.0f

#define STILETTO_WALLRUN_MIN_SPEED		200.0f	/* horizontal along-wall speed to start */
#define STILETTO_WALLRUN_KEEP_SPEED		150.0f	/* run ends below this */
#define STILETTO_WALLRUN_SPEED			420.0f	/* speed the run eases toward */
#define STILETTO_WALLRUN_MAX_ENTRY		760.0f	/* dash/lunge entries are clamped here */
#define STILETTO_WALLRUN_ACCEL			700.0f	/* toward run speed while holding along */
#define STILETTO_WALLRUN_OVERSPEED_DECEL	260.0f	/* above run speed */
#define STILETTO_WALLRUN_NOINPUT_DECEL		600.0f	/* no move input along the wall */
#define STILETTO_WALLRUN_HEADON_DOT		0.8f	/* |vel . normal| above this = into the wall */
#define STILETTO_WALLRUN_WISH_ALONG		0.25f	/* wish . run direction needed */
#define STILETTO_WALLRUN_WISH_AWAY		0.6f	/* wish . normal above this detaches */
#define STILETTO_WALLRUN_FLOOR_CLEAR		28.0f	/* must be this far off the floor */
#define STILETTO_WALLRUN_ENTRY_LIFT		70.0f
#define STILETTO_WALLRUN_ENTRY_UP_KEEP		0.5f
#define STILETTO_WALLRUN_ENTRY_UP_MAX		220.0f
#define STILETTO_WALLRUN_FLAT_TIME		0.7f	/* near-weightless part of the run */
#define STILETTO_WALLRUN_FADE_TIME		0.8f	/* gravity fades back in over this */
#define STILETTO_WALLRUN_GRAV_START		0.12f
#define STILETTO_WALLRUN_GRAV_END		0.6f
#define STILETTO_WALLRUN_MAX_FALL		220.0f
#define STILETTO_WALLRUN_STICK			40.0f	/* push into the wall to follow curves */
#define STILETTO_WALLRUN_CORNER_DOT		0.7f	/* normal turned more than this = new wall */
#define STILETTO_WALLRUN_RELOCK_TIME		0.6f
#define STILETTO_WALLRUN_RELOCK_DOT		0.9f

#define STILETTO_WALL_TAP_WINDOW		0.3f
#define STILETTO_WALL_DROP_SPEED		750.0f
#define STILETTO_WALL_DROP_STICK		40.0f

static bool
Stiletto_WallMoves_Pressed(ncPlayer pl, int curButtons, int button)
{
	return ((curButtons & button) && !(pl.m_stilettoPrevButtons & button)) ? true : false;
}

static vector
Stiletto_WallMoves_FlatNormal(ncPlayer pl)
{
	vector n = pl.m_stilettoWallNorm;
	n[2] = 0.0f;
	if (vlen(n) < 0.125f) {
		return g_vec_null;
	}
	return normalize(n);
}

static vector
Stiletto_WallMoves_Wish(vector moveWish)
{
	vector wish;
	makevectors([0, input_angles[1], 0]);
	wish = (v_forward * moveWish[0]) + (v_right * moveWish[1]);
	wish[2] = 0.0f;
	if (vlen(wish) < 8.0f) {
		return g_vec_null;
	}
	return normalize(wish);
}

static void
Stiletto_WallRun_End(ncPlayer pl, bool lockWall)
{
	if (!(pl.m_nuclideFlags & VFL_WALLRUN)) {
		return;
	}
	pl.RemoveVFlags(VFL_WALLRUN);
	pl.m_stilettoWallRunTime = 0.0f;
	if (lockWall) {
		pl.m_stilettoWallRunLockNorm = pl.m_stilettoWallRunNorm;
		pl.m_stilettoWallRunLockTime = STILETTO_WALLRUN_RELOCK_TIME;
	}
}

static void
Stiletto_ClingDash_End(ncPlayer pl, bool carry)
{
	if (pl.m_stilettoClingDashTime <= 0.0f) {
		return;
	}
	pl.m_stilettoClingDashTime = 0.0f;
	if (carry) {
		pl.velocity = pl.m_stilettoClingDashDir * STILETTO_CLING_DASH_CARRY;
	}
}

void
Stiletto_WallMoves_Clear(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	pl.RemoveVFlags(VFL_WALLRUN | VFL_WALLDROP);
	pl.m_stilettoWallRunTime = 0.0f;
	pl.m_stilettoClingDashTime = 0.0f;
	pl.m_stilettoClingDashDir = g_vec_null;
	pl.m_stilettoWallTapTime = 0.0f;
	pl.m_stilettoClingWindup = 0.0f;
	pl.m_stilettoClingWindupAct = 0;
}

bool
Stiletto_WallMoves_Allowed(ncPlayer pl)
{
	if (pl.GetMovetype() != MOVETYPE_WALK) {
		return false;
	}
	if (pl.waterlevel != WATERLEVEL_OUTSIDE) {
		return false;
	}
	if (pl.m_pmoveHookVelocity != g_vec_null) {
		return false;
	}
#ifdef SERVER
	if (((ncActor)pl).m_hook != __NULL__) {
		return false;
	}
#endif
	return true;
}

/* Warpknife cling: true while the cling is live and actions may leave it. */
static bool
Stiletto_Cling_Active(ncPlayer pl)
{
	return ((pl.m_nuclideFlags & VFL_WARP_CLING) && pl.m_stilettoAirStallTime > 0.0f) ? true : false;
}

static void
Stiletto_Cling_Release(ncPlayer pl)
{
	pl.RemoveVFlags(VFL_WARP_CLING);
	pl.m_stilettoAirStallTime = 0.0f;
}

static void
Stiletto_Cling_Kick(ncPlayer pl)
{
	vector n = Stiletto_WallMoves_FlatNormal(pl);
	vector look;
	vector dir;
	float into;

	if (n == g_vec_null) {
		return;
	}

	makevectors([0, input_angles[1], 0]);
	look = v_forward;
	look[2] = 0.0f;
	look = normalize(look);
	into = look * n;
	if (into < 0.0f) {
		look -= n * into;	/* never kick into the wall */
	}
	dir = (look * STILETTO_CLING_KICK_LOOK_BLEND) + (n * (1.0f - STILETTO_CLING_KICK_LOOK_BLEND));
	if (vlen(dir) < 0.125f) {
		dir = n;
	}
	dir = normalize(dir);

	Stiletto_Cling_Release(pl);
	pl.velocity = dir * STILETTO_CLING_KICK_HORIZ;
	pl.velocity[2] = STILETTO_CLING_KICK_UP;
	pl.flags &= ~FL_ONGROUND;
	pl.m_stilettoWallJumpCooldown = STILETTO_WALL_JUMP_COOLDOWN;
	pl.RemoveVFlags(VFL_STILETTO_WALL);
	pl.m_stilettoWallNorm = g_vec_null;
	pl.StartSoundDef("Player.WallJump", CHAN_AUTO, true);
}

static void
Stiletto_Cling_Dash(ncPlayer pl)
{
	vector n = Stiletto_WallMoves_FlatNormal(pl);
	vector dir;
	float into;

	makevectors(input_angles);
	dir = v_forward;
	if (n != g_vec_null) {
		into = dir * n;
		if (into < 0.0f) {
			dir -= n * into;	/* slide along the wall, never into it */
		}
	}
	if (vlen(dir) < 0.125f) {
		dir = (n != g_vec_null) ? n : v_forward;
	}
	dir = normalize(dir);

	Stiletto_Cling_Release(pl);
	pl.m_stilettoClingDashDir = dir;
	pl.m_stilettoClingDashTime = STILETTO_CLING_DASH_TIME;
	pl.velocity = dir * STILETTO_CLING_DASH_SPEED;
	pl.flags &= ~FL_ONGROUND;
	Stiletto_Combat_MarkTool(pl);
#ifdef SERVER
	pl.StartSoundDef("Player.AirDash", CHAN_AUTO, true);
#endif
}

/* Jump or tool on the cling: wind up for STILETTO_CLING_WINDUP, still
 * pinned, and keep the cling alive until the action fires. */
static void
Stiletto_Cling_StartWindup(ncPlayer pl, float act)
{
	pl.m_stilettoClingWindup = STILETTO_CLING_WINDUP;
	pl.m_stilettoClingWindupAct = act;
	pl.m_stilettoAirStallTime = max(pl.m_stilettoAirStallTime, STILETTO_CLING_WINDUP + 0.1f);
}

static bool
Stiletto_WallRun_CanStart(ncPlayer pl, vector moveWish, int curButtons)
{
	vector n;
	vector velFlat;
	vector runDir;
	vector wish;
	float along;
	float speed;

	if (pl.m_nuclideFlags & (VFL_WALLRUN | VFL_WALLDROP | VFL_WARP_CLING | VFL_FROZEN)) {
		return false;
	}
	if (!(pl.m_nuclideFlags & VFL_STILETTO_WALL) || (pl.flags & FL_ONGROUND)) {
		return false;
	}
	if (curButtons & INPUT_CROUCH) {
		return false;
	}
	/* The held-speed run is off by default: sokky wants the wall stick
	 * (stiletto_tuning.qc) to be the wall run. "stiletto_speed_wallrun" "1"
	 * on a hero turns it back on. */
	if (!pl.GetDefFloat("stiletto_speed_wallrun")) {
		return false;
	}
	if (pl.m_stilettoLungeCharging || pl.m_stilettoLungeLaunch) {
		return false;
	}

	n = Stiletto_WallMoves_FlatNormal(pl);
	if (n == g_vec_null) {
		return false;
	}

	velFlat = pl.velocity;
	velFlat[2] = 0.0f;
	speed = vlen(velFlat);
	if (speed < STILETTO_WALLRUN_MIN_SPEED) {
		return false;
	}
	if (fabs((velFlat * n) / speed) > STILETTO_WALLRUN_HEADON_DOT) {
		return false;	/* head-on into (or straight off) the wall */
	}
	if ((velFlat * n) > 0.0f && ((velFlat * n) / speed) > 0.35f) {
		return false;	/* already peeling away */
	}

	runDir = velFlat - n * (velFlat * n);
	along = vlen(runDir);
	if (along < STILETTO_WALLRUN_MIN_SPEED) {
		return false;
	}
	runDir = runDir * (1.0f / along);

	wish = Stiletto_WallMoves_Wish(moveWish);
	if (wish == g_vec_null || (wish * runDir) < STILETTO_WALLRUN_WISH_ALONG
	    || (wish * n) > STILETTO_WALLRUN_WISH_AWAY) {
		return false;
	}

	if (pl.m_stilettoWallRunLockTime > 0.0f
	    && (n * pl.m_stilettoWallRunLockNorm) > STILETTO_WALLRUN_RELOCK_DOT) {
		return false;
	}

	/* must be clear of the floor, like Titanfall's wallrun */
	tracebox(pl.origin, pl.mins, pl.maxs, pl.origin - [0, 0, STILETTO_WALLRUN_FLOOR_CLEAR],
		MOVE_NORMAL, pl);
	if (trace_fraction < 1.0f && trace_plane_normal[2] > 0.7f) {
		return false;
	}

	return true;
}

static void
Stiletto_WallRun_Start(ncPlayer pl)
{
	vector n = Stiletto_WallMoves_FlatNormal(pl);
	vector velFlat = pl.velocity;
	vector runDir;
	float speed;
	float up;

	velFlat[2] = 0.0f;
	runDir = velFlat - n * (velFlat * n);
	speed = bound(STILETTO_WALLRUN_MIN_SPEED, vlen(runDir), STILETTO_WALLRUN_MAX_ENTRY);
	runDir = normalize(runDir);

	up = bound(0.0f, pl.velocity[2], STILETTO_WALLRUN_ENTRY_UP_MAX);
	up = up * STILETTO_WALLRUN_ENTRY_UP_KEEP + STILETTO_WALLRUN_ENTRY_LIFT;

	Stiletto_ClingDash_End(pl, false);
	pl.AddVFlags(VFL_WALLRUN);
	pl.m_stilettoWallRunTime = 0.0f;
	pl.m_stilettoWallRunNorm = n;
	pl.velocity = runDir * speed;
	pl.velocity[2] = up;
	/* a fresh run gives the air options back, like touching a wall does */
	pl.m_stilettoAirDodgeCharges = STILETTO_MAX_AIR_DODGES;
}

/* Runs each command before the player physics step. */
static void
Stiletto_WallRun_PreMove(ncPlayer pl, vector moveWish, int curButtons)
{
	vector n = Stiletto_WallMoves_FlatNormal(pl);
	vector velFlat;
	vector runDir;
	vector wish;
	float speed;
	float target;
	float grav;
	float t;

	if (!(pl.m_nuclideFlags & VFL_WALLRUN)) {
		return;
	}

	if (n == g_vec_null || (pl.flags & FL_ONGROUND)) {
		Stiletto_WallRun_End(pl, (pl.flags & FL_ONGROUND) ? false : true);
		return;
	}
	if ((n * pl.m_stilettoWallRunNorm) < STILETTO_WALLRUN_CORNER_DOT) {
		/* outside corner or a different wall: stop; a new run may start */
		Stiletto_WallRun_End(pl, true);
		return;
	}
	if (Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_JUMP)) {
		Stiletto_WallRun_End(pl, true);	/* jump: the wall jump kicks off */
		return;
	}
	if (curButtons & INPUT_CROUCH) {
		Stiletto_WallRun_End(pl, true);	/* crouch: slide down instead */
		return;
	}
	if (pl.m_stilettoLungeLaunch) {
		Stiletto_WallRun_End(pl, true);
		return;
	}
	if (pl.m_stilettoWallRunTime >= STILETTO_WALLRUN_FLAT_TIME + STILETTO_WALLRUN_FADE_TIME) {
		Stiletto_WallRun_End(pl, true);
		return;
	}

	wish = Stiletto_WallMoves_Wish(moveWish);
	if (wish != g_vec_null && (wish * n) > STILETTO_WALLRUN_WISH_AWAY) {
		Stiletto_WallRun_End(pl, true);	/* steering off the wall lets go */
		return;
	}

	pl.m_stilettoWallRunNorm = n;

	velFlat = pl.velocity;
	velFlat[2] = 0.0f;
	runDir = velFlat - n * (velFlat * n);
	speed = vlen(runDir);
	if (speed < 1.0f) {
		Stiletto_WallRun_End(pl, true);
		return;
	}
	runDir = runDir * (1.0f / speed);

	target = STILETTO_WALLRUN_SPEED;
	if (wish != g_vec_null && (wish * runDir) >= STILETTO_WALLRUN_WISH_ALONG) {
		if (speed < target) {
			speed = min(target, speed + STILETTO_WALLRUN_ACCEL * input_timelength);
		} else {
			speed = max(target, speed - STILETTO_WALLRUN_OVERSPEED_DECEL * input_timelength);
		}
	} else {
		speed -= STILETTO_WALLRUN_NOINPUT_DECEL * input_timelength;
	}
	if (speed < STILETTO_WALLRUN_KEEP_SPEED) {
		Stiletto_WallRun_End(pl, true);
		return;
	}

	pl.velocity[0] = runDir[0] * speed - n[0] * STILETTO_WALLRUN_STICK;
	pl.velocity[1] = runDir[1] * speed - n[1] * STILETTO_WALLRUN_STICK;
	if (pl.velocity[2] < -STILETTO_WALLRUN_MAX_FALL) {
		pl.velocity[2] = -STILETTO_WALLRUN_MAX_FALL;
	}

	t = pl.m_stilettoWallRunTime - STILETTO_WALLRUN_FLAT_TIME;
	if (t <= 0.0f) {
		grav = STILETTO_WALLRUN_GRAV_START;
	} else {
		t = bound(0.0f, t / STILETTO_WALLRUN_FADE_TIME, 1.0f);
		grav = STILETTO_WALLRUN_GRAV_START + (STILETTO_WALLRUN_GRAV_END - STILETTO_WALLRUN_GRAV_START) * t;
	}
	pl.gravity *= grav;

	/* the run owns the horizontal motion; air control would fight it */
	input_movevalues[0] = 0.0f;
	input_movevalues[1] = 0.0f;
}

static void
Stiletto_WallDrop_PreMove(ncPlayer pl, int curButtons)
{
	vector n;

	if (!(pl.m_nuclideFlags & VFL_WALLDROP)) {
		return;
	}
	n = Stiletto_WallMoves_FlatNormal(pl);
	if (n == g_vec_null || (pl.flags & FL_ONGROUND)) {
		pl.RemoveVFlags(VFL_WALLDROP);
		return;
	}
	if (Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_JUMP)) {
		/* kick off from a standstill, not from the drop speed */
		pl.RemoveVFlags(VFL_WALLDROP);
		pl.velocity[2] = 0.0f;
		return;
	}
	pl.velocity = [0, 0, -STILETTO_WALL_DROP_SPEED] - n * STILETTO_WALL_DROP_STICK;
	pl.gravity = 0.0f;
	input_movevalues[0] = 0.0f;
	input_movevalues[1] = 0.0f;
}

static void
Stiletto_ClingDash_PreMove(ncPlayer pl, int curButtons)
{
	if (pl.m_stilettoClingDashTime <= 0.0f) {
		return;
	}
	if ((pl.flags & FL_ONGROUND) || Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_JUMP)) {
		Stiletto_ClingDash_End(pl, true);
		return;
	}
	pl.velocity = pl.m_stilettoClingDashDir * STILETTO_CLING_DASH_SPEED;
	pl.gravity = 0.0f;
	input_movevalues[0] = 0.0f;
	input_movevalues[1] = 0.0f;
}

/* Before the physics step, after Stiletto_UpdateWallState. Returns true when
 * it consumed this command's jump press (cling kick), so the caller skips the
 * air dash/stall and normal wall jump for it. */
bool
Stiletto_WallMoves_PreMove(entity e, int curButtons, vector moveWish)
{
	ncPlayer pl = (ncPlayer)e;
	bool onWall;

	if (pl.m_stilettoPunishState || !Stiletto_WallMoves_Allowed(pl)) {
		Stiletto_WallMoves_Clear(pl);
		return false;
	}

	onWall = ((pl.m_nuclideFlags & VFL_STILETTO_WALL) && !(pl.flags & FL_ONGROUND)) ? true : false;

	/* Warpknife cling actions. Jump or tool starts a windup on the wall
	 * (look stays free); the kick or dash fires when it runs out. Crouch
	 * lets go at once, and cancels a windup. */
	if (!Stiletto_Cling_Active(pl)) {
		pl.m_stilettoClingWindup = 0.0f;
		pl.m_stilettoClingWindupAct = 0;
	} else if (!(pl.m_nuclideFlags & VFL_FROZEN)) {
		/* The right click that warped here may still be down, and its
		 * button bit can reach this code a frame after the warp. Only a
		 * fresh press after letting go of it starts the dash. */
		if (pl.m_stilettoClingWindupAct == STILETTO_CLING_ACT_TOOLHELD
		    && !(curButtons & INPUT_HERO_TOOL)) {
			pl.m_stilettoClingWindupAct = 0;
		}
		if (pl.m_stilettoClingWindupAct > 0) {
			if (Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_CROUCH)) {
				pl.m_stilettoClingWindup = 0.0f;
				pl.m_stilettoClingWindupAct = 0;
				Stiletto_Cling_Release(pl);
			} else {
				pl.m_stilettoClingWindup -= input_timelength;
				if (pl.m_stilettoClingWindup <= 0.0f) {
					float act = pl.m_stilettoClingWindupAct;
					pl.m_stilettoClingWindup = 0.0f;
					pl.m_stilettoClingWindupAct = 0;
					if (act == STILETTO_CLING_ACT_KICK) {
						Stiletto_Cling_Kick(pl);
						return true;
					}
					Stiletto_Cling_Dash(pl);
				} else {
					/* still winding up: a jump press here does nothing else */
					return Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_JUMP);
				}
			}
		} else if (Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_JUMP)) {
			Stiletto_Cling_StartWindup(pl, STILETTO_CLING_ACT_KICK);
			return true;
		} else if (pl.m_stilettoClingWindupAct == 0
		    && Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_HERO_TOOL)) {
			Stiletto_Cling_StartWindup(pl, STILETTO_CLING_ACT_DASH);
		} else if (Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_CROUCH)) {
			Stiletto_Cling_Release(pl);
		}
	}

	/* Crouch taps on a wall: one starts the window, the second drops. */
	if (onWall && !Stiletto_Cling_Active(pl)
	    && Stiletto_WallMoves_Pressed(pl, curButtons, INPUT_CROUCH)) {
		if (pl.m_stilettoWallTapTime > 0.0f) {
			pl.m_stilettoWallTapTime = 0.0f;
			Stiletto_WallRun_End(pl, true);
			Stiletto_ClingDash_End(pl, false);
			pl.AddVFlags(VFL_WALLDROP);
		} else {
			pl.m_stilettoWallTapTime = STILETTO_WALL_TAP_WINDOW;
		}
	}

	Stiletto_ClingDash_PreMove(pl, curButtons);

	if (Stiletto_WallRun_CanStart(pl, moveWish, curButtons)) {
		Stiletto_WallRun_Start(pl);
	}
	Stiletto_WallRun_PreMove(pl, moveWish, curButtons);
	Stiletto_WallDrop_PreMove(pl, curButtons);
	return false;
}

/* After the physics step and the second Stiletto_UpdateWallState. */
void
Stiletto_WallMoves_PostMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	vector velFlat;

	if (pl.m_nuclideFlags & VFL_WALLRUN) {
		if ((pl.flags & FL_ONGROUND) || !(pl.m_nuclideFlags & VFL_STILETTO_WALL)) {
			Stiletto_WallRun_End(pl, (pl.flags & FL_ONGROUND) ? false : true);
		} else {
			pl.m_stilettoWallRunTime += input_timelength;
		}
	}

	if ((pl.m_nuclideFlags & VFL_WALLDROP)
	    && ((pl.flags & FL_ONGROUND) || !(pl.m_nuclideFlags & VFL_STILETTO_WALL))) {
		pl.RemoveVFlags(VFL_WALLDROP);
	}

	if (pl.m_stilettoClingDashTime > 0.0f) {
		/* blocked (ran into something head-on): stop the dash early */
		velFlat = pl.velocity;
		if (vlen(velFlat) < STILETTO_CLING_DASH_SPEED * 0.25f) {
			Stiletto_ClingDash_End(pl, false);
		} else if (pl.m_stilettoClingDashTime <= input_timelength) {
			Stiletto_ClingDash_End(pl, true);
		} else {
			pl.m_stilettoClingDashTime -= input_timelength;
		}
	}

	pl.m_stilettoWallTapTime = max(0.0f, pl.m_stilettoWallTapTime - input_timelength);
	pl.m_stilettoWallRunLockTime = max(0.0f, pl.m_stilettoWallRunLockTime - input_timelength);
	if (pl.flags & FL_ONGROUND) {
		pl.m_stilettoWallRunLockTime = 0.0f;
	}
}
