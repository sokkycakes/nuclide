/*
 * ArchStiletto's charge stance, armored dash, flurry and command grab
 * (sokky, 2026-12-31).
 *
 * Primary (axe):
 *   tap                     the normal Wild Swing, unchanged
 *   release by 0.5 s        long linear thrust
 *   release later           circular swing
 *   keep holding past 1 s   armored stance until release
 * Right click:
 *   standing                armored shoulder charge
 *   while charging primary  flurry, or the command grab when it is unlocked
 *   while guarding          command grab, shortly after blocking a hit
 *   crouched                the charged lunge, as before (WeaponArchstiletto.qc)
 * Guard or Jump while charging lets it go without a swing. The recovery is
 * long, unless he was hit in the last 1.6 s.
 *
 * Armor (stance and shoulder charge): shots and blasts from the front do
 * nothing. Three melee hits from any side, or three shots or blasts from
 * behind, knock him out of it and he stumbles away from the last one; a
 * backstab does it at once. Five hits of any kind in one stance unlock the
 * grab.
 *
 * Grab stacks: one per landed grab and per axe swing that does damage, up to
 * 5; each new round takes one off (base/src/rules/arena.qc). Every grab plays
 * the mini game below, except on someone who still has a Doom Counter
 * (arch_doom.qc): that kills at once.
 *
 * Grab mini game: every beat both players pick a direction with their
 * movement keys. The prey wants to match, Arch does not. One match escapes.
 * Otherwise he slams them down: with fewer than three stacks
 * that places a Doom Counter and stuns them for 1.7 s, from three on it kills. More stacks leave fewer
 * directions and make it faster and shorter.
 *
 * Heroes opt in with "arch_charge" "1" (the arena boss does not). State is on
 * ncPlayer (Player.h) and predicted; damage, grabs and beats are server-only.
 * The player keeps no QC subclass for this, see WeaponArchstiletto.qc.
 */

var float autocvar_arch_charge_debug = 0;

/* Grab stacks before this grab, 0..5: directions, beats, seconds a beat. One
 * match escapes. From three stacks on, two random directions are drawn every
 * beat. Beats start at 5 and drop by one per stack (sokky, 2026-12-31), never
 * below one. If both pick at random, the prey escapes 76, 80, 70, 75, 50 and
 * 50% of them. */
#define ARCHGRAB_NEEDED	1i
int
ArchGrab_Directions(int stacks)
{
	return (stacks <= 0i) ? 4i : ((stacks <= 2i) ? 3i : 2i);
}
int
ArchGrab_Beats(int stacks)
{
	return (stacks < 5i) ? 5i - stacks : 1i;
}
float
ArchGrab_BeatTime(int stacks)
{
	return bound(0.4f, 0.9f - 0.1f * (float)stacks, 0.8f);
}

static bool
ArchCharge_Hero(ncPlayer pl)
{
	return (pl.GetDefBool("arch_charge"));
}

string
ArchCharge_AttackDef(int move)
{
	switch (move) {
	case ARCHMOVE_THRUST: return "attack_archstiletto_thrust";
	case ARCHMOVE_SPIN: return "attack_archstiletto_spin";
	case ARCHMOVE_FLURRY: return "attack_archstiletto_flurry";
	}
	return "";
}

/** The special attack def whose clip this player is playing, or "". */
string
ArchCharge_PlayingAttack(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	string attackDef = ArchCharge_AttackDef(pl.m_archMove);

	if (STRING_SET(attackDef)
	    && pl.anim_top == frameforname(pl.modelindex, EntityDef_GetKeyValue(attackDef, "act_attack"))) {
		return attackDef;
	}
	return "";
}

/** The charge is long enough that he takes no damage. */
bool
ArchCharge_InStance(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	return (pl.m_archMove == ARCHMOVE_CHARGE && pl.m_archMoveTime >= ARCHCHARGE_FULL);
}

/** Armor the drawn glow should show, on every client. */
bool
ArchCharge_ShowsArmor(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	return (ArchCharge_InStance(pl)
	    || (pl.m_archMove == ARCHMOVE_DASH && pl.m_archMoveTime < ARCHDASH_TIME)
	    || (pl.m_archMove == ARCHMOVE_FLURRY && pl.m_archMoveTime < ARCHFLURRY_ARMOR));
}

/** The next tool press while charging is the grab instead of the flurry. */
bool
ArchCharge_GrabReady(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	return (pl.m_archGrabHits >= ARCHCHARGE_GRAB_HITS || pl.m_archGrabWindow > 0.0f);
}

/** He can't steer, jump, guard or start anything else. */
bool
ArchCharge_Locked(entity e)
{
	return (((ncPlayer)e).m_archMove >= ARCHMOVE_DASH);
}

/** Just escaped a grab: free to move and guard, not to attack. */
bool
ArchGrab_EscapeLocked(entity e)
{
	return (((ncPlayer)e).m_archEscapeLock > 0.0f);
}

/** No attacks or abilities from here (the flurry is an attack itself). */
bool
ArchCharge_BlocksAttacks(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	return (pl.m_archMove >= ARCHMOVE_DASH && pl.m_archMove != ARCHMOVE_FLURRY);
}

static void
ArchCharge_Gesture(ncPlayer pl, string clip)
{
	float seq = (pl.modelindex > 0) ? frameforname(pl.modelindex, clip) : -1;
	if (seq >= 0) {
		pl.PlayGesture(seq, -1);
#ifdef SERVER
		pl.SendFlags |= PLAYER_TOPFRAME;
#endif
	}
}

static void
ArchCharge_StopGesture(ncPlayer pl)
{
	pl.anim_top_delay = 0.0f;
#ifdef SERVER
	pl.SendFlags |= PLAYER_TOPFRAME;
#endif
}

static void
ArchCharge_SetMove(ncPlayer pl, int move)
{
	pl.m_archMove = move;
	pl.m_archMoveTime = 0.0f;
#ifdef SERVER
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
#endif
}

/** Drop whatever is running. A held player is let go. */
void
ArchCharge_Clear(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	if (!pl.m_archMove) {
		return;
	}
#ifdef SERVER
	if (pl.m_archMove == ARCHMOVE_HOLD || pl.m_archMove == ARCHMOVE_GRABBED) {
		ArchGrab_Release(pl);
		return;
	}
#endif
	if (pl.m_archMove == ARCHMOVE_CHARGE) {
		ArchCharge_StopGesture(pl);
	}
	ArchCharge_SetMove(pl, ARCHMOVE_NONE);
	pl.m_archMeleeHits = pl.m_archBackHits = 0;
	if (pl.m_archGrabHits < ARCHCHARGE_GRAB_HITS) {
		pl.m_archGrabHits = 0;
	}
}

/** Guard or Jump: stop charging without a swing. Returns true if he was. */
bool
ArchCharge_Cancel(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	if (pl.m_archMove != ARCHMOVE_CHARGE || pl.m_archMoveTime < ARCHCHARGE_TAP) {
		return (false);
	}
	bool quick = (pl.m_archRecentHit > 0.0f);

	ArchCharge_Clear(pl);
	ArchCharge_SetMove(pl, quick ? ARCHMOVE_CANCEL_QUICK : ARCHMOVE_CANCEL);
	/* primary is still down: it has to come up before the next charge */
	pl.m_archNeedRelease = 1i;
	pl.m_timeUntilNextAttack = max(pl.m_timeUntilNextAttack, quick ? ARCHCANCEL_QUICK_TIME : ARCHCANCEL_TIME);
	ArchCharge_Gesture(pl, quick ? "Arch_ChargeCancelQuick" : "Arch_ChargeCancel");
	return (true);
}

#ifdef SERVER
void
ArchCharge_Respawn(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	ArchCharge_Clear(pl);
	pl.m_archMove = ARCHMOVE_NONE;
	pl.m_archMoveTime = 0.0f;
	pl.m_archGrabHits = pl.m_archMeleeHits = pl.m_archBackHits = 0;
	pl.m_archGrabWindow = 0.0f;
	pl.m_archRecentHit = 0.0f;
	pl.m_archNeedRelease = 0i;
	pl.m_grabInfo = 0;
	pl.m_archEscapeLock = 0.0f;
	pl.m_grabBeatLeft = 0.0f;
	pl.m_archPartner = __NULL__;
	ArchDoom_Clear(pl);
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
}
#endif

/* A swing with its own def: gesture and attack lock on both VMs, the socket
 * sweeps on the server. */
static void
ArchCharge_StartAttack(ncPlayer pl, int move)
{
	string attackDef = ArchCharge_AttackDef(move);
	string clip = EntityDef_GetKeyValue(attackDef, "act_attack");

	ArchCharge_SetMove(pl, move);
	pl.m_archMoveYaw = pl.v_angle[1];
	pl.m_archMeleeHits = pl.m_archBackHits = 0;
	pl.m_timeUntilNextAttack = stof(EntityDef_GetKeyValue(attackDef, "fireRate"));
	ArchCharge_Gesture(pl, clip);
#ifdef SERVER
	ncWeaponBaseMelee axe = (ncWeaponBaseMelee)pl.m_activeWeapon;
	axe._MeleeSpecialAttack(attackDef, frameforname(pl.modelindex, clip));
	if (autocvar_arch_charge_debug) {
		print(sprintf("[arch_charge] player=%d %s\n", num_for_edict(pl), attackDef));
	}
#endif
}

static bool
ArchCharge_HoldsAxe(ncPlayer pl)
{
	return (pl.m_activeWeapon && !wasfreed(pl.m_activeWeapon)
	    && (pl.m_activeWeapon.declclass == "weapon_archstiletto"
	        || pl.m_activeWeapon.classname == "weapon_archstiletto"));
}

/** Runs just before the weapon code each command. Holds primary back while
 * it charges and hands a tap to the weapon as a one-command press. */
int
ArchCharge_FilterPrimary(entity e, int buttons, bool canFire)
{
	ncPlayer pl = (ncPlayer)e;
	bool held = (buttons & INPUT_PRIMARY) ? true : false;

	if (!held) {
		pl.m_archNeedRelease = 0i;
	} else if (pl.m_archNeedRelease) {
		return buttons & ~INPUT_PRIMARY;
	}
	if (pl.m_archMove == ARCHMOVE_NONE) {
		if (!held || !canFire || !ArchCharge_HoldsAxe(pl) || !ArchCharge_Hero(pl)) {
			return buttons;
		}
		buttons &= ~INPUT_PRIMARY;
		/* CanFire also waits for a clash, a shot hand and the last swing. */
		if (!HeroActions_CanAttack(pl) || pl.m_heroMeleeHolster > 0.0f
		    || pl.m_stilettoPunishState || !pl.m_activeWeapon.CanFire()) {
			return buttons;
		}
#ifdef SERVER
		if (time < ((ncWeaponBaseMelee)pl.m_activeWeapon).m_flDeflectCooldownEnd) {
			return buttons;
		}
#endif
		ArchCharge_SetMove(pl, ARCHMOVE_CHARGE);
		pl.m_archMeleeHits = pl.m_archBackHits = 0;
		if (pl.m_archGrabHits < ARCHCHARGE_GRAB_HITS) {
			pl.m_archGrabHits = 0;
		}
		return buttons;
	}

	buttons &= ~INPUT_PRIMARY;
	if (pl.m_archMove != ARCHMOVE_CHARGE) {
		return buttons;
	}
	/* nested: fteqcc runs both sides of && here */
	if (HeroActions_IsGuardActive(pl)) {
		if (ArchCharge_Cancel(pl)) {
			return buttons;
		}
	}
	/* A stun or losing the axe lets the charge go. */
	if (!canFire || !ArchCharge_HoldsAxe(pl) || !HeroActions_CanAttack(pl)
	    || pl.m_stilettoPunishState || pl.m_meleeClashLock > 0.0f
	    || pl.m_limbDisarmTime > 0.0f) {
		ArchCharge_Clear(pl);
		return buttons;
	}

	float t = pl.m_archMoveTime;
	if (held) {
		if (t >= ARCHCHARGE_TAP) {
			string clip = (t >= ARCHCHARGE_FULL) ? "Arch_ChargeHold" : "Arch_ChargeWind";
			float seq = frameforname(pl.modelindex, clip);
			if (seq >= 0 && (pl.anim_top != seq || pl.anim_top_delay <= input_timelength)) {
				ArchCharge_Gesture(pl, clip);
			}
		}
		return buttons;
	}

	if (t < ARCHCHARGE_TAP) {
		ArchCharge_SetMove(pl, ARCHMOVE_NONE);
		return buttons | INPUT_PRIMARY;
	}
	if (pl.m_archGrabHits < ARCHCHARGE_GRAB_HITS) {
		pl.m_archGrabHits = 0;
	}
	if (t < ARCHCHARGE_THRUST) {
		ArchCharge_StartAttack(pl, ARCHMOVE_THRUST);
	} else {
		/* a full charge is the same swing (sokky, 2026-12-31) */
		ArchCharge_StartAttack(pl, ARCHMOVE_SPIN);
	}
	return buttons;
}

/** Right click. Returns true when this file used the press. */
bool
ArchCharge_ToolPress(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	int move;

	/* The press reaches the server as a command and as a button. */
	if (pl.m_archMove != ARCHMOVE_NONE && pl.m_archMove != ARCHMOVE_CHARGE) {
		return (true);
	}
	if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC | VFL_INCAPACITATED)
	    || pl.m_stilettoPunishState || !ArchCharge_Hero(pl)) {
		return (false);
	}
#ifdef SERVER
	if (pl.movetype == MOVETYPE_NONE || pl.m_exLaserCastEnd > 0) {
		return (false);
	}
#endif

	/* not even the grab out of Guard */
	if (ArchGrab_EscapeLocked(pl)) {
		return (true);
	}
	if (HeroActions_IsGuardActive(pl)) {
		/* Blocked a moment ago: cancel Guard into the grab. */
		if (pl.m_archGrabWindow <= 0.0f || !ArchCharge_HoldsAxe(pl)) {
			return (false);
		}
		HeroActions_ClearGuard(pl);
		move = ARCHMOVE_GRAB;
	} else if (pl.m_archMove == ARCHMOVE_CHARGE) {
		if (ArchCharge_GrabReady(pl)) {
			move = ARCHMOVE_GRAB;
		} else if (pl.m_stilettoLungeCooldown > 0.0f) {
			/* the flurry shares the dash cooldown; keep charging */
			return (true);
		} else {
			move = ARCHMOVE_FLURRY;
		}
	} else if (pl.m_nuclideFlags & (VFL_CROUCHING | VFL_STILETTO_WALL | VFL_FROZEN)) {
		/* the crouch-charged lunge and the wall re-lunge */
		return (false);
	} else {
		if (pl.m_stilettoLungeCooldown > 0.0f || pl.m_heroMeleeHolster > 0.0f
		    || !HeroActions_CanAttack(pl)) {
			return (true);
		}
		move = ARCHMOVE_DASH;
	}

	pl.m_archMeleeHits = pl.m_archBackHits = 0;
	pl.m_stilettoAirStallTime = 0.0f;
	pl.m_stilettoDashAddVel = g_vec_null;
	Stiletto_Lunge_Clear(pl);

	if (move == ARCHMOVE_FLURRY) {
		pl.m_stilettoLungeCooldown = ARCHFLURRY_COOLDOWN;
		pl.m_archGrabHits = 0;
		ArchCharge_StartAttack(pl, move);
		return (true);
	}

	ArchCharge_SetMove(pl, move);
	pl.m_archMoveYaw = pl.v_angle[1];
	if (move == ARCHMOVE_GRAB) {
		pl.m_archGrabHits = 0;
		pl.m_archGrabWindow = 0.0f;
		pl.m_timeUntilNextAttack = max(pl.m_timeUntilNextAttack, ARCHGRAB_REACH + ARCHGRAB_WHIFF);
		ArchCharge_Gesture(pl, "Arch_GrabReach");
	} else {
		pl.m_stilettoLungeCooldown = ARCHDASH_COOLDOWN;
		pl.m_timeUntilNextAttack = max(pl.m_timeUntilNextAttack, ARCHDASH_TIME + ARCHDASH_RECOVER);
		ArchCharge_Gesture(pl, "Arch_ShoulderCharge");
	}
#ifdef SERVER
	pl.m_archDashHit = false;
	pl.StartSoundDef("Player.AirDash", CHAN_BODY, true);
#endif
	return (true);
}

/* Straight along the ground at a set speed; no momentum in or out. In the air
 * it holds height, so it stays a line. */
static void
ArchCharge_Drive(ncPlayer pl, float speed)
{
	vector dir = anglesToForward([0, pl.m_archMoveYaw, 0]);
	pl.velocity[0] = dir[0] * speed;
	pl.velocity[1] = dir[1] * speed;
	if (pl.flags & FL_ONGROUND) {
		/* the ground step divides friction by this, then clears it */
		pl.friction = 1000.0f;
	} else {
		pl.velocity[2] = 0.0f;
		pl.gravity = 0.0001f;
	}
}

/** Shared, before physics. */
void
ArchCharge_PreMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	float t = pl.m_archMoveTime;

	if (!pl.m_archMove) {
		return;
	}
	if (pl.health <= 0 || (pl.m_stilettoPunishState && pl.m_archMove < ARCHMOVE_HOLD)) {
		ArchCharge_Clear(pl);
		return;
	}

	switch (pl.m_archMove) {
	case ARCHMOVE_CHARGE:
		if (t < ARCHCHARGE_TAP) {
			return;
		}
		if ((input_buttons & INPUT_JUMP) && !(pl.m_stilettoPrevButtons & INPUT_JUMP)) {
			ArchCharge_Cancel(pl);
			input_movevalues = g_vec_null;
			input_buttons &= ~INPUT_JUMP;
			return;
		}
		input_movevalues *= ARCHCHARGE_MOVE_SCALE;
		input_buttons &= ~INPUT_JUMP;
		return;
	case ARCHMOVE_THRUST:
		if (t >= ARCHTHRUST_STEP_START && t < ARCHTHRUST_STEP_END) {
			ArchCharge_Drive(pl, ARCHTHRUST_SPEED);
		}
		input_movevalues *= 0.2f;
		input_buttons &= ~INPUT_JUMP;
		return;
	case ARCHMOVE_SPIN:
		input_movevalues *= 0.6f;
		input_buttons &= ~INPUT_JUMP;
		return;
	}

	/* everything from here on takes the controls away */
	input_movevalues = g_vec_null;
	input_buttons &= ~(INPUT_JUMP | INPUT_CROUCH | INPUT_PRONE | INPUT_SPRINT);
	pl.m_stilettoAirStallTime = 0.0f;
	pl.m_stilettoDashAddVel = g_vec_null;

	switch (pl.m_archMove) {
	case ARCHMOVE_DASH:
		ArchCharge_Drive(pl, (t < ARCHDASH_TIME) ? ARCHDASH_SPEED : 0.0f);
		break;
	case ARCHMOVE_FLURRY:
		ArchCharge_Drive(pl, (t < ARCHFLURRY_MOVE_TIME) ? ARCHFLURRY_SPEED : 0.0f);
		break;
	case ARCHMOVE_GRAB:
		ArchCharge_Drive(pl, (t < ARCHGRAB_REACH) ? ARCHGRAB_SPEED : 0.0f);
		break;
	case ARCHMOVE_STUMBLE:
		float slide = max(0.0f, 1.0f - t / ARCHSTUMBLE_SLIDE);
		vector away = anglesToForward([0, pl.m_archMoveYaw, 0]);
		pl.velocity[0] = away[0] * ARCHSTUMBLE_SPEED * slide;
		pl.velocity[1] = away[1] * ARCHSTUMBLE_SPEED * slide;
		if (pl.flags & FL_ONGROUND) {
			pl.friction = 1000.0f;
		}
		break;
	case ARCHMOVE_HOLD:
	case ARCHMOVE_GRABBED:
		pl.velocity[0] = pl.velocity[1] = 0.0f;
		break;
	}
}

static float
ArchCharge_MoveLength(int move)
{
	switch (move) {
	case ARCHMOVE_DASH: return ARCHDASH_TIME + ARCHDASH_RECOVER;
	case ARCHMOVE_GRAB: return ARCHGRAB_REACH + ARCHGRAB_WHIFF;
	case ARCHMOVE_STUMBLE: return ARCHSTUMBLE_TIME;
	case ARCHMOVE_CANCEL: return ARCHCANCEL_TIME;
	case ARCHMOVE_CANCEL_QUICK: return ARCHCANCEL_QUICK_TIME;
	}
	return stof(EntityDef_GetKeyValue(ArchCharge_AttackDef(move), "fireRate"));
}

/** Shared, end of the command: clocks. input_movevalues is what the player
 * really pressed again. */
void
ArchCharge_EndFrame(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	pl.m_archGrabWindow = max(0.0f, pl.m_archGrabWindow - input_timelength);
	pl.m_archRecentHit = max(0.0f, pl.m_archRecentHit - input_timelength);
#ifdef SERVER
	ArchDoom_Frame(pl);
#endif
	if (!pl.m_archMove) {
		return;
	}
	if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)) {
		ArchCharge_Clear(pl);
		return;
	}
	if (pl.m_archMove == ARCHMOVE_CHARGE) {
		/* held forever: keep the clock small enough to stay exact */
		pl.m_archMoveTime = min(pl.m_archMoveTime + input_timelength, ARCHCHARGE_FULL + 1.0f);
		return;
	}
	pl.m_archMoveTime += input_timelength;

	if (pl.m_archMove == ARCHMOVE_HOLD || pl.m_archMove == ARCHMOVE_GRABBED) {
		pl.m_grabBeatLeft = max(0.0f, pl.m_grabBeatLeft - input_timelength);
		int dir = ArchGrab_InputDirection(input_movevalues);
#ifdef SERVER
		/* a bot's walking is not a pick (ArchGrab_FinalPick draws one) */
		if (clienttype(pl) == CLIENTTYPE_BOT) {
			dir = 0i;
		}
#endif
		if (dir && !(pl.m_grabInfo & GRABINFO_GAP)
		    && (GRABINFO_MASK(pl.m_grabInfo) & (1i << (dir - 1i)))) {
			pl.m_grabPick = dir;
		}
#ifdef SERVER
		ArchGrab_Tick((pl.m_archMove == ARCHMOVE_HOLD) ? pl : (ncPlayer)pl.m_archPartner, pl);
#endif
		return;
	}
	if (pl.m_archMoveTime >= ArchCharge_MoveLength(pl.m_archMove)) {
		bool stop = (pl.m_archMove == ARCHMOVE_STUMBLE);
		ArchCharge_SetMove(pl, ARCHMOVE_NONE);
		pl.m_archMeleeHits = pl.m_archBackHits = 0;
		if (stop) {
			ArchCharge_StopGesture(pl);
		}
	}
}

/** Movement keys or stick to 1 up, 2 right, 3 down, 4 left (0 none). */
int
ArchGrab_InputDirection(vector move)
{
	if (fabs(move[0]) < 20.0f && fabs(move[1]) < 20.0f) {
		return 0i;
	}
	if (fabs(move[0]) >= fabs(move[1])) {
		return (move[0] > 0) ? 1i : 3i;
	}
	return (move[1] > 0) ? 2i : 4i;
}

#ifdef SERVER
/* ---- armor ---- */

static void
ArchCharge_Break(ncPlayer pl, vector from)
{
	vector away = pl.origin - from;
	away[2] = 0;
	if (vlen(away) < 1.0f) {
		away = anglesToForward([0, pl.v_angle[1], 0]) * -1.0f;
	}
	ArchCharge_Clear(pl);
	ArchCharge_SetMove(pl, ARCHMOVE_STUMBLE);
	pl.m_archMoveYaw = vectorToAngles(away)[1];
	pl.m_timeUntilNextAttack = max(pl.m_timeUntilNextAttack, ARCHSTUMBLE_TIME);
	/* leaning the way he is thrown, whichever way he faces */
	ArchCharge_Gesture(pl, (normalize(away) * anglesToForward([0, pl.v_angle[1], 0]) > 0)
	    ? "Arch_StumbleFwd" : "Arch_StumbleBack");
	pl.StartSoundDef("Player.ArchPiledrive", CHAN_BODY, true);
}

/* Where a hit came from, for front and back. */
static vector
ArchCharge_HitSource(ncPlayer pl, entity inflictor, entity attacker, ncDict damageDecl)
{
	string blast = damageDecl.GetString("blastOrigin");
	vector source = attacker.origin;

	if (STRING_SET(blast)) {
		source = stov(blast);
	} else if (inflictor && inflictor != attacker && Projectile_Is(inflictor)
	    && vlen([inflictor.velocity[0], inflictor.velocity[1], 0]) > 1.0f) {
		/* a bounced or homing shot comes from where it was flying */
		source = pl.origin - inflictor.velocity;
	}
	/* right under him: nobody is behind anything, use the shooter */
	if (vlen([source[0] - pl.origin[0], source[1] - pl.origin[1], 0]) < 8.0f) {
		source = attacker.origin;
	}
	return source;
}

/** True if his armor would swallow this hit right now. */
bool
ArchCharge_Armored(entity e, bool melee)
{
	ncPlayer pl = (ncPlayer)e;

	switch (pl.m_archMove) {
	case ARCHMOVE_CHARGE:
		return (pl.m_archMoveTime >= ARCHCHARGE_FULL);
	case ARCHMOVE_DASH:
		return (pl.m_archMoveTime < ARCHDASH_TIME);
	case ARCHMOVE_FLURRY:
		return (!melee || pl.m_archMoveTime < ARCHFLURRY_ARMOR);
	}
	return (false);
}

/** Called by ncPlayer::Damage. Returns true when the hit does nothing more. */
bool
ArchCharge_AbsorbHit(entity e, entity inflictor, entity attacker, ncDict damageDecl, float damagePoints, vector dmgDir, vector hitLocation)
{
	ncPlayer pl = (ncPlayer)e;

	if (attacker == world || !attacker) {
		return (false);
	}
	if (damagePoints > 0 && ArchCharge_Hero(pl)) {
		pl.m_archRecentHit = ARCHCANCEL_HIT_WINDOW;
		pl.SendFlags |= PLAYER_HERO_ACTIONS;
	}
	/* EX Seismic Vault: armored like the flurry, nothing breaks it. */
	if (damagePoints > 0 && ArchVault_Armored(pl) && !damageDecl.GetBool("noGod")
	    && !damageDecl.GetBool("unblockable") && !ArchInstall_LethalAttacker(attacker)) {
		HeroGuardImpact_Send(pl, attacker, dmgDir, hitLocation);
		pl.StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);
		return (true);
	}
	if (!pl.m_archMove) {
		return (false);
	}
	if (pl.m_archMove == ARCHMOVE_HOLD || pl.m_archMove == ARCHMOVE_GRABBED) {
		/* nobody else gets a hit in during the mini game */
		return (damageDecl.GetBool("archGrab") == false);
	}
	bool melee = damageDecl.GetBool("melee");
	if (damagePoints <= 0 || !ArchCharge_Armored(pl, melee)) {
		return (false);
	}
	/* stomps, the piledrive and a boss in Vanish go through everything */
	if (damageDecl.GetBool("noGod") || damageDecl.GetBool("unblockable")
	    || ArchInstall_LethalAttacker(attacker)) {
		return (false);
	}

	HeroGuardImpact_Send(pl, attacker, dmgDir, hitLocation);
	pl.StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);
	if (pl.m_archMove == ARCHMOVE_FLURRY) {
		return (true);
	}

	/* The pellets of one shot are one hit. */
	if (time < pl.m_archLastHit + ARCHCHARGE_HIT_GAP && attacker == pl.m_archLastHitBy) {
		return (true);
	}
	pl.m_archLastHit = time;
	pl.m_archLastHitBy = attacker;
	pl.SendFlags |= PLAYER_HERO_ACTIONS;

	vector source = ArchCharge_HitSource(pl, inflictor, attacker, damageDecl);
	vector toSource = [source[0] - pl.origin[0], source[1] - pl.origin[1], 0];
	bool behind = (toSource * anglesToForward([0, pl.v_angle[1], 0]) < 0);

	if (pl.m_archMove == ARCHMOVE_CHARGE) {
		pl.m_archGrabHits = min(pl.m_archGrabHits + 1i, ARCHCHARGE_GRAB_HITS);
	}
	if (melee) {
		pl.m_archMeleeHits++;
	} else if (behind) {
		pl.m_archBackHits++;
	}
	if (autocvar_arch_charge_debug) {
		print(sprintf("[arch_charge] player=%d absorbed melee=%d behind=%d hits melee=%i back=%i grab=%i\n",
			num_for_edict(pl), melee, behind, pl.m_archMeleeHits, pl.m_archBackHits, pl.m_archGrabHits));
	}
	if (damageDecl.GetBool("backstab") || pl.m_archMeleeHits >= ARCHCHARGE_BREAK_HITS
	    || pl.m_archBackHits >= ARCHCHARGE_BREAK_HITS) {
		ArchCharge_Break(pl, source);
	}
	return (true);
}

/** Guard just blocked a hit: the grab is open for a moment. */
void
ArchCharge_OnGuardBlock(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	if (ArchCharge_Hero(pl)) {
		pl.m_archGrabWindow = ARCHGRAB_GUARD_WINDOW;
		pl.SendFlags |= PLAYER_HERO_ACTIONS;
	}
}

/* ---- shoulder charge contact and grab reach ---- */

static ncPlayer
ArchCharge_Partner(ncPlayer pl)
{
	ncPlayer other = (ncPlayer)pl.m_archPartner;
	if (!other || wasfreed(other)) {
		return __NULL__;
	}
	return other;
}

static entity
ArchCharge_Probe(ncPlayer pl)
{
	vector dir = anglesToForward([0, pl.m_archMoveYaw, 0]);
	int savedMask = pl.hitcontentsmaski;
	pl.hitcontentsmaski = CONTENTBITS_POINTSOLID;
	tracebox(pl.origin, pl.mins + [-6, -6, 6], pl.maxs + [6, 6, -6], pl.origin + dir * ARCHDASH_PROBE, MOVE_NORMAL, pl);
	entity hit = trace_ent;
	pl.hitcontentsmaski = savedMask;
	if ((trace_fraction >= 1.0f && !trace_startsolid) || hit == world) {
		return __NULL__;
	}
	return hit;
}

static bool
ArchCharge_Enemy(ncPlayer pl, entity hit)
{
	ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
	return !(rules && rules.IsTeamplay() && is.Player(hit) && hit.team == pl.team);
}

static bool
ArchGrab_ValidPrey(ncPlayer pl, entity hit)
{
	if (!hit || !is.Player(hit) || hit == pl || !ArchCharge_Enemy(pl, hit)) {
		return (false);
	}
	ncPlayer prey = (ncPlayer)hit;
	if (!is.Alive(prey) || prey.team == TEAM_SPECTATOR || is.GodMode(prey)
	    || prey.HasVFlags(VFL_FAKESPEC | VFL_INCAPACITATED) || prey.movetype == MOVETYPE_NONE
	    || prey.m_heroWarpTime > 0 || prey.m_archSlam || prey.m_archSlamVictim
	    || ArchGrab_EscapeLocked(prey)) {
		return (false);
	}
	/* the flurry can't be interrupted; one grab at a time */
	return (prey.m_archMove != ARCHMOVE_FLURRY && prey.m_archMove != ARCHMOVE_HOLD
	    && prey.m_archMove != ARCHMOVE_GRABBED);
}

static void
ArchGrab_Carry(ncPlayer arch, ncPlayer prey)
{
	vector dir = anglesToForward([0, arch.m_archMoveYaw, 0]);
	vector pos = arch.origin + dir * ARCHGRAB_HOLD_FORWARD;
	pos[2] += ARCHGRAB_HOLD_UP;
	if (arch.m_grabInfo & GRABINFO_SLAM) {
		/* down with his arm, never into the floor */
		float down = 1.0f - bound(0.0f, (arch.m_grabBeatEnd - time) / ARCHGRAB_SLAM, 1.0f);
		pos[2] -= ARCHGRAB_HOLD_UP * down * down;
		pos += dir * ARCHGRAB_SLAM_FORWARD * down;
	}
	prey.solid = SOLID_NOT;
	setorigin(prey, pos);
	prey.velocity = g_vec_null;
	prey.RemoveFlags(FL_ONGROUND);
}

/* Directions this beat. With three or more left the missing one stays gone
 * for the whole grab; the last two are drawn again every beat. */
static int
ArchGrab_RollMask(int stacks, int previous)
{
	int count = ArchGrab_Directions(stacks);
	int mask = 15i;
	if (count >= 4i || (count == 3i && previous)) {
		return previous ? previous : mask;
	}
	for (int removed = 4i - count; removed > 0i;) {
		int bit = 1i << (int)floor(random() * 3.999f);
		if (mask & bit) {
			mask &= ~bit;
			removed--;
		}
	}
	return mask;
}

static void
ArchGrab_SetInfo(ncPlayer arch, ncPlayer prey, int info, float left)
{
	arch.m_grabInfo = prey.m_grabInfo = info;
	arch.m_grabBeatLeft = prey.m_grabBeatLeft = left;
	arch.m_grabBeatEnd = time + left;
	arch.m_grabPick = prey.m_grabPick = 0;
	arch.SendFlags |= PLAYER_HERO_ACTIONS;
	prey.SendFlags |= PLAYER_HERO_ACTIONS;
}

static void
ArchGrab_AddStack(ncPlayer arch)
{
	userinfo.SetInteger(arch, ARCHGRAB_STACKKEY,
		min(userinfo.GetInteger(arch, ARCHGRAB_STACKKEY) + 1i, ARCHGRAB_MAX_STACKS));
}

/* Whatever the prey was doing is over, Guard included. */
static void
ArchGrab_Interrupt(ncPlayer prey)
{
	HeroActions_ClearGuard(prey);
	Grapple_BreakFromHit(prey);
	HeroActions_WarpknifeClear(prey);
	Stiletto_Lunge_Clear(prey);
	Stiletto_WallMoves_Clear(prey);
	Juliet_ChargeReset(prey);
	ArchCharge_Clear(prey);
	prey.RemoveVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING | VFL_SLIDING);
	prey.m_stilettoPunishState = STILETTO_PUNISH_NONE;
	prey.m_stilettoPunishTime = 0.0f;
	prey.m_stilettoAirStallTime = 0.0f;
	prey.m_stilettoDashAddVel = g_vec_null;
}

static void
ArchGrab_Begin(ncPlayer arch, ncPlayer prey)
{
	int stacks = userinfo.GetInteger(arch, ARCHGRAB_STACKKEY);
	/* already doomed: no mini game, the slam kills */
	bool choke = (prey.m_doomInfo != 0i);
	ArchGrab_AddStack(arch);

	/* the sudden death rules leave both alone while this is set */
	userinfo.SetString(arch, ARCHGRAB_BUSYKEY, "1");
	userinfo.SetString(prey, ARCHGRAB_BUSYKEY, "1");

	ArchGrab_Interrupt(prey);
	prey.AddVFlags(VFL_FROZEN);

	ArchCharge_SetMove(arch, ARCHMOVE_HOLD);
	ArchCharge_SetMove(prey, ARCHMOVE_GRABBED);
	prey.m_archMoveYaw = anglemod(arch.m_archMoveYaw + 180.0f);
	arch.velocity = g_vec_null;
	arch.m_archPartner = prey;
	prey.m_archPartner = arch;
	ArchCharge_Gesture(arch, "Arch_GrabHold");
	if (choke) {
		ArchGrab_SetInfo(arch, prey, stacks | GRABINFO_CHOKE, ARCHGRAB_CHOKE);
	} else {
		ArchGrab_SetInfo(arch, prey, stacks | (ArchGrab_RollMask(stacks, 0) << 9i),
		    ARCHGRAB_LEAD + ArchGrab_BeatTime(stacks));
	}
	ArchGrab_Carry(arch, prey);
	arch.StartSoundDef("Player.ArchGrab", CHAN_AUTO, true);
	if (autocvar_arch_charge_debug) {
		print(sprintf("[arch_grab] player=%d holds %d, stack %i\n", num_for_edict(arch), num_for_edict(prey), stacks));
	}
}

/** Let go, whoever calls it and however it ended. */
void
ArchGrab_Release(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	ncPlayer other = ArchCharge_Partner(pl);
	ncPlayer arch = (pl.m_archMove == ARCHMOVE_HOLD) ? pl : other;
	ncPlayer prey = (pl.m_archMove == ARCHMOVE_HOLD) ? other : pl;

	if (arch) {
		userinfo.SetString(arch, ARCHGRAB_BUSYKEY, "");
		arch.m_archPartner = __NULL__;
		if (arch.m_archMove == ARCHMOVE_HOLD) {
			ArchCharge_SetMove(arch, ARCHMOVE_NONE);
			ArchCharge_StopGesture(arch);
		}
	}
	if (prey) {
		userinfo.SetString(prey, ARCHGRAB_BUSYKEY, "");
		prey.m_archPartner = __NULL__;
		if (prey.m_archMove == ARCHMOVE_GRABBED) {
			ArchCharge_SetMove(prey, ARCHMOVE_NONE);
			prey.RemoveVFlags(VFL_FROZEN);
			if (!prey.HasVFlags(VFL_FAKESPEC)) {
				prey.solid = SOLID_SLIDEBOX;
			}
			prey.velocity = g_vec_null;
			if (arch && is.Alive(prey)) {
				ArchSlam_FreeSpot(arch, prey);
			}
		}
	}
}

/** An axe hit that did damage: one stack per swing, however often it hits. */
void
ArchGrab_OnAxeHit(entity e)
{
	ncPlayer arch = (ncPlayer)e;
	/* the shoulder charge shares the weapon name but is no swing */
	if (!ArchCharge_Hero(arch) || arch.m_archSwingStacked || arch.m_archMove == ARCHMOVE_DASH) {
		return;
	}
	arch.m_archSwingStacked = true;
	ArchGrab_AddStack(arch);
}

/** The lost mini game, a grab while doomed, or Doom running out. */
void
ArchGrab_Kill(entity archEnt, entity preyEnt, vector dir)
{
	ncPlayer arch = (ncPlayer)archEnt;
	ncPlayer prey = (ncPlayer)preyEnt;

	/* The arena boss has 100 HP and takes the fixed boss damage instead. */
	bool boss = (prey.GetDefFloat("stiletto_arch_boss") > 0);
	ncDict damageDecl = spawn(ncDict);
	damageDecl.AddKey("damage", itos(boss ? STILETTO_BOSS_BACKSTAB_DAMAGE : (int)ceil(prey.GetHealth()) + 1i));
	if (boss) {
		damageDecl.AddKey("bossFixedDamage", "1");
	}
	damageDecl.AddKey("noArmor", "1");
	damageDecl.AddKey("noGod", "1");
	damageDecl.AddKey("unblockable", "1");
	damageDecl.AddKey("archGrab", "1");
	damageDecl.AddKey("knockback", "300");
	damageDecl.AddKey("meleeImpact", "2");
	damageDecl.AddKey("weapon", "weapon_archstiletto");
	prey.Damage(arch, arch, damageDecl, 1.0, dir, prey.origin);
	remove(damageDecl);
	prey.StartSoundDef("Player.ArchPiledrive", CHAN_AUTO, true);
}

static void
ArchGrab_Escape(ncPlayer arch, ncPlayer prey)
{
	/* A reset for both: nobody is left standing for a free hit. Arch keeps
	 * his hands, the prey has to wait, and the gap is a Guard pushback's. */
	ArchGrab_Release(arch);
	MeleeClash_PushAway(arch, prey.origin, autocvar_stiletto_guard_pushback, 0);
	MeleeClash_PushAway(prey, arch.origin, autocvar_stiletto_guard_pushback, 0);
	prey.m_archEscapeLock = ARCHGRAB_ESCAPE_LOCK;
	prey.m_stilettoInvulnEnd = max(prey.m_stilettoInvulnEnd, time + ARCHGRAB_ESCAPE_LOCK);
	prey.SendFlags |= PLAYER_VELOCITY | PLAYER_FLAGS | PLAYER_STILETTO;
	arch.SendFlags |= PLAYER_VELOCITY;
	arch.StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);
	prey.StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);
	/* where losing would have killed, getting out still leaves Doom */
	int stacks = GRABINFO_STACKS(arch.m_grabInfo);
	if (stacks >= ARCHGRAB_KILL_STACKS) {
		ArchDoom_Place(arch, prey, (stacks >= ARCHDOOM_SHORT_STACKS) ? ARCHDOOM_SHORT_START : ARCHDOOM_START);
	}
}

/* Arch loses a beat by matching, and by not choosing when the prey did. */
static bool
ArchGrab_Matched(int archPick, int preyPick)
{
	return (preyPick != 0i && (archPick == preyPick || archPick == 0i));
}

static int
ArchGrab_FinalPick(ncPlayer pl)
{
	/* bots: any direction that is on offer */
	if (clienttype(pl) == CLIENTTYPE_BOT && !pl.m_grabPick) {
		int mask = GRABINFO_MASK(pl.m_grabInfo);
		int pick = 1i + (int)floor(random() * 3.999f);
		while (!(mask & (1i << (pick - 1i)))) {
			pick = (pick % 4i) + 1i;
		}
		return pick;
	}
	return pl.m_grabPick;
}

/* Won, or no mini game to play: his arm comes down, then the result. */
static void
ArchGrab_Choke(ncPlayer arch, ncPlayer prey)
{
	float left = arch.m_grabBeatEnd - time;

	if (left <= ARCHGRAB_SLAM && !(arch.m_grabInfo & GRABINFO_SLAM)) {
		arch.m_grabInfo |= GRABINFO_SLAM;
		prey.m_grabInfo |= GRABINFO_SLAM;
		arch.SendFlags |= PLAYER_HERO_ACTIONS;
		prey.SendFlags |= PLAYER_HERO_ACTIONS;
		ArchCharge_Gesture(arch, "Arch_GrabFinish");
	}
	if (left > 0.0f) {
		return;
	}

	vector dir = anglesToForward([0, arch.m_archMoveYaw, 0]);
	/* letting go stops his gesture; this one still has its follow-through */
	float follow = arch.anim_top_delay;
	ArchGrab_Release(arch);
	arch.anim_top_delay = follow;
	arch.m_timeUntilNextAttack = max(arch.m_timeUntilNextAttack, ARCHDOOM_RECOVER);
	if (prey.m_doomInfo || GRABINFO_STACKS(arch.m_grabInfo) >= ARCHGRAB_KILL_STACKS) {
		ArchDoom_Clear(prey);
		ArchGrab_Kill(arch, prey, dir);
		return;
	}
	ArchDoom_Place(arch, prey, ARCHDOOM_START);
	if (!Stiletto_Combat_IsArenaBoss(prey) && !prey.GetDefFloat("stiletto_arch_boss")) {
		/* stays where he put them; the clock starts on the floor */
		prey.m_stilettoPunishState = STILETTO_PUNISH_DOOMSLAM;
		prey.m_stilettoPunishTime = 0.0f;
		prey.velocity = [0, 0, -STILETTO_PUNISH_FALL_SPEED];
	}
	prey.RemoveFlags(FL_ONGROUND);
	prey.SendFlags |= PLAYER_VELOCITY | PLAYER_FLAGS | PLAYER_STILETTO | PLAYER_HERO_ACTIONS;
	prey.StartSoundDef("Player.ArchPiledrive", CHAN_AUTO, true);
}

/* Beats run on server time. Either player's commands may turn the page, so a
 * silent connection on one side cannot hold the other forever. */
void
ArchGrab_Tick(entity archEnt, entity callerEnt)
{
	ncPlayer arch = (ncPlayer)archEnt;
	ncPlayer caller = (ncPlayer)callerEnt;
	ncPlayer prey = (arch && !wasfreed(arch)) ? ArchCharge_Partner(arch) : __NULL__;

	if (!prey || !is.Alive(arch) || !is.Alive(prey) || arch.m_archMove != ARCHMOVE_HOLD
	    || prey.m_archMove != ARCHMOVE_GRABBED || prey.m_archPartner != arch
	    || prey.HasVFlags(VFL_FAKESPEC) || arch.HasVFlags(VFL_FAKESPEC)) {
		ArchGrab_Release(caller);
		return;
	}
	ArchGrab_Carry(arch, prey);
	if (arch.m_grabInfo & GRABINFO_CHOKE) {
		ArchGrab_Choke(arch, prey);
		return;
	}
	if (arch.anim_top_delay <= input_timelength && caller == arch) {
		ArchCharge_Gesture(arch, "Arch_GrabHold");
	}
	if (time < arch.m_grabBeatEnd) {
		return;
	}

	int info = arch.m_grabInfo;
	int stacks = GRABINFO_STACKS(info);
	if (info & GRABINFO_GAP) {
		/* seen enough of the last picks: the next beat starts */
		ArchGrab_SetInfo(arch, prey, (info & ~(GRABINFO_GAP | (15i << 9i)))
		    | (ArchGrab_RollMask(stacks, GRABINFO_MASK(info)) << 9i), ArchGrab_BeatTime(stacks));
		arch.StartSoundDef("Player.WallJump", CHAN_AUTO, true);
		return;
	}
	int archPick = ArchGrab_FinalPick(arch);
	int preyPick = ArchGrab_FinalPick(prey);
	int matches = GRABINFO_MATCHES(info);
	int beat = GRABINFO_BEAT(info) + 1i;

	if (ArchGrab_Matched(archPick, preyPick)) {
		matches++;
	}
	if (autocvar_arch_charge_debug) {
		print(sprintf("[arch_grab] beat %i/%i arch=%i prey=%i matches=%i/%i\n", beat,
			ArchGrab_Beats(stacks), archPick, preyPick, matches, ARCHGRAB_NEEDED));
	}
	if (matches >= ARCHGRAB_NEEDED) {
		ArchGrab_Escape(arch, prey);
		return;
	}
	/* out of beats, or too few left to still get away */
	if (matches + ArchGrab_Beats(stacks) - beat < ARCHGRAB_NEEDED) {
		ArchGrab_SetInfo(arch, prey, stacks | GRABINFO_CHOKE, ARCHGRAB_SLAM);
		ArchGrab_Choke(arch, prey);
		return;
	}
	ArchGrab_SetInfo(arch, prey, stacks | (beat << 3i) | (matches << 7i)
	    | (GRABINFO_MASK(info) << 9i) | GRABINFO_GAP
	    | (archPick << 13i) | (preyPick << 16i), ARCHGRAB_GAP);
}

/** Server, after physics: does the dash or the grab reach someone? */
void
ArchCharge_PostMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	entity hit;

	if (pl.m_archMove == ARCHMOVE_GRAB && pl.m_archMoveTime < ARCHGRAB_REACH) {
		hit = ArchCharge_Probe(pl);
		if (hit && ArchGrab_ValidPrey(pl, hit)) {
			ArchGrab_Begin(pl, (ncPlayer)hit);
		}
		return;
	}
	if (pl.m_archMove != ARCHMOVE_DASH || pl.m_archDashHit || pl.m_archMoveTime >= ARCHDASH_TIME) {
		return;
	}
	hit = ArchCharge_Probe(pl);
	if (!hit || !ArchCharge_Enemy(pl, hit)) {
		return;
	}
	ncSurfacePropEntity victim = (ncSurfacePropEntity)hit;
	if (!victim.IsVulnerable || !victim.IsVulnerable()) {
		return;
	}
	vector dir = anglesToForward([0, pl.m_archMoveYaw, 0]);
	ncDict damageDecl = spawn(ncDict);
	damageDecl.AddKey("damage", itos(ARCHDASH_DAMAGE));
	damageDecl.AddKey("weapon", "weapon_archstiletto");
	damageDecl.AddKey("guardParry", "1");
	damageDecl.AddKey("melee", "1");
	damageDecl.AddKey("meleeImpact", "2");
	damageDecl.AddKey("knockback", itos(ARCHDASH_PUSH));
	pl.m_archDashHit = true;
	victim.Damage(pl, pl, damageDecl, 1.0, dir, hit.origin);
	remove(damageDecl);
	/* the charge spends itself on whoever it hits */
	if (pl.m_archMove == ARCHMOVE_DASH) {
		pl.m_archMoveTime = ARCHDASH_TIME;
	}
}
#endif
