/*
 * Copyright (c) 2016-2024 Vera Visions LLC.
 *
 * Permission to use, copy, modify, and distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF MIND, USE, DATA OR PROFITS, WHETHER
 * IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING
 * OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
*/

var bool autocvar_g_weaponDebug = false;

#ifdef CLIENT
float(float skel) animgraph_active = #0:animgraph_active;
void(float skel, string param, float val) animgraph_setparam = #0:animgraph_setparam;
void(float skel, string trig) animgraph_trigger = #0:animgraph_trigger;
float(float skel, float dt) animgraph_update = #0:animgraph_update;
#endif

enum
{
	ANIMATIONMODEL_SKELETAL,
	ANIMATIONMODEL_HLMDL_VALVE,
	ANIMATIONMODEL_HLMDL_GOOSE,
};

void
ncPlayer::ncPlayer(void)
{
	_isPlayer = true;

#ifdef CLIENT
	sequence = 0i;
	p_model = 0;
	p_hand_bone = 0i;
	p_model_bone = 0i;
	lastweapon = 0.0f;
	m_weaponAnimSequence = 0;
	vehicle_entnum = 0;
	clsndindex_idle = 0;
#endif

#ifdef SERVER
	voted = 0i;
	m_weaponCookingTime = 0;
	step = 0i;
	m_timeUntilNextFootstep = 0.0f;
	m_underwaterDamageDealt = 0i;
	m_timeUnderwater = 0.0f;
	m_timeUntilNextPainSFX = 0.0f;
	last_used = 0;
	pb_angle_delta = 0.0f;
	pb_player_delta = 0.0f;
	pb_last_angles = g_vec_null;
	m_friendlyFireDamageDealt = 0i;
	m_stilettoInvulnEnd = 0.0f;
	m_stilettoLastDamageTime = 0.0f;
	m_stilettoArchBuffer = 0.0f;
	m_stilettoIsArch = 0i;
#endif

	health = 0;
	sndindex_idle = 0;
	anim_top = 0.0f;
	anim_top_time = 0.0f;
	anim_top_delay = 0.0f;
	anim_bottom = 0.0f;
	anim_bottom_time = 0.0f;
	viewzoom = 0;
	m_timeUntilNextAttack = 0.0f;
	m_timeUntilNextIdle = 0.0f;
	m_timeUntilReloaded = 0.0f;
	m_heroMeleeHolster = 0.0f;
	m_heroMeleeCooldown = 0.0f;
	m_vagrantKnifeAway = 0.0f;
	m_meleeClashLock = 0.0f;
	m_timeSinceJump = 0.0f;
	m_timeSinceTeleport = 0.0f;
	m_punchAngle = g_vec_null;
	m_punchVelocity = g_vec_null;
	m_weaponAnimSequence = 0i;
	m_weaponAnimTime = 0.0f;
	activeweapon = 0;
	m_itemList_net = 0;
	vehicle = 0;
	m_pmoveHookVelocity = g_vec_null;
	m_pmoveVars = 0;
	m_holdingEntity = 0;
	m_stilettoGrappleCharges = 3;
	m_stilettoGrappleChargeTimers[0] = 0.0f;
	m_stilettoGrappleChargeTimers[1] = 0.0f;
	m_stilettoGrappleChargeTimers[2] = 0.0f;
	m_stilettoGrappleUsedInMidair = false;
	m_stilettoWallNorm = g_vec_null;
	m_stilettoWallJumpCooldown = 0.0f;
	m_limbDisarmTime = 0.0f;
	m_archEscapeLock = 0.0f;
	m_limbSlowTime = 0.0f;
	m_limbSlowTotal = 0.0f;
	m_stilettoAirDodgeCharges = 1.0f;
	m_stilettoAirStallCharges = 1.0f;
	m_stilettoDoubleJumpCharges = 0.0f;
	m_julietChargeLevel = 0.0f;
	m_julietStoredCharge = 0.0f;
	m_julietReloadSequence = 0i;
	m_julietOrbsOut = 0i;
	m_julietCharging = 0;
	m_julietDashRecovery = 0.0f;
	m_julietMoveLatch = 0;
	m_stilettoAirStallTime = 0.0f;
	m_stilettoDashAddVel = g_vec_null;
	m_stilettoParryTime = 0.0f;
	m_stilettoAirTime = 0.0f;
	m_stilettoWallRunTime = 0.0f;
	m_stilettoWallRunNorm = g_vec_null;
	m_stilettoWallRunLockTime = 0.0f;
	m_stilettoWallRunLockNorm = g_vec_null;
	m_stilettoClingDashTime = 0.0f;
	m_stilettoClingDashDir = g_vec_null;
	m_stilettoWallTapTime = 0.0f;
	m_stilettoClingWindup = 0.0f;
	m_stilettoClingWindupAct = 0.0f;
	m_stilettoPunishState = 0i;
	m_stilettoPunishTime = 0.0f;
	m_stilettoBackstabSlowTime = 0.0f;
	m_julietOrbDebuffTime = 0.0f;
	m_julietOrbInside = 0.0f;
	m_stilettoSnareInside = 0.0f;
	m_stilettoLungeCharging = 0i;
	m_stilettoLungeCharge = 0.0f;
	m_stilettoLungeSeqStrength = 0.0f;
	m_stilettoLungeFlight = 0i;
	m_stilettoLungeCooldown = 0.0f;
	m_stilettoLungeLaunch = 0i;
	m_stilettoLungeQuickTime = 0.0f;
	m_archMove = 0i;
	m_archMoveTime = 0.0f;
	m_archMoveYaw = 0.0f;
	m_archGrabHits = 0i;
	m_archMeleeHits = 0i;
	m_archBackHits = 0i;
	m_archRecentHit = 0.0f;
	m_archNeedRelease = 0i;
	m_archGrabWindow = 0.0f;
	m_grabInfo = 0i;
	m_grabBeatLeft = 0.0f;
	m_doomInfo = 0i;
	m_archSlam = 0i;
	m_archInstallMode = 0i;
	m_archInstall = 0i;
	m_stilettoToolPunishUntil = 0.0f;
	m_stilettoToolAirborne = false;
	m_stilettoPrevButtons = 0;
	m_stilettoGrappleHeld = 0;
	m_stilettoGrappleActionHeld = 0;
	m_stilettoJumpKicked = false;
#ifdef SERVER
	m_heroMeleeWeapon = __NULL__;
	m_heroWarpKnife = __NULL__;
	m_heroToolHeld = false;
	m_heroWarpThrowTime = 0;
	m_heroWarpNextTime = 0;
	m_heroWarpPickupHoldStart = 0;
	m_heroWarpReloadEnd = 0;
#endif

#ifdef SERVER
	/* EntityDef_Precaches only runs while g_ents_initialized is false
	 * (worldspawn). Player spawn / ChangeToClass happens after that, so
	 * snd_* keys on player.def never enter the sound table unless we
	 * precache them here â€” same as AirDash, which has no def key at all. */
	precache.Sound("Player.AirDash");
	precache.Sound("Player.AirStall");
	precache.Sound("Player.WallJump");
	precache.Sound("Player.Pain");
	precache.Sound("Player.FleshImpact");
	precache.Sound("Player.BlockImpact");
#endif
}

/* Turns a client-supplied entity number into a weapon, or world when the
   number does not name a live weapon. The number comes straight from
   input_cursor_entitynumber, so it can be stale (the weapon was freed and its
   slot reused by something else) or made up. Check the type before calling
   any item method: on an entity that is not an ncItem the method fields are
   NULL, and calling one aborts the whole server on stock FTE. */
ncWeapon
GetWeaponEntity(int theclientsnumber)
{
	ncWeapon e;

	if (theclientsnumber <= 0i) {
		return (__NULL__);
	}

	e = (ncWeapon)edict_num((float)theclientsnumber);

	if (!e || wasfreed(e)) {
		return (__NULL__);
	}

	/* not an item/weapon at all, or its class constructor has not run */
	if (e._isWeapon != true || !e.IsWeapon) {
		return (__NULL__);
	}

	if (e.IsWeapon() == false) {
		return (__NULL__);
	}

	return (e);
}


bool
ncPlayer::CanPickupEntity(ncEntity toPickUp, float massLimit, float sizeLimit)
{
	if (!toPickUp) {
		return (false);
	}

	if (massLimit > 0.0 && toPickUp.GetMovetype() == MOVETYPE_PHYSICS) {
		ncPhysicsEntity physicsEntity = (ncPhysicsEntity)toPickUp;
		float entityMass = physicsEntity.GetMass();

		if (entityMass > massLimit) {
			EntError("%s (%d) is above mass limit (%d kg > %d kg)", toPickUp.classname, num_for_edict(toPickUp), entityMass, massLimit);
			return (false);
		}
	}

	if (sizeLimit > 0.0) {
		vector entitySize = GetSize();

		/* if any dimension  is above the size limit, prevent it */
		if (entitySize[0] > sizeLimit ||
			entitySize[1] > sizeLimit ||
			entitySize[2] > sizeLimit) {
			EntError("%s (%d) is above size limit (%v > %d)", toPickUp.classname, num_for_edict(toPickUp), entitySize, sizeLimit);
			return (false);
		}
	}

	return (true);
}

/* Head bone height of the stock player models, for defs without a
 * camera_head_height. */
#define THIRDPERSON_STOCK_HEADHEIGHT 61

var float autocvar_pm_thirdPersonHeadHeight = 88;

/* The camera distances are for a Deadlock-sized hero. Shrink or grow the rig
 * with our model, so every hero fills about the same part of the screen. */
float
ncPlayer::ThirdPersonCameraScale(void)
{
	float headHeight = 0;

	if (autocvar_pm_thirdPersonHeadHeight <= 0)
		return 1;
	if (STRING_SET(declclass))
		headHeight = GetDefFloat("camera_head_height");
	if (headHeight <= 0)
		headHeight = THIRDPERSON_STOCK_HEADHEIGHT;
	if (scale > 0)
		headHeight *= scale;
	return headHeight / autocvar_pm_thirdPersonHeadHeight;
}

void
ncPlayer::SharedInputFrame(void)
{
	if (HasVFlags(VFL_INCAPACITATED)) {
		input_cursor_entitynumber = 0;
		return;
	}
	/* if spectator, we want to make sure we call this */
	if (!Client_InIntermission() && IsFakeSpectator()) {
		ncSpectator::SharedInputFrame();
		return;
	}

	/* here is where we check if the clients' desired weapon object exists,
	   is valid and is assigned to us. clients may send outdated or straight
	   up bogus values to mess with the server game. any checks go here
	   as this is where they'll be received first. */
	if (input_cursor_entitynumber) {
		/* world unless it names a live weapon (see GetWeaponEntity) */
		ncWeapon nextWeapon = GetWeaponEntity(input_cursor_entitynumber);
		/* a weapon that is not ours is ignored like any other bad value:
		   the request is dropped, the rest of the input frame still runs */
		if (nextWeapon && nextWeapon.owner != this) {
			nextWeapon = __NULL__;
		}
		input_cursor_entitynumber = 0;

		/* A delayed selection can name a freed weapon slot now occupied by
		 * another owned entity (e.g. NSXRInput after a round respawn). Check
		 * the type tag and class readiness without calling a virtual method. */
		if (!nextWeapon || !is.Weapon(nextWeapon) || !nextWeapon.IsWeapon) {
			return;
		}

		if (nextWeapon.owner != this || !HasExactItem(nextWeapon)) {
			return;
		}

		if (nextWeapon != m_activeWeapon) {
			ncWeapon oldWeapon = m_activeWeapon;
			m_activeWeapon = nextWeapon;
			m_activeWeapon._SwitchedToCallback();

			/* The previous active reference can be stale for the same reason. */
			if (oldWeapon && !wasfreed(oldWeapon) && is.Weapon(oldWeapon)
				&& oldWeapon.IsWeapon && oldWeapon.owner == this && HasExactItem(oldWeapon)) {
				oldWeapon._SwitchedFromCallback();
			}
		}
	}
}

bool
ncPlayer::IsRealSpectator(void)
{
	return (false);
}

bool
ncPlayer::IsDead(void)
{
	/* Recoverable incapacitation keeps the normal camera and HUD. */
	if (HasVFlags(VFL_INCAPACITATED)) return false;
	return (health > 0) ? (false) : true;
}

bool
ncPlayer::IsPlayer(void)
{
	return (true);
}

bool
ncPlayer::IsFakeSpectator(void)
{
	return HasVFlags(VFL_FAKESPEC);
}

bool
ncPlayer::CanSprint(void)
{
	if ((IsProne() == true) || (IsCrouching() == true))
		return (false);

	return m_pmoveVars.pm_runspeed > 0 ? (true) : false;
}

bool
ncPlayer::CanProne(void)
{
	return (false);
}

bool
ncPlayer::CanLean(void)
{
	return (false);
}

bool
ncPlayer::CanCrouch(void)
{
	return m_pmoveVars.pm_crouchheight > 0 ? (true) : false;
}

void
ncPlayer::_UpdatePMoveVars(void)
{
	if (m_pmoveVars) {
		m_pmoveVars.Destroy();
		m_pmoveVars = 0;
	}

	m_pmoveVars = spawn(ncPMoveVars);
	m_pmoveVars.LinkToEntity(declclass);
}

void
ncPlayer::PreFrame(void)
{
#ifdef CLIENT
	/* A recorded client slot is a snapshot, not a live prediction owner. */
	if (isdemo() || Util_IsPaused()) {
		return;
	}

	/* this is where a game/mod would decide to add more prediction rollback
	 * information. */
	PredictPreFrame();

	ncItem itemEntry = m_itemList;
	ncItem oldItem = __NULL__;

	while (itemEntry) {
		oldItem = oldItem;

		if (itemEntry && !wasfreed(itemEntry))
		if (itemEntry._isItem == true && itemEntry.PredictPreFrame) {
			itemEntry.PredictPreFrame();
		}

		/* sanity checks */
		if (itemEntry == itemEntry.m_nextItem || itemEntry.m_nextItem == m_itemList) {
			itemEntry = __NULL__;
		} else {
			itemEntry = (ncItem)itemEntry.m_nextItem;
		}

		/* we may have reached the end of an entity that isn't parsed yet? */
		if (itemEntry) {
			if (!STRING_SET(itemEntry.declclass)) {
				itemEntry = __NULL__;
			}
		}
	}

	if (vehicle) {
		ncVehicle veh = (ncVehicle)vehicle;
		veh.PredictPreFrame();
	}

	/* run physics code for all the input frames which we've not heard back
	 * from yet. This continues on in Player_ReceiveEntity! */
	for (float i = sequence + 1; i <= clientcommandframe; i++) {
		bool inputPackets = getinputstate(i);

		if (inputPackets == false) {
			continue;
		}

		/* don't do partial frames, aka incomplete input packets */
		if (input_timelength <= 0) {
			break;
		}

		if (i == clientcommandframe){
			CSQC_Input_Frame();
		}

		/* this global is for our shared random number seed */
		input_sequence = i;

		/* run our custom physics */
		Physics_Run();
	}
#endif
}
void
ncPlayer::PostFrame(void)
{
#ifdef CLIENT
	/* Do not roll back the pose advanced by predraw during demo playback. */
	if (isdemo() || Util_IsPaused()) {
		return;
	}

	/* give the game/mod a chance to roll back its values too */
	PredictPostFrame();

	ncItem itemEntry = m_itemList;

	while (itemEntry) {
		if (itemEntry.PredictPostFrame) {
			itemEntry.PredictPostFrame();
		}
		itemEntry = (ncItem)itemEntry.m_nextItem;
	}

	setorigin(this, origin);  /* update bounds */

	if (vehicle) {
		ncVehicle veh = (ncVehicle)vehicle;
		veh.PredictPostFrame();
		setorigin(veh, veh.origin);
	}
#endif
}

void
ncPlayer::ProcessInput(void)
{
	if (HasVFlags(VFL_INCAPACITATED)) {
		input_buttons = 0;
		impulse = 0;
		return;
	}
	bool canfire = true;
	ncVehicle veh = (ncVehicle)vehicle;

	//printf("%d\n", input_buttons);

	if (Util_IsPaused())
		return;

	ncXRManager::InputFrame(this);

	if (!Client_InIntermission() && IsFakeSpectator()) {
		ncSpectator::ProcessInput();
		SpectatorTrackPlayer();
		return;
	}

	/* allow vehicles to prevent weapon logic from happening */
	if (vehicle && !Client_InIntermission()) {
		if (veh.PlayerInput)
			veh.PlayerInput();
	}

#ifdef SERVER
	ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();

	if (rules.m_iIntermission) {
		rules.IntermissionEnd();
		return;
	} else if (is.Alive(this) == false) {
		/* don't go when left click was held... */
		if (input_buttons & INPUT_PRIMARY && !(gflags & GF_SEMI_TOGGLED)) {
			if (TimeSinceDeath() > 1.0f) {
				rules.PlayerRequestRespawn(this);
			}
		} else if (input_buttons & INPUT_PRIMARY) {
			gflags &= ~GF_SEMI_TOGGLED; /* this is usually done in the weapon code, which won't be run. */
		}
	}

	/* handle use button presses */
	if (input_buttons & INPUT_USE)
		InputUse_Down();
	else
		InputUse_Up();

	/* handle impulse commands */
	rules.ImpulseCommand(this, impulse);
	impulse = 0;
#endif

	if (m_nuclideFlags & VFL_HOLDING) {
		canfire = false;
	}

	/* throw it if we're holding something */
	if (m_nuclideFlags & VFL_HOLDING && input_buttons & INPUT_PRIMARY) {
#ifdef SERVER
		ncEntity heldProp = (ncEntity)m_holdingEntity;
		m_holdingEntity = false;
		heldProp.m_holdingPlayer = __NULL__;
		heldProp.think = __NULL__;
		heldProp.nextthink = 0.0f;
		heldProp.m_lastHeldTime = time;
		heldProp.SetVelocity(anglesToForward(GetViewAngle()) * 1024.0f);
#endif
		m_nuclideFlags &= ~VFL_HOLDING;
	}

	/* can't fire in some vehicles */
	if (veh)
		if (veh.PreventPlayerFire() == true)
			canfire = false;

	/* can't fire when dead, sorry. */
	if (health <= 0)
		canfire = false;

	/* Hero tools/melee before active-weapon primary/secondary/reload.
	 * Shared replay so movement-affecting edges (lunge) predict; spawn/damage
	 * side effects stay behind SERVER inside HeroActions_*. */
	if (health > 0) {
		HeroActions_InputFrame(this, input_buttons, m_stilettoPrevButtons);
	}

	/* ArchStiletto: holding primary charges, a tap comes out as a press. */
	input_buttons = ArchCharge_FilterPrimary(this, input_buttons, canfire);

	if (canfire == false) {
		if (m_activeWeapon) {
			m_activeWeapon.Release();
		}

		return;
	}

	if (wasfreed(m_activeWeapon) || m_activeWeapon._isWeapon != true) {
		m_activeWeapon = __NULL__;
		return;
	}

	if (!m_activeWeapon) {
		return;
	}

	/* On the very first prediction frame the weapon entity may have been found
	   by findentity() in PredictPostFrame but its CSQC class constructor has not
	   run yet (CSQC_Ent_Update for that entity slot is still pending in the same
	   network frame).  In that window _isWeapon can be true while every vtable
	   function field is still zero â€” exactly the NULL-function crash reported.
	   _WeaponStoppedFiring is virtual (see Weapon.h) so its slot is set by
	   spawnfunc_ncWeapon; a null pointer here means the entity is not ready. */
	if (!m_activeWeapon._WeaponStoppedFiring) {
		return;
	}

	m_activeWeapon.velocity = velocity;
	m_activeWeapon.origin = origin;
	m_activeWeapon.Relink();

	m_activeWeapon.InputFrame();

	/* Guard blocks weapon fire and reload. */
	if (!HeroActions_CanAttack(this)) {
		m_activeWeapon._WeaponStoppedFiring();
		m_activeWeapon.Release();
		return;
	}

	/* Hero ALT melee (no viewmodel) holsters the gun for fireRate. */
	if (m_heroMeleeHolster > 0.0f) {
		m_activeWeapon._WeaponStoppedFiring();
		m_activeWeapon.Release();
		return;
	}

	/* weapon system */
	if (input_buttons & INPUT_SECONDARY) {
		m_activeWeapon._SecondaryAttack();
	} else if (input_buttons & INPUT_PRIMARY) {
		m_activeWeapon._PrimaryAttack();
	} else if (input_buttons & INPUT_RELOAD) {
	m_activeWeapon.Reload();
	} else {
	m_activeWeapon._WeaponStoppedFiring();
		m_activeWeapon.Release();
	}
}

/* Both renderers sample the original full-body Psycho clips on the same
 * clock as the root motion and socket traces. The bank is already spent. */
static bool
Juliet_IsPsychoMelee(ncPlayer pl)
{
	return pl.health > 0 && pl.anim_top_delay > 0 && pl.anim_top >= 0
		&& pl.GetDefString("hero_tool") == "juliet"
		&& (pl.anim_top == frameforname(pl.modelindex, "pd_psycho_knife")
		    || pl.anim_top == frameforname(pl.modelindex, "pd_psycho_blade"));
}

static bool
Juliet_IsCannonStrike(ncPlayer pl)
{
	return pl.health > 0 && pl.anim_top_delay > 0 && pl.anim_top >= 0
		&& pl.GetDefBool("upperBodyStrike")
		&& pl.anim_top == frameforname(pl.modelindex, "Attack_Hand_1R");
}

/* FTE lacks AnimGraph. Match its Waist subtree mask using contiguous runs
 * because the IQM interleaves arm, leg and spine bones. */
static void
Juliet_BuildStrikeLayer(ncPlayer pl)
{
	float skel = pl.skeletonindex;
	float waist = skel_find_bone(skel, "Waist");
	float clip = frameforname(pl.modelindex, "ag_strike");
	if (waist <= 0 || clip < 0) return;

	pl.frame = clip;
	pl.frame1time = pl.MeleeGestureTime(pl.anim_top, pl.anim_top_time);
	float count = skel_get_numbones(skel);
	float first = 0;
	for (float bone = waist; bone <= count; bone++) {
		float parent = bone;
		while (parent > waist)
			parent = skel_get_boneparent(skel, parent);
		if (parent == waist) {
			if (!first) first = bone;
		} else if (first) {
			skel_build(skel, pl, pl.modelindex, 0, first, bone - 1, 1);
			first = 0;
		}
	}
	if (first) skel_build(skel, pl, pl.modelindex, 0, first, count, 1);
	pl.frame = pl.anim_bottom;
	pl.frame1time = pl.anim_bottom_time;
}

void
ncPlayer::UpdatePlayerAnimation_Skeletal(float timelength)
{
	if (!skeletonindex) {
		skeletonindex = skel_create(modelindex);
	}

#ifdef CLIENT
	/* When the model has a runtime .animgraph, UpdatePlayerAnimGraph() drives
	 * skeletonindex once per render frame (avoiding prediction-replay jitter).
	 * Allow clazy_anim to bypass the graph when inspecting raw clips. */
	if (skeletonindex && checkbuiltin(animgraph_active) && animgraph_active(skeletonindex)) {
		bool agBypass = false;
		if (classname == "hero_clazy") {
			string agPin = cvar_string("clazy_anim");
			if (STRING_SET(agPin) && agPin != "off")
				agBypass = true;
		}
		if (!agBypass) {
			angles[0] = 0.0f;
			angles[1] = m_agInit ? m_agBodyYaw : v_angle[1];
			angles[2] = 0.0f;
			return;
		}
	}
#endif

	/* hack, we can't play the animations in reverse the normal way */
	if (frame1time < 0.0f) {
		frame1time = 10.0f;
	}

	angles[0] = 0.0f;
	angles[1] = v_angle[1];
	angles[2] = 0.0f;

	/* Native full-body rigs have no Bip01 torso split. Opt-in heroes play
	 * their networked gesture on the whole skeleton for its exact duration.
	 * Keep attack yaw aligned with the server's weapon-socket traces. */
	if (health > 0 && anim_top_delay > 0.0f && anim_top != ACTIVITY_NOTFOUND
	    && (GetDefBool("fullBodyGestures") || Juliet_IsPsychoMelee(this))) {
		frame = anim_top;
		frame1time = MeleeGestureTime(anim_top, anim_top_time);
		skel_build(skeletonindex, this, modelindex, 0, 0, 0, 1);
		return;
	}

	float fCorrect = dotproduct(velocity, anglesToRight([0, v_angle[1], 0])) * 0.25f;

	/* Correct the legs */
	angles[1] -= fCorrect;

	/* TODO: Needs interpolation */
	/* lower body â€” full skeleton (QC 0,0 = all bones; FTE bones are 1-based) */
	frame = anim_bottom;
	frame1time = anim_bottom_time;
	skel_build(skeletonindex, this, modelindex, 0, 0, 0, 1);

	/* Dead: full-body death pose only â€” no aim torso overlay. */
	if (health <= 0) {
		return;
	}

	if (GetDefBool("upperBodyStrike")) {
		if (Juliet_IsCannonStrike(this)) Juliet_BuildStrikeLayer(this);
		return;
	}

	/* Torso overlay needs valid 1-based tag indices (Bip01 HL/CSO). Missing
	 * tags â†’ gettagindex 0; skel_build(0,0) means all bones and nearly
	 * replaces the gait with the aim pose. Full-body IQM (Joker) skips this. */
	if (m_torsoFirst >= 1 && m_torsoLast > m_torsoFirst) {
		frame = anim_top;
		frame1time = anim_top_time;

		/* Up/down aim rides the second blend axis (dim1) of the aim sequence; the
		 * first axis (dim0) is a yaw/roll lean and must stay centered or the torso
		 * twists sideways as you look up or down. */
		subblendfrac = 0.0f;
		subblend2frac = v_angle[0] / 90;

		skel_build(skeletonindex, this, modelindex, 0.001, m_torsoFirst, m_torsoLast );
	} else {
		/* Keep entity frame fields on the gait â€” skeleton already has it. */
		frame = anim_bottom;
		frame1time = anim_bottom_time;
	}

	/* No skel_postmul_bone here â€” the leg correction in angles[1] already hides
	 * foot-skate, and applying the full fCorrect yaw to a single spine bone
	 * compounds with the aim-blend pitch to produce a diagonal lean on strafe. */

}

void
ncPlayer::UpdatePlayerAnimation_Valve(float timelength)
{
	basebone = m_boneSpine;
	frame = anim_top;
	frame1time = anim_top_time;
	baseframe = anim_bottom;
	baseframe1time = anim_bottom_time;

	float fCorrect = dotproduct(velocity, anglesToRight([0, v_angle[1], 0])) * 0.25f;
	bonecontrol1 = -fCorrect;
	bonecontrol2 = bonecontrol1 * 0.5f;
	bonecontrol3 = bonecontrol2 * 0.5f;
	bonecontrol4 = bonecontrol3 * 0.5f;

	angles[1] = v_angle[1] - fCorrect;
	angles[0] = angles[2] = 0;

	/* Up/down aim lives entirely on the second blend axis (dim1) of these
	 * HL/CS player models). The first blend axis (dim0) is a yaw/roll lean on
	 * the upper spine; driving it with pitch makes the torso twist sideways
	 * when looking up or down. Keep dim0 centered.
	 * For genuine 1D-blend models the engine ignores subblend2frac entirely. */
	subblendfrac = 0.0f;
	subblend2frac = v_angle[0] / 90;
}

void
ncPlayer::UpdatePlayerAnimation_Goose(float timelength)
{
	basebone = m_boneSpine;
	baseframe = anim_top;
	baseframe1time = anim_top_time;
	frame = anim_bottom;
	frame1time = anim_bottom_time;

	float fCorrect = dotproduct(velocity, anglesToRight([0, v_angle[1], 0])) * 0.25f;

	subblendfrac = -fCorrect * 0.05f;
	angles[1] = v_angle[1] - fCorrect;
	subblend2frac = v_angle[0] / 90;
	angles[0] = angles[2] = 0;
}

/* this is where it gets mod specific really fast,
   as some models may not even support skeletal animation */
void
ncPlayer::UpdatePlayerAnimation(float timelength)
{
	/* Keep the pose at the instant of freezing, including on remote clients. */
	if (HasVFlags(VFL_INCAPACITATED)) {
		frame = anim_bottom;
		frame1time = anim_bottom_time;
		baseframe = anim_top;
		baseframe1time = anim_top_time;
		return;
	}
	float maxTopTime;
	float maxBottomTime;
	float prevBottom = anim_bottom;
	float oneshot;
	bool dying;
	bool clazyHold;

	dying = (health <= 0);
	clazyHold = false;

	/* Dead: play act_death once and hold the last pose. Skip locomotion/aim. */
	if (dying && m_actDeath != ACTIVITY_NOTFOUND) {
		oneshot = true;
		if (anim_bottom != m_actDeath) {
			anim_bottom = m_actDeath;
			anim_top = m_actDeath;
			anim_bottom_time = 0;
			anim_top_time = 0;
		}
		maxBottomTime = frameduration(modelindex, anim_bottom);
		maxTopTime = maxBottomTime;
		if (anim_bottom_time > maxBottomTime)
			anim_bottom_time = maxBottomTime;
		else if (anim_bottom_time < 0.0f)
			anim_bottom_time = 0;
		anim_top_time = anim_bottom_time;

		switch (m_animBackend) {
		case ANIMATIONMODEL_HLMDL_VALVE:
			UpdatePlayerAnimation_Valve(timelength);
			break;
		case ANIMATIONMODEL_HLMDL_GOOSE:
			UpdatePlayerAnimation_Goose(timelength);
			break;
		case ANIMATIONMODEL_SKELETAL:
			UpdatePlayerAnimation_Skeletal(timelength);
			break;
		}

		anim_bottom_time += timelength;
		anim_top_time = anim_bottom_time;
		if (maxBottomTime > 0 && anim_bottom_time > maxBottomTime)
			anim_bottom_time = anim_top_time = maxBottomTime;
		return;
	}

	/* hero_clazy: clazy_anim <framegroup name or index> holds that clip
	 * instead of idle/walk/run. "off" or empty returns to the gait.
	 * Names are the engine's 31-character framegroup names. */
	if (classname == "hero_clazy") {
		string clazyPin = cvar_string("clazy_anim");

		if (STRING_SET(clazyPin) && clazyPin != "off") {
			float clazySeq = frameforname(modelindex, clazyPin);

			if (clazySeq < 0) {
				float clazyNum = stof(clazyPin);

				if (clazyNum != 0 || clazyPin == "0")
					clazySeq = clazyNum;
			}
			if (clazySeq >= 0) {
				if (anim_bottom != clazySeq) {
					anim_bottom_time = 0;
					anim_top_time = 0;
				}
				anim_bottom = clazySeq;
				anim_top = clazySeq;
				clazyHold = true;
			}
		}
	}

	if (clazyHold == false) {
	if (anim_top_delay <= 0.0f) {
		anim_top = m_actAim;
	}

	if (vlen(velocity) < 1) {
		if (IsCrouching()) {
			anim_bottom = m_actIdleCrouch;
		} else if (IsProne()) {
			anim_bottom = m_actIdleProne;
		} else {
			anim_bottom = m_actIdle;
		}
	} else if (vlen(velocity) < 200) {
		/* Was <150 walk / >200 run with a 150..200 dead zone that left the
		 * previous gait stuck (often idle) while still clearly moving. */
		if (IsCrouching()) {
			anim_bottom = m_actWalkCrouch;
		} else if (IsProne()) {
			anim_bottom = m_actWalkProne;
		} else {
			anim_bottom = m_actWalk;
		}
	} else {
		if (IsCrouching()) {
			anim_bottom = m_actWalkCrouch;
		} else if (IsProne()) {
			anim_bottom = m_actWalkProne;
		} else {
			anim_bottom = m_actRun;
		}
	}

	/* airborne: override the leg gait with the jump/fall pose. Only when the
	 * model actually defines act_jump, so other games are unaffected. */
	if (m_actJump != ACTIVITY_NOTFOUND) {
		if (!(flags & FL_ONGROUND) && waterlevel < 2) {
			if (!IsCrouching() && !IsProne()) {
				anim_bottom = m_actJump;
			}
		}
	}

	/* Keep the native charge pose for fallback rendering. Air clip in air; ground
	 * clip on ground. Landing snaps to the ground clip's last frame. */
	if (m_julietCharging) {
		float chargeAct;

		if (flags & FL_ONGROUND) {
			chargeAct = m_actCharge;
		} else {
			chargeAct = m_actChargeAir;
		}
		if (chargeAct != ACTIVITY_NOTFOUND) {
			anim_bottom = chargeAct;
		}
	} else if (m_julietDashRecovery > 0.0f
	    && m_actChargeDodge != ACTIVITY_NOTFOUND) {
		/* Dodge-cancel recovery: Smash air-escape, not walk/run/jump. */
		anim_bottom = m_actChargeDodge;
	}
	}

	if (anim_top == ACTIVITY_NOTFOUND) {
		if (m_actAim == ACTIVITY_NOTFOUND) {
			anim_top = anim_bottom;
		}
	}

	/* BYTE-networked anim indices; NOTFOUND (-1) becomes 255 and picks garbage. */
	if (anim_bottom == ACTIVITY_NOTFOUND)
		anim_bottom = 0;
	if (anim_top == ACTIVITY_NOTFOUND)
		anim_top = anim_bottom;

	if (HasVFlags(VFL_INVEHICLE)) {
		float rq = -1;
		ncVehicle veh = (ncVehicle)vehicle;

		if (veh) {
			rq = veh.DriverAnimation();
		}

		if (rq == -1) {
			//anim_top = ANIMATION_CAR_SIT_IDLE;
			//anim_bottom = ANIMATION_CAR_SIT_IDLE;
			angles = vehicle.angles;
		} else {
			anim_top = rq;
			anim_bottom = rq;
			angles = vehicle.angles;
		}
	}

	/* Jump/crouch are one-shots: play once and hold. Guard crouch by actual
	 * crouch state (and distinct clip id) so reusing idle/walk clips for crouch
	 * never freezes standing locomotion on its last frame. */
	oneshot = (anim_bottom == m_actJump
		|| (IsCrouching() && (anim_bottom == m_actIdleCrouch
		    || (anim_bottom == m_actWalkCrouch && !GetDefBool("loopCrouchWalk")))
			&& anim_bottom != m_actIdle && anim_bottom != m_actWalk)
		|| anim_bottom == m_actCharge
		|| anim_bottom == m_actChargeAir
		|| anim_bottom == m_actChargeDodge);
	if (oneshot && anim_bottom != prevBottom) {
		/* Landing mid-charge: keep the held pose, don't replay ground wind-up. */
		if (m_julietCharging
		    && anim_bottom == m_actCharge
		    && prevBottom == m_actChargeAir) {
			anim_bottom_time = frameduration(modelindex, anim_bottom);
		} else {
			anim_bottom_time = 0;
		}
	}

	maxTopTime = frameduration(modelindex, anim_top);
	maxBottomTime = frameduration(modelindex, anim_bottom);

	if (oneshot) {
		if (anim_bottom_time > maxBottomTime)
			anim_bottom_time = maxBottomTime;
		else if (anim_bottom_time < 0.0f)
			anim_bottom_time = 0;
	} else if (maxBottomTime > 0.0f) {
		if (anim_bottom_time > maxBottomTime) {
			anim_bottom_time = (anim_bottom_time - maxBottomTime);
		} else if (anim_bottom_time < 0.0f) {
			anim_bottom_time = (maxBottomTime + anim_bottom_time);
		}
	}

	/* Timed gestures use elapsed real time, which may exceed the source
	 * clip duration when slowed or eased. Their pose sampler clamps the end;
	 * wrapping here would replay the beginning before recovery finishes. */
	if (anim_top_delay > 0.0f && (GetDefBool("fullBodyGestures") || Juliet_IsPsychoMelee(this))) {
		anim_top_time = max(0, anim_top_time);
	} else if (maxTopTime > 0.0f) {
		if (anim_top_time > maxTopTime) {
			anim_top_time = (anim_top_time - maxTopTime);
		} else if (anim_top_time < 0.0f) {
			anim_top_time = (maxTopTime + anim_top_time);
		}
	}

	switch (m_animBackend) {
	case ANIMATIONMODEL_HLMDL_VALVE:
		UpdatePlayerAnimation_Valve(timelength);
		break;
	case ANIMATIONMODEL_HLMDL_GOOSE:
		UpdatePlayerAnimation_Goose(timelength);
		break;
	case ANIMATIONMODEL_SKELETAL:
		UpdatePlayerAnimation_Skeletal(timelength);
		break;
	}




	/* timer update last */
	/* top animation is always just being incremented */
	anim_top_time += timelength;
	anim_top_delay -= timelength;

	/* we may be walking backwards, thus decrement bottom.
	 * One-shots always run forward â€” reverse gait would pin charge/jump at 0. */
	if (!oneshot && dotproduct(velocity, anglesToForward([0, v_angle[1], 0])) < 0) {
		anim_bottom_time -= timelength;
	} else {
		anim_bottom_time += timelength;
	}

	/* Keep one-shots parked on the last pose (don't let time run away). */
	if (oneshot && maxBottomTime > 0) {
		if (anim_bottom_time > maxBottomTime)
			anim_bottom_time = maxBottomTime;
		else if (anim_bottom_time < 0.0f)
			anim_bottom_time = 0;
	}
}

void
ncPlayer::Event_DrawWeapon(void)
{
	PlayGesture(m_actDraw, -1);
}

void
ncPlayer::Event_FireWeapon(void)
{
	PlayGesture(m_actAttack, -1);
#ifdef SERVER
	ArchDoom_OnShot(this);
#endif
}

void
ncPlayer::Event_ReloadWeaponStart(void)
{
	PlayGesture(m_actReloadStart, -1);
}

void
ncPlayer::Event_ReloadWeapon(void)
{
	PlayGesture(m_actReload, -1);
}

void
ncPlayer::Event_ReloadWeaponEnd(void)
{
	PlayGesture(m_actReloadEnd, -1);
}

void
ncPlayer::Event_HolsterWeapon(void)
{
	PlayGesture(m_actHolster, -1);
}

/* Gesture frames per real second. Boss Installs raise the whole attack clock
 * (arch_install.qc): def-space seconds (hit windows, fireRate, viewmodel
 * knots) elapse ArchInstall_AttackSpeed() times faster than real time, and
 * every caller that compares anim_top_time with def times scales the same way. */
float
ncPlayer::MeleeGestureSpeed(float gestureAnim)
{
	float clock = ArchInstall_AttackSpeed(this);
	string weaponDef = GetDefString("hero_melee_weapon");
	string clip = EntityDef_GetKeyValue(weaponDef, "act_attack");
	if (GetDefString("hero_tool") == "juliet" && frameforname(modelindex, "pd_psycho_blade") == gestureAnim) {
		weaponDef = GetDefString("hero_melee_weapon_stage3");
		clip = EntityDef_GetKeyValue(weaponDef, "act_attack");
	} else if (GetDefString("hero_tool") == "juliet" && frameforname(modelindex, "Attack_Hand_1R") == gestureAnim) {
		weaponDef = GetDefString("hero_melee_weapon_unarmed");
		clip = EntityDef_GetKeyValue(weaponDef, "act_attack");
	}
	if (!STRING_SET(clip) || frameforname(modelindex, clip) != gestureAnim)
		return clock;
	float speed = stof(EntityDef_GetKeyValue(weaponDef, "melee_anim_speed"));
	return (speed > 0 ? speed : 1.0f) * clock;
}

/* Share recovery easing with root motion; preserve Knife's contact timing. */
float
ncPlayer::MeleeGestureTime(float gestureAnim, float elapsed)
{
	float duration = frameduration(modelindex, gestureAnim);
	float sample = max(0, elapsed) * MeleeGestureSpeed(gestureAnim);
	if (GetDefString("hero_tool") == "juliet" && gestureAnim == frameforname(modelindex, "pd_psycho_knife")) {
		float extra = stof(EntityDef_GetKeyValue(GetDefString("hero_melee_weapon"), "melee_anim_ease_out"));
		float tail = min(0.2, duration);
		float start = duration - tail;
		if (extra > 0 && sample > start) {
			float u = bound(0, (sample - start) / (tail + extra), 1);
			sample = start + (tail + extra) * u - extra * u * u;
		}
	}
	return min(sample, duration);
}

void
ncPlayer::PlayGesture(float gestureAnim, float overrideTime)
{
	if (gestureAnim == ACTIVITY_NOTFOUND) {
		return;
	}

	if (overrideTime == -1) {
		overrideTime = frameduration(modelindex, gestureAnim) / MeleeGestureSpeed(gestureAnim);
		if (GetDefString("hero_tool") == "juliet" && gestureAnim == frameforname(modelindex, "pd_psycho_knife"))
			overrideTime += max(0, stof(EntityDef_GetKeyValue(GetDefString("hero_melee_weapon"), "melee_anim_ease_out"))) / MeleeGestureSpeed(gestureAnim);
	}

	anim_top = gestureAnim;
	anim_top_time = 0.0f;
	anim_top_delay = overrideTime;
}

#ifdef CLIENT
/* Length of Stun_End (Tools/make_stun_clips.py END_LEN): it plays inside the
 * lock, so the stun lasts exactly as long as the rules say. */
#define AG_STUN_END_TIME 1.0f

static float
AG_WrapAngle180(float a)
{
	while (a > 180.0f)
		a -= 360.0f;
	while (a < -180.0f)
		a += 360.0f;
	return a;
}

/* Wall-jump trail: a camera-facing ribbon through the torso's recent
 * positions, drawn in QC so every point can fade on its own. Points are
 * sampled while the trail runs (cg_dlWallJumpTrailTime); each fades over
 * cg_dlWallJumpTrailFade seconds, and new points spawn dimmer over the last
 * 40% of the run, so the trail thins and fades out instead of stopping.
 * Drawn from a renderscene wrap, where the view origin is valid. */
#define DLTRAIL_SLOTS 64
#define DLTRAIL_POINTS 64
vector g_dlTrailPos[4096];
float g_dlTrailTime[4096];
float g_dlTrailAmt[4096];
float g_dlTrailCount[64];

static void
DeadlockTrail_Add(int slot, vector pos, float amount)
{
	int base = slot * DLTRAIL_POINTS;
	int n = (int)g_dlTrailCount[slot];
	if (n >= DLTRAIL_POINTS) {
		for (int i = 1; i < n; i++) {
			g_dlTrailPos[base + i - 1] = g_dlTrailPos[base + i];
			g_dlTrailTime[base + i - 1] = g_dlTrailTime[base + i];
			g_dlTrailAmt[base + i - 1] = g_dlTrailAmt[base + i];
		}
		n = DLTRAIL_POINTS - 1;
	}
	g_dlTrailPos[base + n] = pos;
	g_dlTrailTime[base + n] = time;
	g_dlTrailAmt[base + n] = amount;
	g_dlTrailCount[slot] = n + 1;
}

/* The newest point is a live head that follows the body every frame; it is
 * committed (and a new head started) once it is cg_dlWallJumpTrailSpacing
 * units from the last committed point. Spacing is measured against the
 * committed points, never per frame, so the trail is frame-rate independent. */
static void
DeadlockTrail_Sample(int slot, vector pos, float amount)
{
	int base = slot * DLTRAIL_POINTS;
	int n = (int)g_dlTrailCount[slot];
	float spacing = max(1.0f, autocvar(cg_dlWallJumpTrailSpacing, 6));

	if (n < 2) {
		/* need a tail point plus a head before anything can be drawn */
		if (n == 0 || vlen(pos - g_dlTrailPos[base]) > 0.5f) {
			DeadlockTrail_Add(slot, pos, amount);
		}
		return;
	}

	if (vlen(g_dlTrailPos[base + n - 1] - g_dlTrailPos[base + n - 2]) >= spacing) {
		DeadlockTrail_Add(slot, pos, amount);
	} else {
		g_dlTrailPos[base + n - 1] = pos;
		g_dlTrailTime[base + n - 1] = time;
		g_dlTrailAmt[base + n - 1] = amount;
	}
}

static void
DeadlockTrail_Ribbon(int slot, string material, float width, vector colHead, vector colTail, float alphaScale)
{
	int base = slot * DLTRAIL_POINTS;
	int n = (int)g_dlTrailCount[slot];
	float life = max(0.05f, autocvar(cg_dlWallJumpTrailFade, 0.45));
	vector eye = getproperty(VF_ORIGIN);
	vector prevA = g_vec_null, prevB = g_vec_null;
	vector prevCol = g_vec_null;
	float prevAlpha = 0.0f, prevS = 0.0f;

	for (int i = 0; i < n; i++) {
		vector p = g_dlTrailPos[base + i];
		vector dir;
		if (i + 1 < n) {
			dir = g_dlTrailPos[base + i + 1] - p;
		} else {
			dir = p - g_dlTrailPos[base + i - 1];
		}
		if (i > 0 && i + 1 < n) {
			dir = g_dlTrailPos[base + i + 1] - g_dlTrailPos[base + i - 1];
		}

		float k = bound(0.0f, (time - g_dlTrailTime[base + i]) / life, 1.0f);
		float fade = pow(1.0f - k, 1.5f) * g_dlTrailAmt[base + i];
		vector side = crossproduct(dir, eye - p);
		if (vlen(side) < 0.001f) {
			side = [0, 0, 1];
		}
		side = normalize(side) * (width * 0.5f * (0.35f + 0.65f * (1.0f - k)));
		vector col = colHead * (1.0f - k) + colTail * k;
		float alpha = alphaScale * fade;
		float sCoord = (n > 1) ? ((float)i / (float)(n - 1)) : 0.0f;

		if (i > 0) {
			R_BeginPolygon(material, 0, 0);
			R_PolygonVertex(prevA, [prevS, 1], prevCol, prevAlpha);
			R_PolygonVertex(prevB, [prevS, 0], prevCol, prevAlpha);
			R_PolygonVertex(p + side, [sCoord, 0], col, alpha);
			R_PolygonVertex(p - side, [sCoord, 1], col, alpha);
			R_EndPolygon();
		}
		prevA = p - side;
		prevB = p + side;
		prevCol = col;
		prevAlpha = alpha;
		prevS = sCoord;
	}
}

void
DeadlockTrail_Render(void)
{
	float life = max(0.05f, autocvar(cg_dlWallJumpTrailFade, 0.45));
	for (int slot = 0; slot < DLTRAIL_SLOTS; slot++) {
		int n = (int)g_dlTrailCount[slot];
		if (n <= 0) {
			continue;
		}
		int base = slot * DLTRAIL_POINTS;
		if (autocvar(cg_dlWallJumpFX_debug, 0) >= 3) {
			printf("DL_TRAIL slot %i points %i rtime %f ptime %f cltime %f\n", slot, n, time, g_dlTrailTime[base + n - 1], cltime);
		}
		/* drop expired points from the tail */
		int dead = 0;
		while (dead < n && time - g_dlTrailTime[base + dead] >= life) {
			dead++;
		}
		if (dead > 0) {
			for (int i = dead; i < n; i++) {
				g_dlTrailPos[base + i - dead] = g_dlTrailPos[base + i];
				g_dlTrailTime[base + i - dead] = g_dlTrailTime[base + i];
				g_dlTrailAmt[base + i - dead] = g_dlTrailAmt[base + i];
			}
			n -= dead;
			g_dlTrailCount[slot] = n;
		}
		if (n < 2) {
			continue;
		}
		float width = autocvar(cg_dlWallJumpTrailWidth, 14);
		/* soft outer glow, then the bright core (air_jump_trail colours) */
		DeadlockTrail_Ribbon(slot, "textures/particles/deadlock/walljump_trail_soft", width * 2.2f,
			[0.52, 0.68, 0.94], [0.22, 0.46, 0.72], 0.22f);
		DeadlockTrail_Ribbon(slot, "textures/particles/deadlock/walljump_trail", width,
			[0.82, 0.88, 1.0], [0.25, 0.47, 0.78], 0.75f);
	}
}

__wrap void renderscene(void) { if (autocvar(cg_dlWallJumpTrail, 1)) DeadlockTrail_Render(); prior(); }

/* Wall-jump pulse ring: a quad lying on the wall (Bulwark particles always
 * face the camera, so this is drawn as a polygon). Grows with an ease-out and
 * fades like Deadlock's wall_jump dust ring. Tunables: cg_dlWallJumpRingSize
 * (final radius), cg_dlWallJumpRingTime (life), cg_dlWallJumpRingAlpha. */
static void
DeadlockWallRing_Draw(vector org, vector norm, float roll, float age)
{
	float life = max(0.05f, autocvar(cg_dlWallJumpRingTime, 0.6));
	float t = age / life;
	if (t < 0.0f || t >= 1.0f) {
		return;
	}

	float grow = 1.0f - (1.0f - t) * (1.0f - t) * (1.0f - t);
	float radius = autocvar(cg_dlWallJumpRingSize, 96) * (0.12f + 0.88f * grow);
	float fade = (t < 0.06f) ? (t / 0.06f) : pow(1.0f - (t - 0.06f) / 0.94f, 1.6f);
	float alpha = autocvar(cg_dlWallJumpRingAlpha, 0.85) * fade;

	/* Deadlock wall_jump_dust_ring: 142 131 118 fading to 80 65 51 */
	vector col = [0.78, 0.73, 0.66] * (1.0f - t) + [0.42, 0.35, 0.28] * t;

	vector u = crossproduct(norm, [0, 0, 1]);
	if (vlen(u) < 0.01f) {
		u = crossproduct(norm, [1, 0, 0]);
	}
	u = normalize(u);
	vector v = crossproduct(u, norm);
	float c = cos(roll) * radius;
	float sn = sin(roll) * radius;
	vector a = u * c + v * sn;
	vector b = v * c - u * sn;

	R_BeginPolygon("textures/particles/deadlock/walljump_ring", 0, 0);
	R_PolygonVertex(org - a - b, [0, 1], col, alpha);
	R_PolygonVertex(org - a + b, [0, 0], col, alpha);
	R_PolygonVertex(org + a + b, [1, 0], col, alpha);
	R_PolygonVertex(org + a - b, [1, 1], col, alpha);
	R_EndPolygon();
}

/* Deadlock's wall-jump burst (particles/generic/wall_jump.vpcf) and an
 * air-jump style trail, from particles/deadlock_move.cfg. Client-side, keyed
 * on the networked wall-jump cooldown jumping up (as the animgraph's
 * wall_jump trigger is), so the local player sees it without waiting for the
 * server and remote players see it too. Stiletto_WallJump clears the wall
 * normal in the same frame it jumps, so the last normal seen is kept. */
void
ncPlayer::UpdateDeadlockMoveFX(void)
{
	vector wallNorm = [m_stilettoWallNorm[0], m_stilettoWallNorm[1], 0.0f];
	vector away;
	/* torso: cg_dlWallJumpTrailHeight of the way up the hull from the feet */
	vector trailPos = origin + [0.0f, 0.0f, mins[2] + (maxs[2] - mins[2]) * autocvar(cg_dlWallJumpTrailHeight, 0.72)];
	if (maxs[2] - mins[2] < 8.0f) {
		trailPos = origin + [0.0f, 0.0f, 8.0f];
	}

	if (vlen(wallNorm) > 0.1f) {
		m_dlLastWallNorm = normalize(wallNorm);
		m_dlLastWallTime = time;
	}

	if (m_stilettoWallJumpCooldown > m_dlPrevWallJumpCd + 0.05f) {
		away = m_dlLastWallNorm;

		if (time - m_dlLastWallTime > 0.5f || vlen(away) < 0.1f) {
			away = [velocity[0], velocity[1], 0.0f];

			if (vlen(away) > 1.0f) {
				away = normalize(away);
			} else {
				away = anglesToForward([0.0f, angles[1], 0.0f]) * -1.0f;
			}
		}

		if (autocvar(cg_dlWallJumpFX, 1)) {
			/* find the wall surface itself: the player can be up to
			 * STILETTO_WALL_CONTACT_DIST away from it */
			vector ringOrg = origin - (away * 16.0f);
			vector ringNorm = away;
			traceline(origin, origin - (away * 64.0f), MOVE_NOMONSTERS, this);
			if (trace_fraction < 1.0f && fabs(trace_plane_normal[2]) < 0.7f) {
				ringNorm = trace_plane_normal;
				ringOrg = trace_endpos + ringNorm * 0.75f;
			}

			if (m_dlRingSlot == 0) {
				m_dlRingTime0 = time; m_dlRingOrg0 = ringOrg; m_dlRingNorm0 = ringNorm;
				m_dlRingRoll0 = random() * 6.2832f;
			} else {
				m_dlRingTime1 = time; m_dlRingOrg1 = ringOrg; m_dlRingNorm1 = ringNorm;
				m_dlRingRoll1 = random() * 6.2832f;
			}
			m_dlRingSlot = 1 - m_dlRingSlot;

			pointparticles(particleeffectnum("deadlock_move.wall_jump"), ringOrg, ringNorm, 1);
		}

		if (autocvar(cg_dlWallJumpFX_debug, 0)) {
			printf("DL_WALLJUMP ent %d at %v away %v\n", entnum, origin, away);
		}

		m_dlTrailEnd = time + autocvar(cg_dlWallJumpTrailTime, 0.6);
		m_dlTrailPrev = trailPos;
	}
	m_dlPrevWallJumpCd = m_stilettoWallJumpCooldown;

	/* tuning aid: cg_dlWallJumpTrailPreview 1 restarts the local player's
	 * trail every second, so its shape and fade can be watched while moving */
	if (autocvar(cg_dlWallJumpTrailPreview, 0) && entnum == player_localnum + 1
		&& time > m_dlTrailEnd + 0.4f) {
		m_dlTrailEnd = time + autocvar(cg_dlWallJumpTrailTime, 0.6);
	}

	if (time < m_dlTrailEnd && autocvar(cg_dlWallJumpTrail, 1) && entnum >= 1 && entnum <= DLTRAIL_SLOTS) {
		int slot = (int)entnum - 1;
		float runTime = max(0.05f, autocvar(cg_dlWallJumpTrailTime, 0.6));
		float left = (m_dlTrailEnd - time) / runTime;
		/* full strength for the first 60% of the run, then ease to nothing */
		float amount = bound(0.0f, left / 0.4f, 1.0f);
		/* teleports/respawns: start a fresh trail instead of a long streak */
		if (vlen(trailPos - m_dlTrailPrev) > 256.0f) {
			g_dlTrailCount[slot] = 0;
		}
		DeadlockTrail_Sample(slot, trailPos, amount);
	}
	m_dlTrailPrev = trailPos;

	/* tuning aid: cg_dlWallJumpRingPreview 1 pulses a ring on whatever wall
	 * the local player is looking at, every ring lifetime */
	if (autocvar(cg_dlWallJumpRingPreview, 0) && entnum == player_localnum + 1
		&& time - m_dlRingTime0 > autocvar(cg_dlWallJumpRingTime, 0.6) + 0.15f) {
		/* VF_ORIGIN is not set yet during predraw: use the player's own eye */
		vector viewOrg = GetEyePos();
		traceline(viewOrg, viewOrg + anglesToForward(v_angle) * 512.0f, MOVE_NOMONSTERS, this);
		if (trace_fraction < 1.0f) {
			m_dlRingTime0 = time;
			m_dlRingNorm0 = trace_plane_normal;
			m_dlRingOrg0 = trace_endpos + trace_plane_normal * 0.75f;
			m_dlRingRoll0 = random() * 6.2832f;
		}
	}

	if (m_dlRingTime0 > 0.0f) {
		DeadlockWallRing_Draw(m_dlRingOrg0, m_dlRingNorm0, m_dlRingRoll0, time - m_dlRingTime0);
	}
	if (m_dlRingTime1 > 0.0f) {
		DeadlockWallRing_Draw(m_dlRingOrg1, m_dlRingNorm1, m_dlRingRoll1, time - m_dlRingTime1);
	}
}

#define AG_GESTURE_FADEIN 0.06f
#define AG_GESTURE_FADEOUT 0.18f

void
ncPlayer::UpdatePlayerAnimGraph(float dt)
{
	if (m_animBackend != ANIMATIONMODEL_SKELETAL || !modelindex) {
		return;
	}
	if (!checkbuiltin(animgraph_active)) {
		return;
	}
	if (!skeletonindex) {
		skeletonindex = skel_create(modelindex);
	}
	if (!skeletonindex || !animgraph_active(skeletonindex)) {
		return;
	}

	/* Let clazy_anim bypass the graph when inspecting raw clips. */
	if (classname == "hero_clazy") {
		string agPin = cvar_string("clazy_anim");
		if (STRING_SET(agPin) && agPin != "off") {
			return;
		}
	}

	/* Local player uses live signed view_angles; remotes use networked v_angle
	 * (which READENTITY_ANGLE delivers in [0, 360) and must be signed-wrapped). */
	vector lookAng = (entnum == player_localentnum) ? view_angles : v_angle;
	float lookPitch = AG_WrapAngle180(lookAng[0]);
	float lookYaw = lookAng[1];
	/* In a grab both bodies face each other; only the camera is free. */
	if (health > 0 && (m_archMove == ARCHMOVE_GRAB || m_archMove == ARCHMOVE_HOLD || m_archMove == ARCHMOVE_GRABBED)) {
		lookYaw = AG_WrapAngle180(m_archMoveYaw);
		if (m_archMove == ARCHMOVE_GRABBED) {
			m_agBodyYaw = lookYaw;
		}
	}

	vector velH = [velocity[0], velocity[1], 0.0f];
	float horizSpeed = vlen(velH);
	bool onGround = ((flags & FL_ONGROUND) != 0);
	bool sliding = HasVFlags(VFL_SLIDING);
	bool crouching = (IsCrouching() && !sliding);
	bool onWall = (HasVFlags(VFL_STILETTO_WALL) && !onGround);
	/* Guard Break stun (TF2 control-stun structure): Stun_Begin on the stun's
	 * first frame, Stun_Loop while it lasts, Stun_End in the last
	 * AG_STUN_END_TIME of the lock. The lock starts on landing, so an airborne
	 * break plays nothing until the hero is down. */
	bool agStunned = (health > 0 && m_stilettoPunishState >= STILETTO_PUNISH_GUARDBREAK
	    && m_stilettoPunishTime > 0.0f);
	/* held by ArchStiletto's grab: the same dazed pose */
	if (health > 0 && m_archMove == ARCHMOVE_GRABBED) {
		agStunned = true;
	}
	bool agStunEnding = (agStunned && m_archMove != ARCHMOVE_GRABBED && m_stilettoPunishTime <= AG_STUN_END_TIME);

	if (!m_agInit) {
		m_agBodyYaw = lookYaw;
		m_agTurnTimer = 0.0f;
		m_agPeakSpeed = 0.0f;
		m_agPeakTimer = 0.0f;
		m_agLastWallSide = 0.0f;
	}

	/* Track recent peak ground speed briefly so stopping from dash/boost enters
	 * DashEnd / BoostEnd instead of snapping straight to idle. */
	if (onGround && horizSpeed > 180.0f) {
		if (horizSpeed >= m_agPeakSpeed)
			m_agPeakSpeed = horizSpeed;
		else
			m_agPeakSpeed = max(horizSpeed, m_agPeakSpeed - dt * 120.0f);
		m_agPeakTimer = 0.55f;
	} else if (m_agPeakTimer > 0.0f) {
		m_agPeakTimer = max(0.0f, m_agPeakTimer - dt);
		if (m_agPeakTimer <= 0.0f)
			m_agPeakSpeed = horizSpeed;
	} else {
		m_agPeakSpeed = horizSpeed;
	}

	/* Separate planted body yaw from camera look yaw so idle camera panning
	 * moves the torso/head first, then triggers foot turn steps past +-55 deg.
	 * Heroes with animgraph_face_move (e.g. Vagrant) face their travel velocity
	 * direction while moving and layer torso/head/throw aim twist toward camera. */
	bool faceMove = GetDefBool("animgraph_face_move");
	float yawDelta = AG_WrapAngle180(lookYaw - m_agBodyYaw);
	bool juliet = GetDefString("hero_tool") == "juliet";
	bool strike = Juliet_IsCannonStrike(this);
	bool psycho = Juliet_IsPsychoMelee(this);
	/* Full-body gestures drawn over the graph (below) face the aim, as the
	 * server's weapon-socket traces do. */
	bool bodyGesture = (health > 0 && !HasVFlags(VFL_INCAPACITATED)
	    && GetDefBool("fullBodyGestures")
	    && anim_top_delay > 0.0f && anim_top != ACTIVITY_NOTFOUND);
	if (psycho || bodyGesture || (health > 0 && juliet && m_julietDashRecovery > 0)) {
		m_agBodyYaw = lookYaw;
		yawDelta = 0;
	} else if (agStunned) {
		/* Dazed: feet stay planted and the body ignores the camera. */
		m_agTurnTimer = 0.0f;
		yawDelta = 0;
	} else if (health > 0) {
		if (faceMove) {
			if (onWall) {
				float targetYaw = lookYaw;
				if (horizSpeed > 30.0f) {
					targetYaw = atan2(velocity[1], velocity[0]) * (180.0f / MATH_PI);
				} else if (vlen([m_stilettoWallNorm[0], m_stilettoWallNorm[1], 0.0f]) > 0.1f) {
					targetYaw = atan2(-m_stilettoWallNorm[1], -m_stilettoWallNorm[0]) * (180.0f / MATH_PI);
				}
				float wDelta = AG_WrapAngle180(targetYaw - m_agBodyYaw);
				m_agBodyYaw = AG_WrapAngle180(m_agBodyYaw + wDelta * min(1.0f, dt * 14.0f));
				m_agTurnTimer = 0.0f;
			} else if (horizSpeed > 15.0f || sliding) {
				/* Moving (ground, crouch-walk, slide, or air): face direction of travel. */
				float moveYaw = (horizSpeed > 15.0f)
					? (atan2(velocity[1], velocity[0]) * (180.0f / MATH_PI))
					: m_agBodyYaw;
				float moveDelta = AG_WrapAngle180(moveYaw - m_agBodyYaw);
				float turnRate = onGround ? 14.0f : 10.0f;
				m_agBodyYaw = AG_WrapAngle180(m_agBodyYaw + moveDelta * min(1.0f, dt * turnRate));
				m_agTurnTimer = 0.0f;
			} else if (onGround) {
				/* Standing idle: keep feet planted until camera turns past threshold. */
				if (m_agTurnTimer > 0.0f) {
					m_agTurnTimer = max(0.0f, m_agTurnTimer - dt);
					float faceStep = min(1.0f, dt * 8.0f);
					m_agBodyYaw = AG_WrapAngle180(m_agBodyYaw + yawDelta * faceStep);
				} else if (fabs(yawDelta) > 55.0f) {
					m_agTurnTimer = 0.42f;
					if (yawDelta > 0.0f) {
						animgraph_trigger(skeletonindex, "turn_left");
					} else {
						animgraph_trigger(skeletonindex, "turn_right");
					}
				}
				yawDelta = AG_WrapAngle180(lookYaw - m_agBodyYaw);
				if (yawDelta > 85.0f) {
					m_agBodyYaw = AG_WrapAngle180(lookYaw - 85.0f);
				} else if (yawDelta < -85.0f) {
					m_agBodyYaw = AG_WrapAngle180(lookYaw + 85.0f);
				}
			}
		} else if (horizSpeed > 15.0f || !onGround || sliding) {
			/* Moving/airborne: align body smoothly toward aim direction. */
			float follow = min(1.0f, dt * 12.0f);
			m_agBodyYaw = AG_WrapAngle180(m_agBodyYaw + yawDelta * follow);
			m_agTurnTimer = 0.0f;
		} else {
			/* Standing idle: keep feet planted until camera turns past threshold. */
			if (m_agTurnTimer > 0.0f) {
				m_agTurnTimer = max(0.0f, m_agTurnTimer - dt);
				float step = min(1.0f, dt * 8.0f);
				m_agBodyYaw = AG_WrapAngle180(m_agBodyYaw + yawDelta * step);
			} else if (fabs(yawDelta) > 55.0f) {
				m_agTurnTimer = 0.42f;
				if (yawDelta > 0.0f) {
					animgraph_trigger(skeletonindex, "turn_left");
				} else {
					animgraph_trigger(skeletonindex, "turn_right");
				}
			}
			/* Hard anatomical cap: drag body along during fast 180 flicks. */
			yawDelta = AG_WrapAngle180(lookYaw - m_agBodyYaw);
			if (yawDelta > 85.0f) {
				m_agBodyYaw = AG_WrapAngle180(lookYaw - 85.0f);
			} else if (yawDelta < -85.0f) {
				m_agBodyYaw = AG_WrapAngle180(lookYaw + 85.0f);
			}
		}
		yawDelta = AG_WrapAngle180(lookYaw - m_agBodyYaw);
	} else {
		yawDelta = 0.0f;
	}

	angles[0] = 0.0f;
	angles[1] = m_agBodyYaw;
	angles[2] = 0.0f;

	/* Project velocity and wall normal onto the rendered body frame via
	 * makevectors directly (avoids anglesToForward's [0,0,0] cache edge case). */
	makevectors([0.0f, m_agBodyYaw, 0.0f]);
	vector flatFwd = v_forward;
	vector flatRight = v_right;
	float mx = 0.0f;
	float my = 1.0f;

	if (horizSpeed > 1.0f) {
		mx = dotproduct(velH, flatRight) / horizSpeed;
		my = dotproduct(velH, flatFwd) / horizSpeed;
	}

	float wallSide = 0.0f;
	if (onWall) {
		/* Wall normal points away from the wall:
		 * wall on LEFT -> normal points RIGHT (+wallSide)
		 * wall on RIGHT -> normal points LEFT (-wallSide). */
		wallSide = dotproduct(m_stilettoWallNorm, flatRight);
		m_agLastWallSide = wallSide;
	}

	bool sprinting = ((IsSprinting() && CanSprint() && horizSpeed > 290.0f) || horizSpeed > 330.0f);
	float aimPitch = bound(-1.0f, lookPitch / 85.0f, 1.0f);
	float aimYaw = bound(-1.0f, yawDelta / 85.0f, 1.0f);
	if (agStunned) {
		aimPitch = 0.0f;
		aimYaw = 0.0f;
	} else if (faceMove) {
		if (horizSpeed > 15.0f || !onGround) {
			/* Smoothly twist head, torso, and upper-body throw toward camera aim
			 * without snapping across the +-180 deg seam when running backwards. */
			float yawRad = yawDelta * (MATH_PI / 180.0f);
			float twistGain = (anim_top_delay > 0.0f) ? 1.15f : 0.90f;
			aimYaw = bound(-1.0f, sin(yawRad) * twistGain, 1.0f);
			aimPitch *= bound(0.0f, cos(yawRad) + 0.35f, 1.0f);
		} else {
			aimYaw = bound(-1.0f, yawDelta / 65.0f, 1.0f);
		}
	}

	animgraph_setparam(skeletonindex, "speed", horizSpeed);
	animgraph_setparam(skeletonindex, "peak_speed", m_agPeakSpeed);
	animgraph_setparam(skeletonindex, "move_x", mx);
	animgraph_setparam(skeletonindex, "move_y", my);
	animgraph_setparam(skeletonindex, "vel_z", velocity[2]);
	animgraph_setparam(skeletonindex, "onground", onGround ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "crouch", crouching ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "slide", sliding ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "sprint", sprinting ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "aim_pitch", aimPitch);
	animgraph_setparam(skeletonindex, "aim_yaw", aimYaw);
	animgraph_setparam(skeletonindex, "guard", m_heroGuardState ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "wall", onWall ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "wall_side", wallSide);
	animgraph_setparam(skeletonindex, "air_stall", (m_stilettoAirStallTime > 0.0f) ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "dead", (health <= 0) ? 1.0f : 0.0f);
	/* Arch carrying someone (Seismic Vault catch through the slam) */
	animgraph_setparam(skeletonindex, "arch_grab", (m_archSlam == ARCH_SLAM_RISE || m_archSlam == ARCH_SLAM_PLUNGE) ? 1.0f : 0.0f);
	/* Vault cleave: 1 ball roll start, 2 roll loop, 3 the axe-first drop */
	if (m_archSlam == ARCH_SLAM_CLEAVE_SPIN && m_agPrevArchSlam != ARCH_SLAM_CLEAVE_SPIN)
		m_agCleaveSpinAt = time;
	m_agPrevArchSlam = m_archSlam;
	float agCleave = 0.0f;
	if (health > 0 && m_archSlam == ARCH_SLAM_CLEAVE_SPIN)
		agCleave = (time - m_agCleaveSpinAt < 0.14f) ? 1.0f : 2.0f;
	else if (health > 0 && m_archSlam == ARCH_SLAM_CLEAVE_DROP)
		agCleave = 3.0f;
	animgraph_setparam(skeletonindex, "arch_cleave", agCleave);
	animgraph_setparam(skeletonindex, "stunned", agStunned ? 1.0f : 0.0f);
	animgraph_setparam(skeletonindex, "stun_ending", agStunEnding ? 1.0f : 0.0f);
	/* Vagrant's warpknife cling dash: curled-up ball spin from the right
	 * click that starts the windup until the dash ends (Clazy's
	 * Jmp_FrontAir_Roll clips in joker.animgraph). Act 2 = dash. */
	float agBall = 0.0f;
	if (health > 0) {
		if (m_stilettoClingDashTime > 0.0f) {
			agBall = 1.0f;
		} else if (m_stilettoClingWindup > 0.0f && m_stilettoClingWindupAct == 2) {
			agBall = 1.0f;
		}
	}
	animgraph_setparam(skeletonindex, "ball", agBall);
	if (juliet)
		animgraph_setparam(skeletonindex, "charging", (health > 0 && m_julietCharging) ? 1.0f : 0.0f);

	if (m_agInit) {
		if (!onGround && m_agPrevOnGround && velocity[2] > 50.0f) {
			animgraph_trigger(skeletonindex, "jump");
		}
		if (onGround && !m_agPrevOnGround && m_agPrevVelZ < -100.0f) {
			animgraph_trigger(skeletonindex, "land");
		}
		if (health > 0 && health < m_agPrevHealth) {
			animgraph_trigger(skeletonindex, "pain");
		}
		if (agStunned && !m_agPrevStunned) {
			animgraph_trigger(skeletonindex, "stun");
		}
		if (agBall > 0.5f && m_agPrevBall < 0.5f) {
			animgraph_trigger(skeletonindex, "ball");
		}

		/* Wall jump trigger: Jmp_Move_Left / Jmp_Move_Right away from the wall. */
		if (m_stilettoWallJumpCooldown > m_agPrevWallJumpCd + 0.05f) {
			if (m_agLastWallSide > 0.1f) {
				/* Wall was on left -> kicking off to the right */
				animgraph_trigger(skeletonindex, "wall_jump_r");
			} else if (m_agLastWallSide < -0.1f) {
				/* Wall was on right -> kicking off to the left */
				animgraph_trigger(skeletonindex, "wall_jump_l");
			} else if (mx >= 0.0f) {
				animgraph_trigger(skeletonindex, "wall_jump_r");
			} else {
				animgraph_trigger(skeletonindex, "wall_jump_l");
			}
		}

		/* Air stall trigger: Jmp_TurnAir_Left / Jmp_TurnAir_Right (eases back to jump pose).
		 * Skip during wall cling so Wall_Climb_Hold stays cleanly on the wall. */
		if (!onWall && !HasVFlags(VFL_WARP_CLING)
		    && m_stilettoAirStallTime > m_agPrevAirStallTime + 0.05f) {
			bool turnLeft;
			if (yawDelta > 8.0f) {
				turnLeft = true;
			} else if (yawDelta < -8.0f) {
				turnLeft = false;
			} else {
				m_agStallFlip = !m_agStallFlip;
				turnLeft = m_agStallFlip;
			}
			animgraph_trigger(skeletonindex, turnLeft ? "air_stall_l" : "air_stall_r");
		}

		/* Directional air-dodge triggers from m_stilettoDashAddVel (or velH fallback). */
		if (m_stilettoAirDodgeCharges < m_agPrevAirDodge - 0.01f) {
			if (velocity[2] <= -220.0f) {
				animgraph_trigger(skeletonindex, "air_dodge_down");
			} else {
				vector dvec = [m_stilettoDashAddVel[0], m_stilettoDashAddVel[1], 0.0f];
				if (vlen(dvec) < 1.0f)
					dvec = velH;
				float dlen = vlen(dvec);
				float dx = (dlen > 1.0f) ? (dotproduct(dvec, flatRight) / dlen) : 0.0f;
				float dy = (dlen > 1.0f) ? (dotproduct(dvec, flatFwd) / dlen) : 1.0f;

				/* 8-sector directional selection (sin(22.5 deg) = 0.383) */
				if (dy >= 0.383f) {
					if (dx > 0.383f)
						animgraph_trigger(skeletonindex, "air_dodge_fr");
					else if (dx < -0.383f)
						animgraph_trigger(skeletonindex, "air_dodge_fl");
					else
						animgraph_trigger(skeletonindex, "air_dodge_f");
				} else if (dy <= -0.383f) {
					if (dx > 0.383f)
						animgraph_trigger(skeletonindex, "air_dodge_br");
					else if (dx < -0.383f)
						animgraph_trigger(skeletonindex, "air_dodge_bl");
					else
						animgraph_trigger(skeletonindex, "air_dodge_b");
				} else {
					if (dx >= 0.0f)
						animgraph_trigger(skeletonindex, "air_dodge_r");
					else
						animgraph_trigger(skeletonindex, "air_dodge_l");
				}
			}
		} else if (m_stilettoAirStallCharges < m_agPrevAirStall - 0.01f && velocity[2] <= -350.0f) {
			/* Acro straight-down drop dash */
			animgraph_trigger(skeletonindex, "air_drop");
		}

		bool meleeFired = (m_heroMeleeHolster > m_agPrevMeleeHolster + 0.01f);
		if (juliet && (strike || psycho || meleeFired)) {
			if (strike && (m_agPrevTopDelay <= 0 || anim_top != m_agPrevTop
			    || anim_top_time < m_agPrevTopTime - 0.01f))
				animgraph_trigger(skeletonindex, "strike");
		} else if (meleeFired) {
			animgraph_trigger(skeletonindex, "melee");
		} else if (anim_top_delay > 0.0f
		    && (anim_top_delay > m_agPrevTopDelay + 0.01f
		        || anim_top_time < m_agPrevTopTime - 0.01f
		        || anim_top != m_agPrevTop)) {
			if (anim_top == m_actAttack) {
				animgraph_trigger(skeletonindex, "attack");
			} else if (anim_top == m_actReload) {
				animgraph_trigger(skeletonindex, "reload");
			} else if (anim_top == m_actDraw) {
				animgraph_trigger(skeletonindex, "draw");
			} else if (anim_top != m_actAim && anim_top != m_actIdle) {
				/* Distinct third-person gesture (e.g. hero_clazy_melee kick on remote clients) */
				animgraph_trigger(skeletonindex, "melee");
			}
		}
	}

	if (!m_agInit && strike) animgraph_trigger(skeletonindex, "strike");
	m_agInit = true;
	m_agPrevHealth = health;
	m_agPrevOnGround = onGround;
	m_agPrevStunned = agStunned;
	m_agPrevBall = agBall;
	m_agPrevVelZ = velocity[2];
	m_agPrevTop = anim_top;
	m_agPrevTopTime = anim_top_time;
	m_agPrevTopDelay = anim_top_delay;
	m_agPrevMeleeHolster = m_heroMeleeHolster;
	m_agPrevAirDodge = m_stilettoAirDodgeCharges;
	m_agPrevAirStall = m_stilettoAirStallCharges;
	m_agPrevWallJumpCd = m_stilettoWallJumpCooldown;
	m_agPrevAirStallTime = m_stilettoAirStallTime;

	/* fullBodyGestures heroes with a graph (ArchStiletto): the attack clip is
	 * sampled on the networked attack clock, exactly as without a graph, so
	 * the drawn axe matches the server's socket sweeps. It fades in over
	 * AG_GESTURE_FADEIN and its last pose fades back into the graph over
	 * AG_GESTURE_FADEOUT instead of snapping. */
	if (bodyGesture) {
		m_agGestureFrame = anim_top;
		m_agGestureTime = MeleeGestureTime(anim_top, anim_top_time);
		m_agGestureWeight = min(1.0f, m_agGestureWeight + dt / AG_GESTURE_FADEIN);
	} else if (m_agGestureWeight > 0.0f) {
		m_agGestureWeight = (health > 0)
		    ? max(0.0f, m_agGestureWeight - dt / AG_GESTURE_FADEOUT) : 0.0f;
	}
	float gestureW = m_agGestureWeight * m_agGestureWeight * (3.0f - 2.0f * m_agGestureWeight);
	/* animgraph_attack_layer: the graph layers the attack itself (sokky
	 * 2026-12-31: "deltaed/layered properly in animgraph"): its change from
	 * his idle grip goes on top of the upper body, and the legs take
	 * the attack's stance only while he stands, so he keeps running or
	 * falling under a swing. See the attack nodes in the hero's graph. */
	bool attackLayer = GetDefBool("animgraph_attack_layer");
	if (attackLayer) {
		float stand = (onGround && !onWall)
		    ? 1.0f - bound(0.0f, (horizSpeed - 40.0f) / 120.0f, 1.0f) : 0.0f;
		stand = stand * stand * (3.0f - 2.0f * stand);
		/* His circular swing turns the whole body and his thrust is a
		 * planted lunge, moving or not. */
		if (m_archMove == ARCHMOVE_SPIN || m_archMove == ARCHMOVE_THRUST) {
			stand = 1.0f;
		}
		animgraph_setparam(skeletonindex, "attack_anim", (gestureW > 0.0f) ? m_agGestureFrame : -1.0f);
		animgraph_setparam(skeletonindex, "attack_time", m_agGestureTime);
		animgraph_setparam(skeletonindex, "attack_upper", gestureW);
		animgraph_setparam(skeletonindex, "attack_legs", gestureW * stand);
	}

	animgraph_update(skeletonindex, dt);

	/* Keep the graph advancing underneath full-body moves for the return to gait. */
	if (psycho || (juliet && health > 0 && m_julietDashRecovery > 0)) {
		frame = psycho ? anim_top : anim_bottom;
		frame1time = psycho ? MeleeGestureTime(anim_top, anim_top_time) : anim_bottom_time;
		skel_build(skeletonindex, this, modelindex, 0, 0, 0, 1);
		return;
	}

	/* Without the graph layer the attack is drawn full-body over the graph. */
	if (!attackLayer && gestureW > 0.0f) {
		frame = m_agGestureFrame;
		frame1time = m_agGestureTime;
		skel_build(skeletonindex, this, modelindex, 1.0f - gestureW, 0, 0, gestureW);
		frame = anim_bottom;
		frame1time = anim_bottom_time;
	}
}

#include "PlayerPoseBlend.qc"

var float autocvar_cg_archMeleeHitbox = 1;

/* Draw the same axis-aligned swept hulls used by the server's ALT melee trace.
 * The two socket poses bracket the latest 120 Hz damage sample. */
void
ArchMelee_DrawHitbox(ncPlayer pl, vector drawOrigin)
{
	if (!autocvar_cg_archMeleeHitbox || pl.health <= 0 || pl.anim_top_delay <= 0
	    || pl.HasVFlags(VFL_INCAPACITATED) || HeroActions_IsGuardActive(pl))
		return;
	string attack = pl.GetDefString("hero_melee_weapon");
	if (attack != "hero_archstiletto_melee") return;
	float anim = frameforname(pl.modelindex, EntityDef_GetKeyValue(attack, "act_attack"));
	if (anim < 0 || pl.anim_top != anim) return;
	float start = stof(EntityDef_GetKeyValue(attack, "melee_hit_delay"));
	float end = stof(EntityDef_GetKeyValue(attack, "melee_active_end"));
	/* Def-space attack clock; MeleeGestureSpeed already includes the scale. */
	float clock = ArchInstall_AttackSpeed(pl);
	float elapsed = pl.anim_top_time * clock;
	if (elapsed < start || elapsed > end) return;
	float radius = max(1, stof(EntityDef_GetKeyValue(attack, "melee_sweep_radius")));
	entity pose = spawn();
	pose.modelindex = pl.modelindex;
	pose.origin = drawOrigin;
	pose.angles = [0,pl.v_angle[1],0];
	pose.frame = anim;
	pose.skeletonindex = skel_create(pl.modelindex);
	float tagA = gettagindex(pose, EntityDef_GetKeyValue(attack, "melee_sweep_tag_a"));
	float tagB = gettagindex(pose, EntityDef_GetKeyValue(attack, "melee_sweep_tag_b"));
	if (tagA > 0 && tagB > 0) {
		pose.frame1time = max(start, elapsed - 1.0/120.0) * (pl.MeleeGestureSpeed(anim) / clock);
		skel_build(pose.skeletonindex, pose, pose.modelindex, 0, 0, 0, 1);
		vector prevA = gettaginfo(pose, tagA), prevB = gettaginfo(pose, tagB);
		pose.frame1time = elapsed * (pl.MeleeGestureSpeed(anim) / clock);
		skel_build(pose.skeletonindex, pose, pose.modelindex, 0, 0, 0, 1);
		vector a = gettaginfo(pose, tagA), b = gettaginfo(pose, tagB);
		float bladeLength = stof(EntityDef_GetKeyValue(attack, "melee_sweep_length"));
		if (bladeLength > 0) {
			float tipOffset = stof(EntityDef_GetKeyValue(attack, "melee_sweep_tip_offset"));
			vector dir = normalize(prevB - prevA);
			prevA = prevB + dir * tipOffset;
			prevB = prevA + dir * bladeLength;
			dir = normalize(b - a);
			a = b + dir * tipOffset;
			b = a + dir * bladeLength;
		}
		float steps = max(1, ceil(vlen(b-a) / radius));
		vector extent = [1,1,1] * radius;
		for (float i = 0; i <= steps; i++) {
			float u = i / steps;
			vector from = prevA + (prevB-prevA)*u;
			vector to = a + (b-a)*u;
			DebugBox(from, -extent, extent, [0,1,0.25], 0.18);
			DebugBox((from+to)*0.5, -extent, extent, [0,1,0.25], 0.18);
			DebugBox(to, -extent, extent, [0,1,0.25], 0.18);
		}
	}
	skel_delete(pose.skeletonindex);
	remove(pose);
}

void
ncPlayer::ClearPoseBlend(void)
{
	if (m_poseLastSkeleton) skel_delete(m_poseLastSkeleton);
	if (m_poseFromSkeleton) skel_delete(m_poseFromSkeleton);
	m_poseLastSkeleton = m_poseFromSkeleton = 0;
	m_poseModel = 0;
	m_poseBlendDuration = 0;
}

/* Blend from the last displayed pose, including when a transition is interrupted.
 * Run only in predraw: input replay must never advance or overwrite this history.
 * The destination clip keeps its real clock; only its visible weight eases in. */
void
ncPlayer::RenderPoseBlend(void)
{
	if (checkbuiltin(animgraph_active) && skeletonindex && animgraph_active(skeletonindex)) {
		ClearPoseBlend();
		return;
	}
	float duration = GetDefFloat("anim_blend_locomotion");
	if (m_animBackend != ANIMATIONMODEL_SKELETAL || !GetDefBool("fullBodyGestures")
	    || duration <= 0 || health <= 0) {
		ClearPoseBlend();
		return;
	}
	if (m_poseModel != modelindex || cltime < m_poseLastDraw
	    || cltime - m_poseLastDraw > 0.5)
		ClearPoseBlend();
	m_poseLastDraw = cltime;

	if (HasVFlags(VFL_INCAPACITATED)) {
		if (m_poseLastSkeleton && skeletonindex)
			skel_copybones(skeletonindex, m_poseLastSkeleton, 0, 0);
		m_poseBlendDuration = 0;
		return;
	}

	UpdatePlayerAnimation_Skeletal(0.0f);
	bool gesture = (anim_top_delay > 0 && anim_top != ACTIVITY_NOTFOUND);
	if (!m_poseLastSkeleton) {
		m_poseLastSkeleton = skel_create(modelindex);
		m_poseFromSkeleton = skel_create(modelindex);
		m_poseModel = modelindex;
	} else if (frame != m_poseSequence || gesture != m_poseGesture
	    || (gesture && frame1time + 0.05 < m_poseSampleTime)) {
		/* Catch same-clip attack restarts too; small network clock corrections
		 * are not a new gesture. Locomotion loops may wrap or run backwards. */
		skel_copybones(m_poseFromSkeleton, m_poseLastSkeleton, 0, 0);
		m_poseBlendStart = cltime;
		if (gesture)
			duration = GetDefFloat("anim_blend_attack");
		else if (m_poseGesture)
			duration = GetDefFloat("anim_blend_recovery");
		m_poseBlendDuration = duration;
	}
	if (m_poseBlendDuration > 0) {
		float elapsed = cltime - m_poseBlendStart;
		/* A late attack snapshot must not postpone its visible contact pose.
		 * Arch's 140ms entry finishes before either attack's damage window. */
		if (gesture) elapsed = max(elapsed, frame1time);
		float weight = PlayerPose_TransitionWeight(elapsed / m_poseBlendDuration);
		if (weight < 1) {
			PlayerPose_Blend(skeletonindex, m_poseFromSkeleton, weight);
		} else {
			m_poseBlendDuration = 0;
		}
	}
	skel_copybones(m_poseLastSkeleton, skeletonindex, 0, 0);
	m_poseSequence = frame;
	m_poseSampleTime = frame1time;
	m_poseGesture = gesture;
}
void
ncPlayer::UpdatePlayerJaw(float voip_volume)
{
}

void
ncPlayer::UpdatePlayerAttachments(bool visible)
{

}

#ifdef CLIENT
/* Player colours.

   topcolor and bottomcolor are user info keys. Stiletto writes them in FTE's
   24-bit form, "0xRRGGBB"; Quake's palette rows 0-13 are still read for old
   configs. The hero models (CS-style GoldSrc models and IQMs) have no
   remappable shirt/pants textures, so neither FTE nor Bulwark could show the
   colours through a colormap. The game shows them as a tint instead: the
   upper colour tints the hero, the lower colour tints what they carry.
   Team modes paint both keys in the team colour (see base/src/rules).

   cg_playerColorTint sets the strength: 0 is off, 1 the full colour. The
   colour is scaled to full brightness first, so greys and black give no
   tint and a dark red tints as strongly as a bright one. */

/* the value of one hex digit, or -1 */
int
Player_HexDigit(float c)
{
	if (c >= 48 && c <= 57)
		return (int)(c - 48);
	if (c >= 97 && c <= 102)
		return (int)(c - 87);
	if (c >= 65 && c <= 70)
		return (int)(c - 55);
	return -1i;
}

/** Returns a player colour value as RGB in 0-1, or [-1,-1,-1] when unset. */
vector
Player_ParseColor(string colorValue)
{
	/* the middle of each of Quake's 14 player colour rows */
	static vector quakeRows[14] = {
		[0.55, 0.55, 0.55], [0.56, 0.44, 0.22], [0.56, 0.56, 0.84], [0.42, 0.42, 0.06],
		[0.78, 0.13, 0.13], [0.69, 0.56, 0.13], [0.84, 0.56, 0.42], [0.81, 0.53, 0.75],
		[0.69, 0.38, 0.63], [0.75, 0.66, 0.53], [0.47, 0.69, 0.56], [0.94, 0.89, 0.24],
		[0.25, 0.37, 0.88], [0.94, 0.56, 0.06]
	};
	int len = (int)strlen(colorValue);
	int start = 0i;
	int rgb = 0i;

	if (len <= 0i)
		return [-1, -1, -1];

	if (substring(colorValue, 0, 2) == "0x" || substring(colorValue, 0, 2) == "0X")
		start = 2i;
	else if (substring(colorValue, 0, 1) == "#")
		start = 1i;

	if (start == 0i) {
		float row = stof(colorValue);
		if (row < 0 || row > 13)
			return [-1, -1, -1];
		return quakeRows[(int)row];
	}

	for (int i = start; i < len; i++) {
		int d = Player_HexDigit(str2chr(colorValue, i));
		if (d < 0i)
			break;
		rgb = (rgb << 4i) | d;
	}

	return [(float)((rgb >> 16i) & 255i), (float)((rgb >> 8i) & 255i), (float)(rgb & 255i)] / 255;
}

/** The colormod for one of a player's colour keys. */
vector
Player_ColorTint(float playerSlot, string infoKey)
{
	float strength = bound(0.0f, autocvar(cg_playerColorTint, 0.5f), 1.0f);
	vector color = Player_ParseColor(getplayerkeyvalue(playerSlot, infoKey));
	float peak;

	/* in a mode with two or more teams (Team Deathmatch, Domination, Freeze
	   Tag, Duel, Archstiletto...) the team colour is what tells sides apart,
	   so it wins over the player's own pick on every engine and in every
	   mode, including the ones that never write team colours to the keys */
	if (teams.TeamCount() >= 2i) {
		int playerTeam = (int)getplayerkeyfloat(playerSlot, "*team");

		if (playerTeam != TEAM_SPECTATOR && playerTeam > 0i && teams.Valid(playerTeam)) {
			vector teamColor = teams.Color(playerTeam);

			if (teamColor != [0, 0, 0])
				color = teamColor;
		}
	}

	peak = max(color[0], max(color[1], color[2]));

	if (strength <= 0.0f || peak <= 0.0f)
		return [1, 1, 1];

	color /= peak;
	return [1, 1, 1] + ([color[0] - 1, color[1] - 1, color[2] - 1] * strength);
}
#endif

float
ncPlayer::predraw(void)
{
	bool localplayer = false;
	bool remoteVisualExtrapolation = false;
	vector remoteRenderOrigin = origin;
	float savedDrawFlags = drawflags;

	/* Prediction must see the same challenger collision mask as the server. */
	ArchChallengers_UpdateCollision(this);

	ncPlayer cl = (ncPlayer)pSeat->m_ePlayer;

	/* figure out if this is the local player. it's either us or us spectating */
	if (isdemo() == 2) {
		localplayer = (entnum == player_localentnum);
	} else if (Client_IsSpectator(cl)) {
		ncSpectator spec = (ncSpectator)pSeat->m_ePlayer;
		if (entnum == spec.m_spectatingEntity && spec.m_spectatingMode == SPECMODE_FIRSTPERSON) {
			localplayer = true;
		}
	} else {
		if (entnum == player_localnum + 1) {
			localplayer = true;
		}
	}

	if (!p_model) {
		p_model = spawn(ncRenderableEntity);
		p_model.effects = 0; /* we want p-models to cast shadows, just like players */
	}

	/* make sure we're enabling shadow rendering on us! */
	effects &= ~EF_NOSHADOW;

	/* Demo seats never run player prediction, including the recorder's slot.
	 * Advance its pose here just like any other network-driven player. */
	if (isdemo() || entnum != player_localnum + 1) {
		/* Never call Physics_Run here. It mutates the network entity's origin and
		 * lets a blocked server player with attempted velocity fly away on an
		 * observer until another PLAYER_ORIGIN delta arrives. Extrapolate only the
		 * rendered copy by one frame, with collision, and leave the linked entity at
		 * its authoritative snapshot for local prediction. */
		if (autocvar(cg_extrapolateClients, 1) && velocity != g_vec_null) {
			vector extrapolateEnd = origin + (velocity * clframetime);
			tracebox(origin, mins, maxs, extrapolateEnd, MOVE_NORMAL, this);

			if (!trace_startsolid) {
				remoteRenderOrigin = trace_endpos;
				remoteVisualExtrapolation = true;
			}
		}

		/* advance animation, normally done in player physics */
		UpdatePlayerAnimation(clframetime);
	} else if (health > 0 && !HasVFlags(VFL_INCAPACITATED)
		&& m_animBackend == ANIMATIONMODEL_SKELETAL
		&& (GetDefBool("fullBodyGestures") || Juliet_IsPsychoMelee(this))
		&& anim_top_delay > 0.0f && anim_top != ACTIVITY_NOTFOUND) {
		/* Owner prediction rolls angles back after each view, but a render
		 * frame need not contain a new input packet to rebuild the pose.
		 * Refresh full-body attacks even on those frames, so stale movement
		 * yaw cannot alternate with aim yaw. Sample only: physics owns clocks. */
		UpdatePlayerAnimation_Skeletal(0.0f);
	}

	/* Advance pose blending / runtime .animgraph once per render frame for both local and remote players. */
	RenderPoseBlend();
	UpdatePlayerAnimGraph(clframetime);
	UpdateDeadlockMoveFX();

	/* Models whose clips keep feet at standing mins.z (-36) sink by
	 * (crouchMins.z - standMins.z) (+18) when pm_boxcenter=1 drops origin.z on
	 * crouch/slide. Lift only the temporary render origin so feet stay planted. */
	vector renderOrigin = remoteVisualExtrapolation ? remoteRenderOrigin : origin;
	bool useRenderOrigin = remoteVisualExtrapolation;
	if (GetDefBool("model_ground_crouch") && (IsCrouching() || HasVFlags(VFL_SLIDING))) {
		float standMinZ = m_pmoveVars.GetStandingMins()[2];
		float crouchMinZ = m_pmoveVars.GetCrouchMins()[2];
		if (crouchMinZ > standMinZ) {
			renderOrigin[2] += (crouchMinZ - standMinZ);
			useRenderOrigin = true;
		}
	}

	/* The claw's hull starts at the hand, so it would fill your own
	 * first-person view. */
	if (entnum != player_localentnum || autocvar_pm_thirdPerson == TRUE)
		ArchMelee_DrawHitbox(this, renderOrigin);

	/* looping idle noise */
	if (sndindex_idle != 0) {
		string sndSample = soundnameforindex(sndindex_idle);
		SoundDef_Precache(sndSample);
		SoundDef_Update(this, CHAN_VOICE, SoundDef_GetID(sndSample), 1.0);
	}

	if (sndindex_idle != clsndindex_idle) {
		if (sndindex_idle == 0) {
			SoundDef_Stop(this, CHAN_VOICE);
		}

		clsndindex_idle = sndindex_idle;
	}

	/* mouth flapping */
	UpdatePlayerJaw(getplayerkeyfloat(this.entnum - 1, "voiploudness"));

	/* apply any necessary filters from ncRenderableEntity */
	RenderFXPass();
	ArchBoss_ApplyRenderScale(this);

	/* the player's colours, as a tint (only over plain rendering, and only for
	 * models without baked uppermap/lowermap primary+secondary layers) */
	if (GetRenderMode() == RM_NORMAL) {
		if (HeroCel_HasPlayerColorLayers(this))
			colormod = [1, 1, 1];
		else
			colormod = Player_ColorTint(entnum - 1, "topcolor");
	}

	/* apply any fire effects, if we're burning (we're of type ncSurfacePropEntity that can burn) */
	RenderFire();
	HeroGuardFX_Draw(this, renderOrigin);
	FrozenGlints_Queue(this, renderOrigin);

	/* if we're inside of a vehicle, it may want to hide or show us regardless */
	if (localplayer && HasVFlags(VFL_INVEHICLE)) {
		ncVehicle veh = (ncVehicle)vehicle;

		if (veh)
			localplayer = veh.HidePlayermodel();
	}

	p_model.SetRenderMode(GetRenderMode());
	p_model.SetRenderColor(GetRenderColor());
	p_model.SetRenderFX(GetRenderFX());
	p_model.SetRenderAmt(GetRenderAmt());

	/* if we're forcing third-person.. or this is not us - render this player */
	if (autocvar_pm_thirdPerson == TRUE || g_view.GetViewMode() == VIEWMODE_THIRDPERSON || !localplayer) {
		/* mark as not-mirror-only; players stay lit through VF_DIM */
		renderflags &= ~RF_EXTERNALMODEL;
		renderflags |= RF_NODIM;
		p_model.renderflags |= RF_NODIM;

		/* same for our attachment */
		p_model.renderflags &= ~RF_EXTERNALMODEL;

		/* let mods override attachments and whatnot */
		UpdatePlayerAttachments(true);

		/* draw a 3D voice blob over its head */
		Voice_Draw3D(this);

		if (m_activeWeapon)
			m_activeWeapon.ClientFX(true);

		/* force drawing us if it's our local player and we're meant to show */
		if (entnum == player_localnum + 1)
			g_view.SetDrawLocalPlayer(true);

	} else { /* we're doing first person stuff */
		/* flags that the model appear in mirrors only */
		renderflags |= RF_EXTERNALMODEL;
		p_model.renderflags |= RF_EXTERNALMODEL;

		/* give mods a chance to de-render attachments */
		UpdatePlayerAttachments(true);

		/* this is here just to make sure our view hides us if it's the local player */
		if (entnum == player_localnum + 1)
			g_view.SetDrawLocalPlayer(false);
	}

	if (p_model) {
		p_model.entnum = entnum;
		p_model.drawmask = 0;

		if (p_model.GetRenderMode() == RM_NORMAL)
			p_model.colormod = Player_ColorTint(entnum - 1, "bottomcolor");

		if (p_model.GetRenderMode() != RM_DONTRENDER)
			addentity(p_model);

		p_model.entnum = 0;
	}

	DirgeAxeTrail_Update(this, this, renderOrigin,
		false, autocvar_pm_thirdPerson == TRUE || !localplayer);

	ArchBossEyes_Queue(this, renderOrigin,
		autocvar_pm_thirdPerson == TRUE || !localplayer);
	if (m_stilettoPunishState >= STILETTO_PUNISH_GUARDBREAK)
		StunStars_Queue(this, renderOrigin,
			autocvar_pm_thirdPerson == TRUE || !localplayer);
	JulietChargeFX_Queue(this, this, renderOrigin,
		false, autocvar_pm_thirdPerson == TRUE || !localplayer);

	StilettoOnionFX_Draw(this, renderOrigin,
		autocvar_pm_thirdPerson == TRUE || !localplayer);
	HeroGrooveLabel_Queue(this, renderOrigin,
		autocvar_pm_thirdPerson == TRUE || !localplayer);

	/* this needs to be called absolutely last */
	/* we're calling this so that the shadow can still be drawn */
	if (GetRenderMode() != RM_DONTRENDER) {
		vector authoritativeOrigin = origin;

		/* addentity copies the render fields immediately. Do not call setorigin for
		 * this temporary offset: the linked collision hull must stay authoritative. */
		if (useRenderOrigin) {
			origin = renderOrigin;
		}
		HeroCel_AddEntity(this);
		HeroGuardFX_DrawModel(this, this);
		ArchLungeFX_DrawModel(this);
		JulietReloadFX_DrawModel(this, this);
		ArchBoss_DrawOutline(this);
		origin = authoritativeOrigin;
	}

	drawflags = savedDrawFlags;
	return (PREDRAW_NEXT);
}

void
ncPlayer::postdraw(void)
{
	HeroGrooveLabel_Draw(this);
	ArchHud_DrawDoom(this);
}

void
ncPlayer::OnRemoveEntity(void)
{
	ClearPoseBlend();
	DirgeAxeTrail_Clear(this);
	ArchBossEyes_Clear(this);
	StilettoOnionFX_Clear(this);
	if (m_guardFXModel)
		remove(m_guardFXModel);
	m_guardFXModel = __NULL__;
	if (p_model)
		p_model.Destroy();

	if (m_pmoveVars)
		m_pmoveVars.Destroy();

	super::OnRemoveEntity();
}

vector
ncPlayer::CalculateLean(vector viewAngle)
{
	vector shift = anglesToRight(viewAngle);
	vector output;
	vector srcPos;
	float heightChange;
	ncPlayer pl = (ncPlayer)pSeat->m_ePlayer;

	if (CanLean() == false) {
		pSeat->m_flLeaning = 0.0f;
		pSeat->m_iLeanDir = 0;
		return (g_vec_null);
	}

	if (pSeat->m_iLeanDir > 0i) {
		pSeat->m_flLeaning += frametime * 5;
	} else if (pSeat->m_iLeanDir < 0i) {
		pSeat->m_flLeaning -= frametime * 5;
	} else {
		pSeat->m_flLeaning = lerp(pSeat->m_flLeaning, 0.0, frametime * 10);
	}

	if (pSeat->m_flLeaning > 1.0) {
		pSeat->m_flLeaning = 1.0f;
	}

	if (pSeat->m_flLeaning < -1.0) {
		pSeat->m_flLeaning = -1.0f;
	}

	heightChange = cos(pSeat->m_flLeaning) * 4;
	srcPos = pl.GetEyePos();
	output = shift * (pSeat->m_flLeaning * 15.0);
	tracebox(srcPos, [-8,-8,-8], [8,8,8], srcPos + output, MOVE_NORMAL, pl);

	return output * trace_fraction + (shift * -1.0) + [0, 0, heightChange];
}

/* Moves a value toward its goal so that it decelerates into it; 0 = snap */
float
Camera_DecelEase(float value, float goal, float accel)
{
	float remain, left;

	if (accel <= 0)
		return goal;

	remain = max(0, sqrt(fabs(goal - value) / accel) - clframetime);
	left = accel * remain * remain;
	return (goal > value) ? goal - left : goal + left;
}

/* closest distance ahead of the eye that shots are turned toward */
#define THIRDPERSON_AIM_MINDIST 48

/* Cosine ease between two camera poses, 0..1 */
static float
ThirdPerson_PoseEase(float t)
{
	return 0.5 * (1 - cos(t * M_PI));
}

/* Over-the-shoulder camera with Deadlock's rig (docs/thirdperson-camera.md).
 * It orbits a pivot above the feet, sits right of it, and eases its distance
 * between a level, a straight-down and a straight-up pose. When something is
 * in the way it falls back toward a near pose behind the shoulder.
 * Only the rendered view passes advance, so its eases step once per frame. */
vector
ncPlayer::ThirdPersonCameraOrigin(vector camAngles, bool advance)
{
	vector fwd = anglesToForward(camAngles);
	vector rgt = anglesToRight(camAngles);
	vector upv = anglesToUp(camAngles);
	vector box = [autocvar_pm_thirdPersonRadius, autocvar_pm_thirdPersonRadius, autocvar_pm_thirdPersonRadius];
	float pitch = camAngles[0];
	float rig = ThirdPersonCameraScale();
	float dist, full, frac;
	vector pivot, near, want;

	/* positive pitch looks down */
	while (pitch > 180)
		pitch -= 360;
	while (pitch < -180)
		pitch += 360;
	pitch = bound(-90, pitch, 90);

	if (advance)
		pSeat->m_flThirdPersonCrouch = Camera_DecelEase(pSeat->m_flThirdPersonCrouch,
		    HasVFlags(VFL_CROUCHING) ? 1 : 0, autocvar_pm_thirdPersonCrouchAccel);

	dist = (pitch > 0) ? autocvar_pm_thirdPersonDistDown : autocvar_pm_thirdPersonDistUp;
	dist = autocvar_pm_thirdPersonDist + (dist - autocvar_pm_thirdPersonDist) * ThirdPerson_PoseEase(fabs(pitch) / 90);
	dist *= rig;

	pivot = pSeat->m_vecPredictedOrigin;
	pivot[2] += mins[2] + rig * (autocvar_pm_thirdPersonPivot
	    + (autocvar_pm_thirdPersonPivotCrouch - autocvar_pm_thirdPersonPivot) * pSeat->m_flThirdPersonCrouch);

	/* eye to pivot, so a low ceiling can't swallow the pivot */
	tracebox(GetEyePos(), -box, box, pivot, MOVE_NOMONSTERS, this);
	pivot = trace_endpos;

	near = pivot + (rgt * autocvar_pm_thirdPersonNearSide - fwd * autocvar_pm_thirdPersonNearBack) * rig;
	tracebox(pivot, -box, box, near, MOVE_NOMONSTERS, this);
	near = trace_endpos;

	want = pivot - fwd * dist + (rgt * autocvar_pm_thirdPersonSide + upv * autocvar_pm_thirdPersonUp) * rig;
	tracebox(near, -box, box, want, MOVE_NOMONSTERS, this);

	/* pull in at once, ease back out so the camera doesn't pop */
	full = vlen(want - near);
	if (full <= 0)
		return near;
	frac = trace_fraction;
	if (!advance)
		return near + (want - near) * min(frac, pSeat->m_flThirdPersonOut);
	if (autocvar_pm_thirdPersonReturnSpeed > 0)
		frac = min(frac, pSeat->m_flThirdPersonOut + autocvar_pm_thirdPersonReturnSpeed * clframetime / full);
	pSeat->m_flThirdPersonOut = frac;
	return near + (want - near) * frac;
}

void
ncPlayer::UpdateAliveCam(void)
{
	vector cam_pos = GetEyePos();

#if defined(VALVE) || defined(CSTRIKE) || defined(GEARBOX) || defined(TFC) || defined(REWOLF)
	//view_angles = Camera_RunBob(view_angles);
	//view_angles = Camera_StrafeRoll(view_angles);
	cam_pos += CalculateLean(view_angles);
	g_view.SetCameraAngle(view_angles);
	g_view.SetCameraOrigin(cam_pos );
#else
	view_angles = Camera_RunBob(view_angles);
	view_angles = Camera_StrafeRoll(view_angles);
	cam_pos += CalculateLean(view_angles);
	g_view.SetCameraAngle(view_angles);
	g_view.SetCameraOrigin(cam_pos + Camera_AddCamBob(view_angles));
#endif

	if (vehicle) {
		ncVehicle veh = (ncVehicle)vehicle;

		if (veh.UpdateView)
			veh.UpdateView();
	} else if (!IsDead()) {
		if (autocvar_pm_thirdPerson == TRUE) {
			g_view.SetCameraOrigin(ThirdPersonCameraOrigin(view_angles, true));
		}
	}

	Shake_Update(this);
	g_view.AddPunchAngle(m_punchAngle);
}

/* The third-person camera sits off to the side of the eye the shots leave
 * from. Aim the player at what the centre of the screen shows, so shots land on
 * the crosshair and the camera itself never has to turn. Movement stays
 * relative to the camera. */
void
ncPlayer::ThirdPersonAimInput(void)
{
	vector viewAng = input_angles;
	vector fwd, eye, cam, start, toAim, aim, move;
	float yaw;

	pSeat->m_vecThirdPersonAim = viewAng;

	if (autocvar_pm_thirdPerson != TRUE || !autocvar_pm_thirdPersonAimConverge)
		return;
	if (vehicle || IsDead() || ncXRManager::Available(this))
		return;

	fwd = anglesToForward(viewAng);
	eye = pSeat->m_vecPredictedOrigin + view_ofs;
	cam = ThirdPersonCameraOrigin(viewAng, false);

	/* skip what is between the camera and the player */
	start = cam + fwd * max(0, (eye - cam) * fwd);
	traceline(start, start + fwd * 8192, MOVE_NORMAL, this);
	toAim = trace_endpos - eye;

	/* right against a wall the angle would get extreme */
	if (toAim * fwd < THIRDPERSON_AIM_MINDIST)
		toAim = start + fwd * THIRDPERSON_AIM_MINDIST - eye;

	aim = vectoangles(toAim);
	aim[0] = bound(-89, fixAngleDelta(aim[0]), 89);
	aim[2] = viewAng[2];

	yaw = (viewAng[1] - aim[1]) * (M_PI / 180);
	move = input_movevalues;
	input_movevalues[0] = rint(move[0] * cos(yaw) + move[1] * sin(yaw));
	input_movevalues[1] = rint(move[1] * cos(yaw) - move[0] * sin(yaw));
	input_angles = aim;
	pSeat->m_vecThirdPersonAim = aim;
}

var float autocvar_cl_forwardspeed = 190;
var float autocvar_cl_sidespeed = 152;
var float autocvar_cl_backspeed = 133;

void
ncPlayer::ClientInputFrame(void)
{
	if (Util_IsPaused())
		return;

	/* fake spectators want the same input as real ones. */
	if (IsFakeSpectator()) {
		ncSpectator::ClientInputFrame();
		return;
	}

	/* If we are inside a VGUI, don't let the client do stuff outside */
	if (VGUI_Active() || pSeat->m_bInterfaceFocused) {
		input_impulse = 0;
		input_buttons = 0;
		return;
	}

	/* background maps have no input */
	if (serverkeyfloat("background") == 1)
		return;

	if (pSeat->m_iInputAttack2 == true) {
		input_buttons |= INPUT_SECONDARY;
	}
	if (pSeat->m_iInputStilettoDash == true) {
		input_buttons |= INPUT_STILETTO_DASH;
	}
	if (pSeat->m_iInputHeroMelee == true) {
		input_buttons |= INPUT_MELEE;
	}
	if (pSeat->m_iInputHeroTool == true) {
		input_buttons |= INPUT_HERO_TOOL;
	}
	/* The server expires guard after 1.5 seconds without a held-input update.
	 * Refresh from input processing, never from visual rendering/prediction. */
	if (pSeat->m_iInputHeroGuard && health > 0 && m_julietDashRecovery <= 0.0f
	    && !HeroActions_GuardLocked(this)
	    && cltime >= pSeat->m_flHeroGuardRefresh) {
		localcmd("cmd hero_guard 1\n");
		pSeat->m_flHeroGuardRefresh = cltime + 0.4;
	}
	if (pSeat->m_iInputReload == true) {
		input_buttons |= INPUT_RELOAD;
	}
	if (pSeat->m_iInputUse == true) {
		input_buttons |= INPUT_USE;
	}
	if (pSeat->m_iInputDuck == true) {
		input_buttons |= INPUT_CROUCH;
	}
	if (pSeat->m_iInputSprint == true) {
		input_buttons |= INPUT_SPRINT;
	}
	if (pSeat->m_iInputJump == true) {
		input_buttons |= INPUT_JUMP;
	}

	/* forget a selection whose weapon is gone (freed by a hero switch or
	   a respawn), so the old edict number is not sent forever */
	if (pSeat->m_iHUDWeaponSelected) {
		entity selectedWeapon = findentity(world, ::entnum, (float)pSeat->m_iHUDWeaponSelected);

		if (!selectedWeapon || selectedWeapon._isWeapon != true) {
			pSeat->m_iHUDWeaponSelected = 0i;
		}
	}

	if (pSeat->m_iHUDWeaponSelected) {
		input_cursor_entitynumber = pSeat->m_iHUDWeaponSelected;
	} else {
		input_cursor_entitynumber = 0;
	}

	/* IW style stance override */
	if (pSeat->m_dForceStance == STANCE_CROUCH) {
		input_buttons |= INPUT_CROUCH;
	} else if (pSeat->m_dForceStance == STANCE_PRONE) {
		input_buttons |= INPUT_PRONE;
	}

	/* some input overrides for XR */
	if (ncXRManager::Available(this)) {
		if (pSeat->m_bMoveForward) {
			input_movevalues[0] = 100;
		}

		if (pSeat->m_iInputAttack) {
			input_buttons |= INPUT_PRIMARY;
		}
	}

	/* compat */
	if (input_impulse == 201) {
		sendevent("Spraylogo", "");
	}

	if (pSeat->m_flCameraTime > time) {
		/* TODO: Supress the changing of view_angles/input_angles. */
	}

	vector movementDir = vectorNormalize(input_movevalues);

	/* normalize movement values */
	input_movevalues[0] = movementDir[0] * fabs(input_movevalues[0]);
	input_movevalues[1] = movementDir[1] * fabs(input_movevalues[1]);

	//if (mode_tempstate == 0)
	if (input_movevalues[0] > 0)
	if (pSeat->m_iSprinting == true) {
		input_buttons |= INPUT_SPRINT;
		input_movevalues[0] *= 1.5f;
		input_movevalues[1] *= 1.5f;
		input_movevalues[2] *= 1.5f;
	} else {
		input_buttons &= ~INPUT_SPRINT;
	}

	input_movevalues[0] = floor(input_movevalues[0]);
	input_movevalues[1] = floor(input_movevalues[1]);
	input_movevalues[2] = floor(input_movevalues[2]);

	ThirdPersonAimInput();
}

void
ncPlayer::_ReceiveComplete(float flNew, float flChanged)
{

}

void
ncPlayer::ReceivePlayerEntity(float isNew, float flChanged)
{
	/* store which input sequence we're on, this helps us
	 * later when we run prediction again between last/latest
	 * servercommandframe */
	sequence = servercommandframe;

	/* HACK: we need to make this more reliable */
	if (flChanged == UPDATE_ALL) {
		/* we respawned */
		gravity = 1.0f;
	}

	READENTITY_INT(entityDefID, PLAYER_MODELINDEX)
	READENTITY_INT(modelindex, PLAYER_MODELINDEX)
	READENTITY_INT(vw_index, PLAYER_MODELINDEX)
	READENTITY_BYTE(colormap, PLAYER_MODELINDEX)
	READENTITY_BYTE(m_renderMode, PLAYER_MODELINDEX)
	READENTITY_BYTE(m_renderFX, PLAYER_MODELINDEX)
	READENTITY_BYTE(m_renderColor[0], PLAYER_MODELINDEX)
	READENTITY_BYTE(m_renderColor[1], PLAYER_MODELINDEX)
	READENTITY_BYTE(m_renderColor[2], PLAYER_MODELINDEX)
	READENTITY_BYTE(m_renderAmount, PLAYER_MODELINDEX)
	READENTITY_ENTNUM(m_itemStart, PLAYER_ITEMS)
	READENTITY_ENTNUM(activeweapon, PLAYER_WEAPON)
	/* This numeric entity reference is authoritative network state. Preserve it
	 * separately before prediction can save a transient local zero over it. */
	if (flChanged & PLAYER_WEAPON) {
		activeweapon_net = activeweapon;
	}
	READENTITY_COORD(origin[0], PLAYER_ORIGIN)
	READENTITY_COORD(origin[1], PLAYER_ORIGIN)
	READENTITY_COORD(origin[2], PLAYER_ORIGIN)
	READENTITY_ANGLE(v_angle[0], PLAYER_ANGLES)
	READENTITY_ANGLE(v_angle[1], PLAYER_ANGLES)
	READENTITY_ANGLE(v_angle[2], PLAYER_ANGLES)
	READENTITY_ANGLE(angles[0], PLAYER_ANGLES)
	READENTITY_ANGLE(angles[1], PLAYER_ANGLES)
	READENTITY_ANGLE(angles[2], PLAYER_ANGLES)
	READENTITY_COORD(velocity[0], PLAYER_VELOCITY)
	READENTITY_COORD(velocity[1], PLAYER_VELOCITY)
	READENTITY_COORD(velocity[2], PLAYER_VELOCITY)
	READENTITY_COORD(m_pmoveBaseVelocity[0], PLAYER_PUNCHANGLE)
	READENTITY_COORD(m_pmoveBaseVelocity[1], PLAYER_PUNCHANGLE)
	READENTITY_COORD(m_pmoveBaseVelocity[2], PLAYER_PUNCHANGLE)
	READENTITY_COORD(m_pmoveHookVelocity[0], PLAYER_PUNCHANGLE)
	READENTITY_COORD(m_pmoveHookVelocity[1], PLAYER_PUNCHANGLE)
	READENTITY_COORD(m_pmoveHookVelocity[2], PLAYER_PUNCHANGLE)
	READENTITY_FLOAT(m_netEffects, PLAYER_FLAGS)
	READENTITY_FLOAT(flags, PLAYER_FLAGS)
	READENTITY_INT(m_nuclideFlags, PLAYER_FLAGS)
	READENTITY_FLOAT(gflags, PLAYER_FLAGS)
	READENTITY_FLOAT(gravity, PLAYER_FLAGS)
	READENTITY_FLOAT(friction, PLAYER_FLAGS)
	READENTITY_FLOAT(m_timeSinceJump, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_timeSinceTeleport, PLAYER_TIMINGS)
	READENTITY_BYTE(m_weaponAnimSequence, PLAYER_WEAPONFRAME)
	READENTITY_BYTE(health, PLAYER_HEALTH)
	READENTITY_BYTE(armor, PLAYER_HEALTH)
	READENTITY_COORD(mins[0], PLAYER_SIZE)
	READENTITY_COORD(mins[1], PLAYER_SIZE)
	READENTITY_COORD(mins[2], PLAYER_SIZE)
	READENTITY_COORD(maxs[0], PLAYER_SIZE)
	READENTITY_COORD(maxs[1], PLAYER_SIZE)
	READENTITY_COORD(maxs[2], PLAYER_SIZE)
	READENTITY_BYTE(view_ofs[2], PLAYER_SIZE)
	READENTITY_BYTE(movetype, PLAYER_MOVETYPE)
	READENTITY_BYTE(solid, PLAYER_MOVETYPE)
	READENTITY_FLOAT(m_punchAngle[0], PLAYER_PUNCHANGLE)
	READENTITY_FLOAT(m_punchAngle[1], PLAYER_PUNCHANGLE)
	READENTITY_FLOAT(m_punchAngle[2], PLAYER_PUNCHANGLE)
	READENTITY_FLOAT(m_punchVelocity[0], PLAYER_PUNCHANGLE)
	READENTITY_FLOAT(m_punchVelocity[1], PLAYER_PUNCHANGLE)
	READENTITY_FLOAT(m_punchVelocity[2], PLAYER_PUNCHANGLE)
	READENTITY_FLOAT(viewzoom, PLAYER_VIEWZOOM)
	READENTITY_FLOAT(sndindex_idle, PLAYER_VIEWZOOM)
	READENTITY_FLOAT(m_timeSinceTeleport, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_currentStamina, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_weaponAnimTime, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_timeUntilNextAttack, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_timeUntilNextIdle, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_timeUntilReloaded, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_heroMeleeHolster, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_heroMeleeCooldown, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_vagrantKnifeAway, PLAYER_TIMINGS)
	READENTITY_FLOAT(m_meleeClashLock, PLAYER_TIMINGS)
	READENTITY_ENTNUM(vehicle_entnum, PLAYER_VEHICLE)
	READENTITY_BYTE(m_spectatingEntity, PLAYER_SPECTATE)
	READENTITY_BYTE(m_spectatingMode, PLAYER_SPECTATE)
	READENTITY_BYTE(m_spectatingFlags, PLAYER_SPECTATE)
	READENTITY_BYTE(m_animBackend, PLAYER_TOPFRAME)
	READENTITY_SHORT(anim_top, PLAYER_TOPFRAME)
	READENTITY_FLOAT(anim_top_time, PLAYER_TOPFRAME)
	READENTITY_FLOAT(anim_top_delay, PLAYER_TOPFRAME)
	READENTITY_SHORT(anim_bottom, PLAYER_BOTTOMFRAME)
	READENTITY_FLOAT(anim_bottom_time, PLAYER_BOTTOMFRAME)

	READENTITY_INT(m_stilettoGrappleCharges, PLAYER_STILETTO)
	READENTITY_COORD(m_stilettoWallNorm[0], PLAYER_STILETTO)
	READENTITY_COORD(m_stilettoWallNorm[1], PLAYER_STILETTO)
	READENTITY_COORD(m_stilettoWallNorm[2], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallJumpCooldown, PLAYER_STILETTO)
	READENTITY_FLOAT(m_limbDisarmTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_archEscapeLock, PLAYER_STILETTO)
	READENTITY_FLOAT(m_limbSlowTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_limbSlowTotal, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoAirDodgeCharges, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoAirStallCharges, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoAirStallTime, PLAYER_STILETTO)
	READENTITY_COORD(m_stilettoDashAddVel[0], PLAYER_STILETTO)
	READENTITY_COORD(m_stilettoDashAddVel[1], PLAYER_STILETTO)
	READENTITY_COORD(m_stilettoDashAddVel[2], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoParryTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoAirTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunNorm[0], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunNorm[1], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunNorm[2], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunLockTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunLockNorm[0], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunLockNorm[1], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallRunLockNorm[2], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoClingDashTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoClingDashDir[0], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoClingDashDir[1], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoClingDashDir[2], PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoWallTapTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoClingWindup, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoClingWindupAct, PLAYER_STILETTO)
	/* Public, so opponents see the Guard Break stun pose and stars. */
	READENTITY_INT(m_stilettoPunishState, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_stilettoPunishTime, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_stilettoBackstabSlowTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_julietOrbDebuffTime, PLAYER_STILETTO)
	READENTITY_FLOAT(m_julietOrbInside, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoSnareInside, PLAYER_STILETTO)
	READENTITY_INT(m_stilettoLungeCharging, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_stilettoLungeCharge, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_stilettoLungeSeqStrength, PLAYER_STILETTO)
	READENTITY_INT(m_stilettoLungeFlight, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoLungeCooldown, PLAYER_STILETTO)
	READENTITY_INT(m_stilettoLungeLaunch, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoLungeQuickTime, PLAYER_STILETTO)
	READENTITY_INT(m_archMove, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_archMoveTime, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_archMoveYaw, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_archGrabHits, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_archMeleeHits, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_archBackHits, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_archRecentHit, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_archNeedRelease, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_archGrabWindow, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_grabInfo, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_grabBeatLeft, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_doomInfo, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_archSlam, PLAYER_STILETTO)
	READENTITY_INT(m_archInstallMode, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_archInstall, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_stilettoPrevButtons, PLAYER_STILETTO)
	READENTITY_FLOAT(m_stilettoDoubleJumpCharges, PLAYER_STILETTO)
	/* Visible charge growth must survive the remote PLAYER_STILETTO filter. */
	READENTITY_FLOAT(m_julietChargeLevel, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_julietStoredCharge, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_julietReloadSequence, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_julietOrbsOut, PLAYER_HERO_ACTIONS)
	/* Remote animation selection needs these even without owner prediction. */
	READENTITY_INT(m_julietCharging, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_julietDashRecovery, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_julietMoveLatch, PLAYER_STILETTO)

	READENTITY_INT(m_stilettoEchoSequence, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_stilettoEchoKind, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpTime, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpRecovery, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpStart[0], PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpStart[1], PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpStart[2], PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpDestination[0], PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpDestination[1], PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_heroWarpDestination[2], PLAYER_HERO_ACTIONS)

	READENTITY_INT(m_heroGuardState, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_heroWeaponMode, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_heroGrooveType, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_heroGuardHP, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_heroGuardHPMax, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_drive, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_driveMax, PLAYER_HERO_ACTIONS)
	READENTITY_FLOAT(m_ex, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_exMax, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_heroGrooveActionSequence, PLAYER_HERO_ACTIONS)
	READENTITY_INT(m_heroGrooveActionKind, PLAYER_HERO_ACTIONS)
	HeroGrooveLabel_Receive(this, isNew);

	/* we only really care about the declclass for decl lookups.
	 * Always sync from entityDefID when present â€” CSQC prediction overwrites
	 * anim_bottom from m_act*, and IQM has no HL activity codes to fall back on. */
	if (entityDefID != 0) {
		string fromNet = EntityDef_NameFromNetID(entityDefID);
		if (STRING_SET(fromNet))
			declclass = fromNet;
	}
	if (STRING_SET(declclass)) {
		float modelScale = GetDefFloat("modelscale");
		if (modelScale <= 0.0f) {
			modelScale = 1.0f;
		}
		/* Player model scale is visual. SetScale() would replace the received
		 * collision hull using stale (often zero) m_internalMins/Maxs. */
		scale = modelScale;
	}
	if (isNew || (flChanged & PLAYER_MODELINDEX)) {
		_UpdateGeomset();
		ClearPoseBlend();
		StilettoOnionFX_Clear(this);
		m_onionInitialized = false;
	}
	if (flChanged & PLAYER_MODELINDEX) {
		if (skeletonindex) {
			skel_delete(skeletonindex);
			skeletonindex = 0;
		}
		m_agInit = false;
	}

	if (isNew || flChanged & PLAYER_MODELINDEX || flChanged == UPDATE_ALL) {
		_UpdatePMoveVars();
		setsize(this, mins, maxs);
	}

	for (int i = 0i; i < MAX_AMMO_TYPES; i++) {
		READENTITY_BYTE(m_ammoTypes[i], PLAYER_AMMOTYPES)

		if (m_ammoTypes[i] != m_ammoTypes_net[i]) {
			HUD_AmmoChanged(i, m_ammoTypes[i], m_ammoTypes[i] - m_ammoTypes_net[i]);
		}
	}



	if (flChanged & PLAYER_SIZE) {
		setsize(this, mins, maxs);
	}

	if (flChanged & PLAYER_WEAPON || flChanged & PLAYER_MODELINDEX) {
		RefreshPlayerAnimations();
	}

	PredictPreFrame();
	Relink();

	/* Snap interpolation anchor when origin is authoritative this update.
	 * Otherwise remotes can visually linger at oldorigin (often 0,0,0) until
	 * the next velocity/origin delta. */
	if (isNew || (flChanged & PLAYER_ORIGIN) || flChanged == UPDATE_ALL) {
		oldorigin = origin;
	}

	if (flChanged & PLAYER_SPECTATE) {
		m_flLastSpecTargetChange = time;
	}
}

void
ncPlayer::PredictPreFrame(void)
{
#ifdef CLIENT
	/* Client reinitialization/focus transitions can clear the working numeric
	 * reference without a PLAYER_WEAPON update. The last received snapshot stays
	 * authoritative until the server explicitly sends another value. */
	if (activeweapon == 0 && activeweapon_net != 0) {
		if (cvar("cl_viewmodelDebug")) {
			printf("VMDBG restore authoritative weapon=%g\n", activeweapon_net);
		}
		activeweapon = activeweapon_net;
		m_activeWeapon = (ncWeapon)findentity(world, ::entnum, activeweapon);
	}
#endif
	if (vehicle) {
		ncVehicle veh = (ncVehicle)vehicle;
		veh.PredictPreFrame();
	}

	/* Same race as ProcessInput: findfloat can hit a weapon whose ReceiveEntity
	   set _isItem before spawnfunc filled the CSQC vtable â€” PredictPreFrame null. */
	for (ncItem items = __NULL__; (items = (ncItem)findfloat(items, ::_isItem, true));) {
		if (!wasfreed(items) && items.PredictPreFrame) {
			items.PredictPreFrame();
		}
	}

	SAVE_STATE(modelindex)
	SAVE_STATE(colormap)
	SAVE_STATE(m_renderMode)
	SAVE_STATE(m_renderFX)
	SAVE_STATE(m_renderColor)
	SAVE_STATE(m_renderAmount)
	SAVE_STATE(origin)
	SAVE_STATE(v_angle)
	SAVE_STATE(angles)
	SAVE_STATE(velocity)
	SAVE_STATE(m_pmoveBaseVelocity)
	SAVE_STATE(m_pmoveHookVelocity)
	SAVE_STATE(flags)
	SAVE_STATE(m_nuclideFlags)
	SAVE_STATE(gflags)
	SAVE_STATE(gravity)
	SAVE_STATE(friction)
	SAVE_STATE(m_timeSinceJump)
	SAVE_STATE(m_timeSinceTeleport)
	SAVE_STATE(m_itemList)
	SAVE_STATE(m_weaponAnimSequence)
	SAVE_STATE(health)
	SAVE_STATE(armor)
	SAVE_STATE(mins)
	SAVE_STATE(maxs)
	SAVE_STATE(view_ofs)
	SAVE_STATE(movetype)
	SAVE_STATE(solid)
	SAVE_STATE(m_punchAngle)
	SAVE_STATE(m_punchVelocity)
	SAVE_STATE(viewzoom)
	SAVE_STATE(m_timeSinceTeleport)
	SAVE_STATE(m_currentStamina)
	SAVE_STATE(m_weaponAnimTime)
	SAVE_STATE(m_timeUntilNextAttack)
	SAVE_STATE(m_timeUntilNextIdle)
	SAVE_STATE(m_timeUntilReloaded)
	SAVE_STATE(m_heroMeleeHolster)
	SAVE_STATE(m_heroMeleeCooldown)
	SAVE_STATE(m_vagrantKnifeAway)
	SAVE_STATE(m_meleeClashLock)
	SAVE_STATE(vehicle_entnum)
	SAVE_STATE(m_spectatingEntity)
	SAVE_STATE(m_spectatingMode)
	SAVE_STATE(m_spectatingFlags)
	SAVE_STATE(anim_top)
	SAVE_STATE(anim_top_delay)
	SAVE_STATE(anim_top_time)
	SAVE_STATE(anim_bottom)
	SAVE_STATE(anim_bottom_time)
	SAVE_STATE(sndindex_idle)
	SAVE_STATE(activeweapon)
	SAVE_STATE(m_animBackend)
	SAVE_STATE(m_stilettoGrappleCharges)
	SAVE_STATE_FIELD(m_stilettoGrappleChargeTimers, 0)
	SAVE_STATE_FIELD(m_stilettoGrappleChargeTimers, 1)
	SAVE_STATE_FIELD(m_stilettoGrappleChargeTimers, 2)
	SAVE_STATE(m_stilettoGrappleUsedInMidair)
	SAVE_STATE(m_stilettoWallNorm)
	SAVE_STATE(m_stilettoWallJumpCooldown)
	SAVE_STATE(m_limbDisarmTime)
	SAVE_STATE(m_archEscapeLock)
	SAVE_STATE(m_limbSlowTime)
	SAVE_STATE(m_limbSlowTotal)
	SAVE_STATE(m_stilettoAirDodgeCharges)
	SAVE_STATE(m_stilettoAirStallCharges)
	SAVE_STATE(m_stilettoAirStallTime)
	SAVE_STATE(m_stilettoDashAddVel)
	SAVE_STATE(m_stilettoEchoSequence)
	SAVE_STATE(m_stilettoEchoKind)
	SAVE_STATE(m_heroWarpTime)
	SAVE_STATE(m_heroWarpRecovery)
	SAVE_STATE(m_heroWarpStart)
	SAVE_STATE(m_heroWarpDestination)

	SAVE_STATE(m_stilettoParryTime)
	SAVE_STATE(m_stilettoAirTime)
	SAVE_STATE(m_stilettoWallRunTime)
	SAVE_STATE(m_stilettoWallRunNorm)
	SAVE_STATE(m_stilettoWallRunLockTime)
	SAVE_STATE(m_stilettoWallRunLockNorm)
	SAVE_STATE(m_stilettoClingDashTime)
	SAVE_STATE(m_stilettoClingDashDir)
	SAVE_STATE(m_stilettoWallTapTime)
	SAVE_STATE(m_stilettoClingWindup)
	SAVE_STATE(m_stilettoClingWindupAct)
	SAVE_STATE(m_stilettoPunishState)
	SAVE_STATE(m_stilettoPunishTime)
	SAVE_STATE(m_stilettoBackstabSlowTime)
	SAVE_STATE(m_julietOrbDebuffTime)
	SAVE_STATE(m_julietOrbInside)
	SAVE_STATE(m_stilettoSnareInside)
	SAVE_STATE(m_stilettoLungeCharging)
	SAVE_STATE(m_stilettoLungeCharge)
	SAVE_STATE(m_stilettoLungeSeqStrength)
	SAVE_STATE(m_stilettoLungeFlight)
	SAVE_STATE(m_stilettoLungeCooldown)
	SAVE_STATE(m_stilettoLungeLaunch)
	SAVE_STATE(m_stilettoLungeQuickTime)
	SAVE_STATE(m_archMove)
	SAVE_STATE(m_archMoveTime)
	SAVE_STATE(m_archMoveYaw)
	SAVE_STATE(m_archGrabHits)
	SAVE_STATE(m_archMeleeHits)
	SAVE_STATE(m_archBackHits)
	SAVE_STATE(m_archRecentHit)
	SAVE_STATE(m_archNeedRelease)
	SAVE_STATE(m_archGrabWindow)
	SAVE_STATE(m_grabInfo)
	SAVE_STATE(m_grabBeatLeft)
	SAVE_STATE(m_doomInfo)
	SAVE_STATE(m_archSlam)
	SAVE_STATE(m_stilettoPrevButtons)
	SAVE_STATE(m_stilettoDoubleJumpCharges)
	SAVE_STATE(m_julietChargeLevel)
	SAVE_STATE(m_julietStoredCharge)
	SAVE_STATE(m_julietReloadSequence)
	SAVE_STATE(m_julietOrbsOut)
	SAVE_STATE(m_julietCharging)
	SAVE_STATE(m_julietDashRecovery)
	SAVE_STATE(m_julietMoveLatch)

	for (int i = 0i; i < MAX_AMMO_TYPES; i++) {
		m_ammoTypes_net[i] = m_ammoTypes[i];
	}
}

void
ncPlayer::PredictPostFrame(void)
{
	ROLL_BACK(modelindex)
	ROLL_BACK(colormap)
	ROLL_BACK(m_renderMode)
	ROLL_BACK(m_renderFX)
	ROLL_BACK(m_renderColor)
	ROLL_BACK(m_renderAmount)
	ROLL_BACK(origin)
	ROLL_BACK(v_angle)
	ROLL_BACK(angles)
	ROLL_BACK(velocity)
	ROLL_BACK(m_pmoveBaseVelocity)
	ROLL_BACK(m_pmoveHookVelocity)
	ROLL_BACK(flags)
	ROLL_BACK(m_nuclideFlags)
	ROLL_BACK(gflags)
	ROLL_BACK(gravity)
	ROLL_BACK(friction)
	ROLL_BACK(m_timeSinceJump)
	ROLL_BACK(m_timeSinceTeleport)
	ROLL_BACK(m_weaponAnimSequence)
	ROLL_BACK(health)
	ROLL_BACK(armor)
	ROLL_BACK(mins)
	ROLL_BACK(maxs)
	ROLL_BACK(view_ofs)
	ROLL_BACK(movetype)
	ROLL_BACK(solid)
	ROLL_BACK(m_punchAngle)
	ROLL_BACK(m_punchVelocity)
	ROLL_BACK(viewzoom)
	ROLL_BACK(m_timeSinceTeleport)
	ROLL_BACK(m_currentStamina)
	ROLL_BACK(m_weaponAnimTime)
	ROLL_BACK(m_timeUntilNextAttack)
	ROLL_BACK(m_timeUntilNextIdle)
	ROLL_BACK(m_timeUntilReloaded)
	ROLL_BACK(m_heroMeleeHolster)
	ROLL_BACK(m_heroMeleeCooldown)
	ROLL_BACK(m_vagrantKnifeAway)
	ROLL_BACK(m_meleeClashLock)
	ROLL_BACK(m_spectatingEntity)
	ROLL_BACK(m_spectatingMode)
	ROLL_BACK(m_spectatingFlags)
	ROLL_BACK(anim_top)
	ROLL_BACK(anim_top_delay)
	ROLL_BACK(anim_top_time)
	ROLL_BACK(anim_bottom)
	ROLL_BACK(anim_bottom_time)
	ROLL_BACK(sndindex_idle)
	ROLL_BACK(m_animBackend)
	ROLL_BACK(m_stilettoGrappleCharges)
	ROLL_BACK_FIELD(m_stilettoGrappleChargeTimers, 0)
	ROLL_BACK_FIELD(m_stilettoGrappleChargeTimers, 1)
	ROLL_BACK_FIELD(m_stilettoGrappleChargeTimers, 2)
	ROLL_BACK(m_stilettoGrappleUsedInMidair)
	ROLL_BACK(m_stilettoWallNorm)
	ROLL_BACK(m_stilettoWallJumpCooldown)
	ROLL_BACK(m_limbDisarmTime)
	ROLL_BACK(m_archEscapeLock)
	ROLL_BACK(m_limbSlowTime)
	ROLL_BACK(m_limbSlowTotal)
	ROLL_BACK(m_stilettoAirDodgeCharges)
	ROLL_BACK(m_stilettoAirStallCharges)
	ROLL_BACK(m_stilettoAirStallTime)
	ROLL_BACK(m_stilettoDashAddVel)
	ROLL_BACK(m_stilettoEchoSequence)
	ROLL_BACK(m_stilettoEchoKind)
	ROLL_BACK(m_heroWarpTime)
	ROLL_BACK(m_heroWarpRecovery)
	ROLL_BACK(m_heroWarpStart)
	ROLL_BACK(m_heroWarpDestination)

	ROLL_BACK(m_stilettoParryTime)
	ROLL_BACK(m_stilettoAirTime)
	ROLL_BACK(m_stilettoWallRunTime)
	ROLL_BACK(m_stilettoWallRunNorm)
	ROLL_BACK(m_stilettoWallRunLockTime)
	ROLL_BACK(m_stilettoWallRunLockNorm)
	ROLL_BACK(m_stilettoClingDashTime)
	ROLL_BACK(m_stilettoClingDashDir)
	ROLL_BACK(m_stilettoWallTapTime)
	ROLL_BACK(m_stilettoClingWindup)
	ROLL_BACK(m_stilettoClingWindupAct)
	ROLL_BACK(m_stilettoPunishState)
	ROLL_BACK(m_stilettoPunishTime)
	ROLL_BACK(m_stilettoBackstabSlowTime)
	ROLL_BACK(m_julietOrbDebuffTime)
	ROLL_BACK(m_julietOrbInside)
	ROLL_BACK(m_stilettoSnareInside)
	ROLL_BACK(m_stilettoLungeCharging)
	ROLL_BACK(m_stilettoLungeCharge)
	ROLL_BACK(m_stilettoLungeSeqStrength)
	ROLL_BACK(m_stilettoLungeFlight)
	ROLL_BACK(m_stilettoLungeCooldown)
	ROLL_BACK(m_stilettoLungeLaunch)
	ROLL_BACK(m_stilettoLungeQuickTime)
	ROLL_BACK(m_archMove)
	ROLL_BACK(m_archMoveTime)
	ROLL_BACK(m_archMoveYaw)
	ROLL_BACK(m_archGrabHits)
	ROLL_BACK(m_archMeleeHits)
	ROLL_BACK(m_archBackHits)
	ROLL_BACK(m_archRecentHit)
	ROLL_BACK(m_archNeedRelease)
	ROLL_BACK(m_archGrabWindow)
	ROLL_BACK(m_grabInfo)
	ROLL_BACK(m_grabBeatLeft)
	ROLL_BACK(m_doomInfo)
	ROLL_BACK(m_archSlam)
	ROLL_BACK(m_stilettoPrevButtons)
	ROLL_BACK(m_stilettoDoubleJumpCharges)
	ROLL_BACK(m_julietChargeLevel)
	ROLL_BACK(m_julietStoredCharge)
	ROLL_BACK(m_julietReloadSequence)
	ROLL_BACK(m_julietOrbsOut)
	ROLL_BACK(m_julietCharging)
	ROLL_BACK(m_julietDashRecovery)
	ROLL_BACK(m_julietMoveLatch)

	/* make sure to relink these */
	ROLL_BACK(vehicle_entnum)
	ROLL_BACK(activeweapon)
	ROLL_BACK(m_itemList)

	for (ncItem items = __NULL__; (items = (ncItem)findfloat(items, ::_isItem, true));) {
		if (!wasfreed(items) && items.PredictPostFrame) {
			items.PredictPostFrame();
		}
	}

	if (vehicle) {
		ncVehicle veh = (ncVehicle)vehicle;
		veh.PredictPostFrame();
	}

	for (int i = 0i; i < MAX_AMMO_TYPES; i++) {
		m_ammoTypes[i] = m_ammoTypes_net[i];
	}

	if (activeweapon != 0) {
		m_activeWeapon = (ncWeapon)findentity(world, ::entnum, activeweapon);
	} else {
		m_activeWeapon = __NULL__;
	}

	if (vehicle_entnum != 0) {
		vehicle = findentity(world, ::entnum, vehicle_entnum);
	} else {
		vehicle = __NULL__;
	}

	if (m_itemStart != 0) {
		m_itemList = (ncItem)findentity(world, ::entnum, m_itemStart);
	} else {
		m_itemList = __NULL__;
	}
}
#else
void
ncPlayer::ServerInputFrame(void)
{
	/* wait a few seconds, as we may not have been spawned yet */
	if (is.Bot(this)) {
		((ncBot)this).RunAI();
	}

	Physics_Run();
}

void
ncPlayer::Save(float handle)
{
	super::Save(handle);

	SaveBool(handle, "_isPlayer", _isPlayer);
	SaveEntity(handle, "last_used", last_used);
	SaveEntity(handle, "m_holdingEntity", m_holdingEntity);
	SaveEntity(handle, "m_pmoveVars", m_pmoveVars);
	SaveEntity(handle, "vehicle", vehicle);
	SaveFloat(handle, "activeweapon", activeweapon);
	SaveFloat(handle, "colormap", colormap);
	SaveFloat(handle, "friction", friction);
	SaveFloat(handle, "gflags", gflags);
	SaveFloat(handle, "gravity", gravity);
	SaveFloat(handle, "health", health);
	SaveFloat(handle, "m_timeSinceJump", m_timeSinceJump);
	SaveFloat(handle, "m_timeUntilNextPainSFX", m_timeUntilNextPainSFX);
	SaveFloat(handle, "m_timeUnderwater", m_timeUnderwater);
	SaveFloat(handle, "m_weaponCookingTime", m_weaponCookingTime);
	SaveFloat(handle, "pb_angle_delta", pb_angle_delta);
	SaveFloat(handle, "pb_player_delta", pb_player_delta);
	SaveFloat(handle, "m_timeUntilNextFootstep", m_timeUntilNextFootstep);
	SaveFloat(handle, "m_timeSinceTeleport", m_timeSinceTeleport);
	SaveFloat(handle, "viewzoom", viewzoom);
	SaveFloat(handle, "sndindex_idle", sndindex_idle);
	SaveFloat(handle, "m_timeUntilNextAttack", m_timeUntilNextAttack);
	SaveFloat(handle, "m_timeUntilNextIdle", m_timeUntilNextIdle);
	SaveFloat(handle, "m_timeUntilReloaded", m_timeUntilReloaded);
	SaveFloat(handle, "m_heroMeleeHolster", m_heroMeleeHolster);
	SaveFloat(handle, "m_heroMeleeCooldown", m_heroMeleeCooldown);
	SaveFloat(handle, "m_vagrantKnifeAway", m_vagrantKnifeAway);
	SaveFloat(handle, "m_meleeClashLock", m_meleeClashLock);
	SaveFloat(handle, "m_weaponAnimTime", m_weaponAnimTime);
	SaveInt(handle, "m_friendlyFireDamageDealt", m_friendlyFireDamageDealt);
	SaveInt(handle, "m_underwaterDamageDealt", m_underwaterDamageDealt);
	SaveInt(handle, "step", step);
	SaveInt(handle, "voted", voted);
	SaveInt(handle, "m_weaponAnimSequence", m_weaponAnimSequence);
	SaveVector(handle, "m_pmoveBaseVelocity", m_pmoveBaseVelocity);
	SaveVector(handle, "m_pmoveHookVelocity", m_pmoveHookVelocity);
	SaveVector(handle, "pb_last_angles", pb_last_angles);
	SaveVector(handle, "m_punchAngle", m_punchAngle);
	SaveVector(handle, "m_punchVelocity", m_punchVelocity);
	SaveVector(handle, "v_angle", v_angle);
	SaveVector(handle, "view_ofs", view_ofs);
	SaveInt(handle, "m_stilettoGrappleCharges", m_stilettoGrappleCharges);
	SaveFloat(handle, "m_stilettoGrappleChargeTimer0", m_stilettoGrappleChargeTimers[0]);
	SaveFloat(handle, "m_stilettoGrappleChargeTimer1", m_stilettoGrappleChargeTimers[1]);
	SaveFloat(handle, "m_stilettoGrappleChargeTimer2", m_stilettoGrappleChargeTimers[2]);
	SaveInt(handle, "m_stilettoGrappleUsedInMidair", m_stilettoGrappleUsedInMidair);
	SaveVector(handle, "m_stilettoWallNorm", m_stilettoWallNorm);
	SaveFloat(handle, "m_stilettoWallJumpCooldown", m_stilettoWallJumpCooldown);
	SaveFloat(handle, "m_limbDisarmTime", m_limbDisarmTime);
	SaveFloat(handle, "m_archEscapeLock", m_archEscapeLock);
	SaveFloat(handle, "m_limbSlowTime", m_limbSlowTime);
	SaveFloat(handle, "m_limbSlowTotal", m_limbSlowTotal);
	SaveFloat(handle, "m_stilettoAirDodgeCharges", m_stilettoAirDodgeCharges);
	SaveFloat(handle, "m_stilettoAirStallCharges", m_stilettoAirStallCharges);
	SaveFloat(handle, "m_stilettoAirStallTime", m_stilettoAirStallTime);
	SaveVector(handle, "m_stilettoDashAddVel", m_stilettoDashAddVel);
	SaveInt(handle, "m_stilettoEchoSequence", m_stilettoEchoSequence);
	SaveInt(handle, "m_stilettoEchoKind", m_stilettoEchoKind);
	SaveFloat(handle, "m_stilettoParryTime", m_stilettoParryTime);
	SaveFloat(handle, "m_stilettoAirTime", m_stilettoAirTime);
	SaveInt(handle, "m_stilettoPunishState", m_stilettoPunishState);
	SaveFloat(handle, "m_stilettoPunishTime", m_stilettoPunishTime);
	SaveFloat(handle, "m_stilettoBackstabSlowTime", m_stilettoBackstabSlowTime);
	SaveFloat(handle, "m_julietOrbDebuffTime", m_julietOrbDebuffTime);
	SaveFloat(handle, "m_julietOrbInside", m_julietOrbInside);
	SaveFloat(handle, "m_stilettoSnareInside", m_stilettoSnareInside);
	SaveInt(handle, "m_stilettoLungeCharging", m_stilettoLungeCharging);
	SaveFloat(handle, "m_stilettoLungeCharge", m_stilettoLungeCharge);
	SaveFloat(handle, "m_stilettoLungeSeqStrength", m_stilettoLungeSeqStrength);
	SaveInt(handle, "m_stilettoLungeFlight", m_stilettoLungeFlight);
	SaveFloat(handle, "m_stilettoLungeCooldown", m_stilettoLungeCooldown);
	SaveInt(handle, "m_stilettoLungeLaunch", m_stilettoLungeLaunch);
	SaveFloat(handle, "m_stilettoLungeQuickTime", m_stilettoLungeQuickTime);
	SaveInt(handle, "m_archSlam", m_archSlam);
	SaveInt(handle, "m_archInstallMode", m_archInstallMode);
	SaveInt(handle, "m_archInstall", m_archInstall);
	SaveInt(handle, "m_stilettoPrevButtons", m_stilettoPrevButtons);
	SaveFloat(handle, "m_stilettoDoubleJumpCharges", m_stilettoDoubleJumpCharges);
	SaveFloat(handle, "m_julietChargeLevel", m_julietChargeLevel);
	SaveFloat(handle, "m_julietStoredCharge", m_julietStoredCharge);
	SaveInt(handle, "m_julietReloadSequence", m_julietReloadSequence);
	SaveInt(handle, "m_julietCharging", m_julietCharging);
	SaveFloat(handle, "m_julietDashRecovery", m_julietDashRecovery);
	SaveInt(handle, "m_julietMoveLatch", m_julietMoveLatch);
}

void
ncPlayer::Restore(string keyName, string setValue)
{
	switch (keyName) {
	case "_isPlayer":
		_isPlayer = ReadBool(setValue);
		break;
	case "last_used":
		last_used = ReadEntity(setValue);
		break;
	case "m_holdingEntity":
		m_holdingEntity = ReadEntity(setValue);
		break;
	case "m_pmoveVars":
		m_pmoveVars = (ncPMoveVars)ReadEntity(setValue);
		break;
	case "vehicle":
		vehicle = ReadEntity(setValue);
		break;
	case "activeweapon":
		activeweapon = ReadFloat(setValue);
		break;
	case "colormap":
		colormap = ReadFloat(setValue);
		break;
	case "friction":
		friction = ReadFloat(setValue);
		break;
	case "gflags":
		gflags = ReadFloat(setValue);
		break;
	case "gravity":
		gravity = ReadFloat(setValue);
		break;
	case "health":
		health = ReadFloat(setValue);
		break;
	case "m_timeSinceJump":
		m_timeSinceJump = ReadFloat(setValue);
		break;
	case "m_timeUntilNextPainSFX":
		m_timeUntilNextPainSFX = ReadFloat(setValue);
		break;
	case "m_timeUnderwater":
		m_timeUnderwater = ReadFloat(setValue);
		break;
	case "m_weaponCookingTime":
		m_weaponCookingTime = ReadFloat(setValue);
		break;
	case "pb_angle_delta":
		pb_angle_delta = ReadFloat(setValue);
		break;
	case "pb_player_delta":
		pb_player_delta = ReadFloat(setValue);
		break;
	case "m_timeUntilNextFootstep":
		m_timeUntilNextFootstep = ReadFloat(setValue);
		break;
	case "m_timeSinceTeleport":
		m_timeSinceTeleport = ReadFloat(setValue);
		break;
	case "viewzoom":
		viewzoom = ReadFloat(setValue);
		break;
	case "sndindex_idle":
		sndindex_idle = ReadFloat(setValue);
		break;
	case "m_timeUntilNextAttack":
		m_timeUntilNextAttack = ReadFloat(setValue);
		break;
	case "m_timeUntilNextIdle":
		m_timeUntilNextIdle = ReadFloat(setValue);
		break;
	case "m_timeUntilReloaded":
		m_timeUntilReloaded = ReadFloat(setValue);
		break;
	case "m_heroMeleeCooldown":
		m_heroMeleeCooldown = ReadFloat(setValue);
		break;
	case "m_vagrantKnifeAway":
		m_vagrantKnifeAway = ReadFloat(setValue);
		break;
	case "m_meleeClashLock":
		m_meleeClashLock = ReadFloat(setValue);
		break;
	case "m_heroMeleeHolster":
		m_heroMeleeHolster = ReadFloat(setValue);
		break;
	case "m_weaponAnimTime":
		m_weaponAnimTime = ReadFloat(setValue);
		break;
	case "m_friendlyFireDamageDealt":
		m_friendlyFireDamageDealt = ReadInt(setValue);
		break;
	case "m_underwaterDamageDealt":
		m_underwaterDamageDealt = ReadInt(setValue);
		break;
	case "step":
		step = ReadInt(setValue);
		break;
	case "voted":
		voted = ReadInt(setValue);
		break;
	case "m_weaponAnimSequence":
		m_weaponAnimSequence = ReadInt(setValue);
		break;
	case "m_pmoveBaseVelocity":
		m_pmoveBaseVelocity = ReadVector(setValue);
		break;
	case "m_pmoveHookVelocity":
		m_pmoveHookVelocity = ReadVector(setValue);
		break;
	case "pb_last_angles":
		pb_last_angles = ReadVector(setValue);
		break;
	case "m_punchAngle":
		m_punchAngle = ReadVector(setValue);
		break;
	case "m_punchVelocity":
		m_punchVelocity = ReadVector(setValue);
		break;
	case "v_angle":
		v_angle = ReadVector(setValue);
		break;
	case "view_ofs":
		view_ofs = ReadVector(setValue);
		break;
	case "m_stilettoGrappleCharges":
		m_stilettoGrappleCharges = ReadInt(setValue);
		break;
	case "m_stilettoGrappleChargeTimer0":
		m_stilettoGrappleChargeTimers[0] = ReadFloat(setValue);
		break;
	case "m_stilettoGrappleChargeTimer1":
		m_stilettoGrappleChargeTimers[1] = ReadFloat(setValue);
		break;
	case "m_stilettoGrappleChargeTimer2":
		m_stilettoGrappleChargeTimers[2] = ReadFloat(setValue);
		break;
	case "m_stilettoGrappleUsedInMidair":
		m_stilettoGrappleUsedInMidair = ReadInt(setValue);
		break;
	case "m_stilettoWallNorm":
		m_stilettoWallNorm = ReadVector(setValue);
		break;
	case "m_stilettoWallJumpCooldown":
		m_stilettoWallJumpCooldown = ReadFloat(setValue);
		break;
	case "m_limbDisarmTime":
		m_limbDisarmTime = ReadFloat(setValue);
		break;
	case "m_archEscapeLock":
		m_archEscapeLock = ReadFloat(setValue);
		break;
	case "m_limbSlowTime":
		m_limbSlowTime = ReadFloat(setValue);
		break;
	case "m_limbSlowTotal":
		m_limbSlowTotal = ReadFloat(setValue);
		break;
	case "m_stilettoAirDodgeCharges":
		m_stilettoAirDodgeCharges = ReadFloat(setValue);
		break;
	case "m_stilettoAirStallCharges":
		m_stilettoAirStallCharges = ReadFloat(setValue);
		break;
	case "m_stilettoAirStallTime":
		m_stilettoAirStallTime = ReadFloat(setValue);
		break;
	case "m_stilettoEchoSequence":
		m_stilettoEchoSequence = ReadInt(setValue);
		break;
	case "m_stilettoEchoKind":
		m_stilettoEchoKind = ReadInt(setValue);
		break;
	case "m_stilettoDashAddVel":
		m_stilettoDashAddVel = ReadVector(setValue);
		break;
	case "m_stilettoParryTime":
		m_stilettoParryTime = ReadFloat(setValue);
		break;
	case "m_stilettoAirTime":
		m_stilettoAirTime = ReadFloat(setValue);
		break;
	case "m_stilettoPunishState":
		m_stilettoPunishState = ReadInt(setValue);
		break;
	case "m_julietOrbInside":
		m_julietOrbInside = ReadFloat(setValue);
		break;
	case "m_stilettoSnareInside":
		m_stilettoSnareInside = ReadFloat(setValue);
		break;
	case "m_julietOrbDebuffTime":
		m_julietOrbDebuffTime = ReadFloat(setValue);
		break;
	case "m_stilettoBackstabSlowTime":
		m_stilettoBackstabSlowTime = ReadFloat(setValue);
		break;
	case "m_stilettoPunishTime":
		m_stilettoPunishTime = ReadFloat(setValue);
		break;
	case "m_stilettoLungeCharging":
		m_stilettoLungeCharging = ReadInt(setValue);
		break;
	case "m_stilettoLungeCharge":
		m_stilettoLungeCharge = ReadFloat(setValue);
		break;
	case "m_stilettoLungeSeqStrength":
		m_stilettoLungeSeqStrength = ReadFloat(setValue);
		break;
	case "m_stilettoLungeFlight":
		m_stilettoLungeFlight = ReadInt(setValue);
		break;
	case "m_stilettoLungeCooldown":
		m_stilettoLungeCooldown = ReadFloat(setValue);
		break;
	case "m_stilettoLungeLaunch":
		m_stilettoLungeLaunch = ReadInt(setValue);
		break;
	case "m_stilettoLungeQuickTime":
		m_stilettoLungeQuickTime = ReadFloat(setValue);
		break;
	case "m_archSlam":
		m_archSlam = ReadInt(setValue);
		break;
	case "m_archInstallMode":
		m_archInstallMode = ReadInt(setValue);
		break;
	case "m_archInstall":
		m_archInstall = ReadInt(setValue);
		break;
	case "m_stilettoPrevButtons":
		m_stilettoPrevButtons = ReadInt(setValue);
		break;
	case "m_stilettoDoubleJumpCharges":
		m_stilettoDoubleJumpCharges = ReadFloat(setValue);
		break;
	case "m_julietChargeLevel":
		m_julietChargeLevel = ReadFloat(setValue);
		break;
	case "m_julietStoredCharge":
		m_julietStoredCharge = ReadFloat(setValue);
		break;
	case "m_julietReloadSequence":
		m_julietReloadSequence = ReadInt(setValue);
		break;
	case "m_julietCharging":
		m_julietCharging = ReadInt(setValue);
		break;
	case "m_julietDashRecovery":
		m_julietDashRecovery = ReadFloat(setValue);
		break;
	case "m_julietMoveLatch":
		m_julietMoveLatch = ReadInt(setValue);
		break;
	default:
		super::Restore(keyName, setValue);
	}
}

/*
=================
ncPlayer::Respawn

it'd be pretty unfortunate if 'sv respawn_ents' or something called this
=================
*/
void
ncPlayer::Respawn(void)
{
	/* make sure nothing happens here */
	SendFlags |= UPDATE_ALL;
	MakePlayer();
	ReloadCachedAttributes();
}

void
ncPlayer::Input(entity eAct, string strInput, string strData)
{
	switch (strInput) {
	case "Incapacitate":
		/* Rules call this inside PlayerDeath, before normal death teardown. */
		HeroActions_Reset(this);
#ifdef SERVER
		HeroActions_FillEXOnDeath(this);
#endif
		Grapple_BreakFromHit(this);
		Juliet_ChargeReset(this);
		Extinguish();
		AddVFlags(VFL_INCAPACITATED);
		SetHealth(0);
		SetVelocity(g_vec_null);
		SetMovetype(MOVETYPE_NONE);
		MakeInvulnerable();
		/* The client adds an ice-white guard-style tint and thick silhouette. */
		SetRenderMode(RM_NORMAL);
		SetRenderColor([255, 255, 255]);
		SetRenderAmt(255);
		SetRenderFX(RFX_NORMAL);
		nextthink = 0;
		StopSound(CHAN_WEAPON, true);
		userinfo.SetInteger(this, "*ft_frozen", 1);
		SendFlags = UPDATE_ALL;
		break;
	case "Revive":
		if (HasVFlags(VFL_INCAPACITATED)) {
			MakePlayer();
			/* Same position, hero and inventory. A brief grace window prevents
			 * a shot already in flight from immediately undoing the rescue. */
			m_stilettoInvulnEnd = time + 1.0f;
		}
		break;
	case "Kill":
		ncDict damageDecl = spawn(ncDict);
		damageDecl.AddKey("damage", itos(1000));
		damageDecl.AddKey("noGod", "1");
		damageDecl.AddKey("noArmor", "1");
		Damage(eAct, eAct, damageDecl, 1.0, g_vec_null, GetOrigin());
		remove(damageDecl);
		break;
	case "Message":
		env_message_single(this, strData);
		break;
	case "Spectate":
		MakeTempSpectator();
		break;
	default:
		super::Input(eAct, strInput, strData);
	}
}

/*
=================
ncPlayer::MakeTempSpectator

This is what dead players in round matches become, or when we spawn
for the first time before selecting a loadout or something.
=================
 */
void
ncPlayer::MakeTempSpectator(void)
{
	RemoveVFlags(VFL_INCAPACITATED);
	userinfo.SetString(this, "*ft_frozen", "");
	userinfo.SetString(this, "*ft_thaw", "");
#ifdef SERVER
	if (autocvar_g_weaponDebug) {
		printf("SVVMDBG MakeTempSpectator class=%S hp=%g active=%g inventory=%g\n",
			classname, health, m_activeWeapon ? num_for_edict(m_activeWeapon) : 0,
			m_itemList ? num_for_edict(m_itemList) : 0);
	}
#endif
	flags = FL_CLIENT;
	SetModelindex(0);
	SetSolid(SOLID_NOT);
	SetMovetype(MOVETYPE_NOCLIP);
	MakeInvulnerable();
	AddVFlags(VFL_FAKESPEC);
	max_health = health = 0;
	armor = 0;

	/* The active weapon is part of m_itemList. Tear the inventory down through
	 * its normal unlink/removal path instead of destroying the active weapon
	 * and then destroying the same entity again through the list head. */
	RemoveAllItems(false);
	m_activeWeapon = __NULL__;
	m_firstWeapon = __NULL__;
	m_itemList = __NULL__;
	HeroActions_Reset(this);

	/* Dying mid-air in a tool punish or Guard Break left its forced fall
	 * running, and a spectator never lands to end it. */
#ifdef SERVER
	Stiletto_Combat_Respawn(this);
#endif
	Stiletto_WallMoves_Clear(this);
	m_archSlam = ARCH_SLAM_NONE;
	m_stilettoAirStallTime = 0.0f;
	m_stilettoDashAddVel = g_vec_null;
	m_pmoveHookVelocity = g_vec_null;
	velocity = g_vec_null;

	effects = 0;
	alpha = 0.0f;
	scale = 1.0f;

	userinfo.SetBool(this, "*spectator", false);
	userinfo.SetBool(this, "*dead", false);
}

void
ncPlayer::Pain(entity inflictor, entity attacker, int damagePoints, vector dir, vector absImpactPos, int hitBody)
{
#ifdef SERVER
	/* TF2 DamageEffect + PainSound: flesh impact then grunt.
	 * Play by literal name â€” Actor snd_* fields stay empty when
	 * ReloadCachedAttributes ran before the hero def was live. */
	if (m_heroGuardState) {
		StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);
	} else {
		StartSoundDef("Player.FleshImpact", CHAN_AUTO, true);
		StartSoundDef("Player.Pain", CHAN_VOICE, true);
	}

	/* fixed intense view punch for melee-weight hits â€” snaps the head
	 * back then springs to neutral via the pmove spring system. */
	m_punchAngle[0] = -7;
	m_punchAngle[1] = 0;
	m_punchAngle[2] = 1.5;
	m_punchVelocity[0] = 20;
	m_punchVelocity[2] = -3;

	/* The arena boss has no post-hit immunity or immunity flash. An active
	 * Install owns the render look (arch_install.qc), so leave it alone. */
	if (GetDefFloat("stiletto_arch_boss")) {
		if (m_archInstall == ARCH_INSTALL_NONE) {
			ClearInvulnFlash();
		}
		return;
	}

	/* Keep the model translucent for the entire invulnerability window so
	 * other players can see the target is briefly immune.  RFX_FASTPULSE
	 * overwrites alpha from a sine wave every client frame, which made the
	 * player stay mostly opaque and only visibly pulse near the end. */
	SetRenderMode(RM_COLOR);
	SetRenderAmt(128);
	SetRenderFX(RFX_NORMAL);
	nextthink = (m_stilettoInvulnEnd > time) ? m_stilettoInvulnEnd : time + STILETTO_IFRAME_TIME;
	think = ncPlayer::ClearInvulnFlash;
#endif
}

/** Restore normal rendering after the invulnerability window expires. */
void
ncPlayer::ClearInvulnFlash(void)
{
	SetRenderMode(RM_NORMAL);
	SetRenderAmt(255);
	SetRenderFX(RFX_NORMAL);
	nextthink = 0;
}

void
ncPlayer::Death(entity inflictor, entity attacker, int damagePoints, vector dir, vector absImpactPos, int hitBody)
{
#ifdef SERVER
	HeroActions_FillEXOnDeath(this);
	/* A dying boss drops whoever it was carrying, and any Install. */
	ArchSlam_Release(this);
	ArchInstall_Clear(this);
	HeroActions_WarpknifeClear(this);
	/* Lethal hits skip Pain(), so play the flesh impact here too. */
	StartSoundDef("Player.FleshImpact", CHAN_AUTO, true);
	/* Read the current hero def; cached Actor sounds can predate hero selection. */
	string deathSound = GetDefString("snd_death");
	if (STRING_SET(deathSound)) {
		StartSoundDef(deathSound, CHAN_VOICE, true);
	}
#endif
	bool gibbed = false;

	/* either gib, or keep the model for a death animation */
	if (GetHealth()< -50) {
		float gibStrength = damagePoints * 2.0f;
		BreakModel_Entity(this, dir, gibStrength);
		SetHealth(0);
		gibbed = true;
	}

	RemoveAllItems(false);
	health = max_health = 0;
	armor = 0;
	effects = 0;
	alpha = 1.0f;
	SetRenderMode(RM_NORMAL);
	SetRenderAmt(255);
	SetRenderFX(RFX_NORMAL);
	if (gibbed) {
		SetModelindex(0);
	} else {
		/* Start death oneshot immediately so remotes see it this frame. */
		if (m_actDeath == ACTIVITY_NOTFOUND) {
			RefreshPlayerAnimations();
		}
		if (m_actDeath != ACTIVITY_NOTFOUND) {
			anim_bottom = m_actDeath;
			anim_top = m_actDeath;
			anim_bottom_time = 0;
			anim_top_time = 0;
			SendFlags |= (PLAYER_BOTTOMFRAME | PLAYER_TOPFRAME | PLAYER_MODELINDEX);
		}
	}
	SetMovetype(MOVETYPE_NONE);
	SetSolid(SOLID_NOT);
	MakeInvulnerable();
	viewzoom = 1.0;
	sndindex_idle = 0;
	view_ofs = [0,0,0];
	vehicle = __NULL__;
	SetVelocity([0,0,0]);
	SetGravity(1.0f);
	customphysics = Empty;
	setsize(this, [0,0,0], [0,0,0]);

	userinfo.SetFloat(this, "*deaths", deaths);
	userinfo.SetBool(this, "*spectator", false);
	userinfo.SetBool(this, "*dead", false);
	m_timeOfDeath = time;
	Juliet_ChargeReset(this);
}

#ifdef SERVER
/* The player model choice (the "model" user info key, which the menus set
   from cg_heroModel).

   Heroes own their look, so the choice only replaces a hero model that is
   one of the shared GoldSrc stand-ins below: those share one skeleton and
   animation set, so any of them can stand in for another. A hero with its
   own model (an IQM, the Archstiletto) keeps it. */
static string g_playerModelChoices[4] = { "alice2", "jennifer2", "natasha2", "yuri2" };

static bool
Player_IsStandInModel(string modelName)
{
	for (int i = 0i; i < 4i; i++) {
		if (modelName == sprintf("models/player/%s/%s.mdl", g_playerModelChoices[i], g_playerModelChoices[i])) {
			return (true);
		}
	}

	return (false);
}

void
Player_ApplyChosenModel(ncPlayer pl)
{
	string chosen = infokey(pl, "model");
	string chosenPath;

	if (!STRING_SET(chosen) || Player_IsStandInModel(pl.model) == false)
		return;

	chosenPath = sprintf("models/player/%s/%s.mdl", chosen, chosen);

	if (chosenPath == pl.model || Player_IsStandInModel(chosenPath) == false)
		return;

	pl.SetModel(chosenPath);
}
#endif

void
ncPlayer::MakePlayer(void)
{
#ifdef SERVER
	HeroActions_WarpknifeClear(this);
	m_heroWarpNextTime = m_heroWarpReloadEnd = 0;
#endif
	RemoveVFlags(VFL_INCAPACITATED);
	userinfo.SetString(this, "*ft_frozen", "");
	userinfo.SetString(this, "*ft_thaw", "");
	SetRenderColor([255, 255, 255]);
	AddFlags(FL_CLIENT);
	RemoveVFlags(VFL_FAKESPEC);
	Unspectate();

	if (health <= 0) {
		max_health = GetSpawnFloat("max_health");
		if (max_health <= 0) max_health = 100;
		health = max_health;
		armor = 0;
	}

	effects = 0;
	alpha = 1.0f;
	SetRenderMode(RM_NORMAL);
	SetRenderAmt(255);
	SetRenderFX(RFX_NORMAL);
	SetSolid(SOLID_SLIDEBOX);
	SetMovetype(MOVETYPE_WALK);
	MakeVulnerable();
	SetSize(VEC_HULL_MIN, VEC_HULL_MAX);
	ClearVelocity();
	viewzoom = 1.0;
	sndindex_idle = 0;
	vehicle = __NULL__;
	SetGravity(1.0f);
	SendFlags = UPDATE_ALL;
	customphysics = Empty;
#ifdef SERVER
	/* the player's chosen model, where the hero allows it */
	Player_ApplyChosenModel(this);
#endif
	/* Per-hero visual size (e.g. Smash IQM vs Quake hull). Missing key → 0. */
	float modelScale = GetSpawnFloat("modelscale");
	if (modelScale <= 0)
		modelScale = 1.0f;
	/* Pmove owns the collision hull independently of visual model size. */
	scale = modelScale;
	/* Hull must come from pmove vars â€” calling GetStanding* with a null
	 * m_pmoveVars links a zero clip box. Remotes then walk through us while
	 * we still collide with them (our traces use field mins; theirs hit our
	 * linked size). */
	if (!m_pmoveVars) {
		_UpdatePMoveVars();
	}
	Physics_SetViewParms();
	setsize(this, m_pmoveVars.GetStandingMins(), m_pmoveVars.GetStandingMaxs());

	/* Resolve act_* â†’ sequence indices now that modelindex is valid. Must run
	 * for ANIMATIONMODEL_SKELETAL too (CSO alice2-family + IQM); skipping left
	 * m_actWalk/etc at 0 so gait always picked sequence 0 (idle). */
	RefreshPlayerAnimations();

	userinfo.SetFloat(this, "*deaths", deaths);
	userinfo.SetBool(this, "*spectator", false);
	userinfo.SetBool(this, "*dead", false);

#ifdef SERVER
	/* Hero selection happens after worldspawn's entityDef precache pass. */
	string deathSound = GetDefString("snd_death");
	if (STRING_SET(deathSound)) {
		precache.Sound(deathSound);
	}
	/* reset combat-reaction state and read the Arch flag from the hero def */
	Stiletto_Combat_Respawn(this);
	HeroActions_InitResources(this);
	ArchInstall_Respawn(this);
	HeroActions_EnsureMeleeWeapon(this);
	Juliet_ChargeReset(this);
#endif
}

void
ncPlayer::MakeSpectator(void)
{
	ClientKill();
	MakeTempSpectator();
	SetTeam(TEAM_SPECTATOR);
}

void
ncPlayer::EvaluateEntity(void)
{
	pvsflags = !HasVFlags(VFL_FAKESPEC) ? 0 : PVSF_IGNOREPVS;

	/* mirror live values into the engine-native HUD stat slots (clientstat,
	 * registered in init()). These are sent per-client by the engine. */
	if (m_activeWeapon && m_activeWeapon._isWeapon && m_activeWeapon.GetClipSize() > 0i) {
		hudStatClip = m_activeWeapon.GetClip();
	} else {
		hudStatClip = -1i;
	}
	if (hudReloadWeapon && hudReloadWeapon == m_activeWeapon) {
		hudStatReload = max(0, hudReloadEnd - time);
	} else {
		hudStatReload = 0;
	}
	hudStatCharges = m_stilettoGrappleCharges;
	hudStatMaxHealth = max_health;
	/* Use the same cooldown gates as the signature tool actions. */
	hudStatAbilityCooldown = 0;
	string hudTool = GetDefString("hero_tool");
	if (hudTool == "juliet") {
		hudStatClip = Juliet_ChargePercent(m_julietChargeLevel);
		hudStatCharges = Juliet_StoredStage(m_julietStoredCharge);
	} else if (hudTool == "warpknife") {
		float warpReady = m_heroWarpNextTime;
		if (!m_heroWarpKnife || wasfreed(m_heroWarpKnife)
			|| ((ncProjectile)m_heroWarpKnife).removed) {
			warpReady = max(warpReady, m_heroWarpReloadEnd);
		}
		hudStatAbilityCooldown = max(0, warpReady - time);
	} else if (hudTool == "lunge") {
		hudStatAbilityCooldown = max(0, m_stilettoLungeCooldown);
	}

	if (autocvar_g_weaponDebug && m_activeWeapon != m_activeWeapon_net) {
		printf("SVVMDBG publish weapon old=%g new=%g class=%S hp=%g fake=%g\n",
			m_activeWeapon_net ? num_for_edict(m_activeWeapon_net) : 0,
			m_activeWeapon ? num_for_edict(m_activeWeapon) : 0,
			classname, health, IsFakeSpectator());
	}

	EVALUATE_FIELD(entityDefID, PLAYER_MODELINDEX)
	EVALUATE_FIELD(modelindex, PLAYER_MODELINDEX)
	EVALUATE_FIELD(vw_index, PLAYER_MODELINDEX)
	EVALUATE_FIELD(colormap, PLAYER_MODELINDEX)
	EVALUATE_FIELD(m_renderMode, PLAYER_MODELINDEX)
	EVALUATE_FIELD(m_renderFX, PLAYER_MODELINDEX)
	EVALUATE_VECTOR(m_renderColor, 0, PLAYER_MODELINDEX)
	EVALUATE_VECTOR(m_renderColor, 1, PLAYER_MODELINDEX)
	EVALUATE_VECTOR(m_renderColor, 2, PLAYER_MODELINDEX)
	EVALUATE_FIELD(m_renderAmount, PLAYER_MODELINDEX)
	EVALUATE_FIELD(m_itemList, PLAYER_ITEMS)
	EVALUATE_FIELD(m_activeWeapon, PLAYER_WEAPON)
	EVALUATE_VECTOR(origin, 0, PLAYER_ORIGIN)
	EVALUATE_VECTOR(origin, 1, PLAYER_ORIGIN)
	EVALUATE_VECTOR(origin, 2, PLAYER_ORIGIN)
	EVALUATE_VECTOR(v_angle, 0, PLAYER_ANGLES)
	EVALUATE_VECTOR(v_angle, 1, PLAYER_ANGLES)
	EVALUATE_VECTOR(v_angle, 2, PLAYER_ANGLES)
	EVALUATE_VECTOR(angles, 0, PLAYER_ANGLES)
	EVALUATE_VECTOR(angles, 1, PLAYER_ANGLES)
	EVALUATE_VECTOR(angles, 2, PLAYER_ANGLES)
	EVALUATE_VECTOR(velocity, 0, PLAYER_VELOCITY)
	EVALUATE_VECTOR(velocity, 1, PLAYER_VELOCITY)
	EVALUATE_VECTOR(velocity, 2, PLAYER_VELOCITY)
	EVALUATE_VECTOR(m_pmoveBaseVelocity, 0, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_pmoveBaseVelocity, 1, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_pmoveBaseVelocity, 2, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_pmoveHookVelocity, 0, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_pmoveHookVelocity, 1, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_pmoveHookVelocity, 2, PLAYER_PUNCHANGLE)
	EVALUATE_FIELD(effects, PLAYER_FLAGS)
	EVALUATE_FIELD(flags, PLAYER_FLAGS)
	EVALUATE_FIELD(m_nuclideFlags, PLAYER_FLAGS)
	EVALUATE_FIELD(gflags, PLAYER_FLAGS)
	EVALUATE_FIELD(gravity, PLAYER_FLAGS)
	EVALUATE_FIELD(friction, PLAYER_FLAGS)
	EVALUATE_FIELD(m_timeSinceJump, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_timeSinceTeleport, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_weaponAnimSequence, PLAYER_WEAPONFRAME)
	EVALUATE_FIELD(health, PLAYER_HEALTH)
	EVALUATE_FIELD(armor, PLAYER_HEALTH)
	EVALUATE_FIELD(mins, 0, PLAYER_SIZE)
	EVALUATE_FIELD(mins, 1, PLAYER_SIZE)
	EVALUATE_FIELD(mins, 2, PLAYER_SIZE)
	EVALUATE_FIELD(maxs, 0, PLAYER_SIZE)
	EVALUATE_FIELD(maxs, 1, PLAYER_SIZE)
	EVALUATE_FIELD(maxs, 2, PLAYER_SIZE)
	EVALUATE_VECTOR(view_ofs, 2, PLAYER_SIZE)
	EVALUATE_FIELD(movetype, PLAYER_MOVETYPE)
	EVALUATE_FIELD(solid, PLAYER_MOVETYPE)
	EVALUATE_VECTOR(m_punchAngle, 0, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_punchAngle, 1, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_punchAngle, 2, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_punchVelocity, 0, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_punchVelocity, 1, PLAYER_PUNCHANGLE)
	EVALUATE_VECTOR(m_punchVelocity, 2, PLAYER_PUNCHANGLE)
	EVALUATE_FIELD(viewzoom, PLAYER_VIEWZOOM)
	EVALUATE_FIELD(sndindex_idle, PLAYER_VIEWZOOM)
	EVALUATE_FIELD(m_timeSinceTeleport, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_currentStamina, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_weaponAnimTime, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_timeUntilNextAttack, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_timeUntilNextIdle, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_timeUntilReloaded, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_heroMeleeHolster, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_heroMeleeCooldown, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_vagrantKnifeAway, PLAYER_TIMINGS)
	EVALUATE_FIELD(m_meleeClashLock, PLAYER_TIMINGS)
	EVALUATE_FIELD(vehicle, PLAYER_VEHICLE)
	EVALUATE_FIELD(m_spectatingEntity, PLAYER_SPECTATE)
	EVALUATE_FIELD(m_spectatingMode, PLAYER_SPECTATE)
	EVALUATE_FIELD(m_spectatingFlags, PLAYER_SPECTATE)
	EVALUATE_FIELD(m_animBackend, PLAYER_TOPFRAME)
	EVALUATE_FIELD(anim_top, PLAYER_TOPFRAME)
	EVALUATE_FIELD(anim_top_time, PLAYER_TOPFRAME)
	EVALUATE_FIELD(anim_top_delay, PLAYER_TOPFRAME)
	EVALUATE_FIELD(anim_bottom, PLAYER_BOTTOMFRAME)
	EVALUATE_FIELD(anim_bottom_time, PLAYER_BOTTOMFRAME)

	EVALUATE_FIELD(m_stilettoGrappleCharges, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallNorm, 0, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallNorm, 1, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallNorm, 2, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoWallJumpCooldown, PLAYER_STILETTO)
	EVALUATE_FIELD(m_limbDisarmTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_archEscapeLock, PLAYER_STILETTO)
	EVALUATE_FIELD(m_limbSlowTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_limbSlowTotal, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoAirDodgeCharges, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoAirStallCharges, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoAirStallTime, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoDashAddVel, 0, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoDashAddVel, 1, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoDashAddVel, 2, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoParryTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoAirTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoWallRunTime, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallRunNorm, 0, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallRunNorm, 1, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallRunNorm, 2, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoWallRunLockTime, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallRunLockNorm, 0, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallRunLockNorm, 1, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoWallRunLockNorm, 2, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoClingDashTime, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoClingDashDir, 0, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoClingDashDir, 1, PLAYER_STILETTO)
	EVALUATE_VECTOR(m_stilettoClingDashDir, 2, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoWallTapTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoClingWindup, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoClingWindupAct, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoPunishState, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_stilettoPunishTime, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_stilettoBackstabSlowTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_julietOrbDebuffTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_julietOrbInside, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoSnareInside, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoLungeCharging, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_stilettoLungeCharge, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_stilettoLungeSeqStrength, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoLungeFlight, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoLungeCooldown, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoLungeLaunch, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoLungeQuickTime, PLAYER_STILETTO)
	EVALUATE_FIELD(m_archMove, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archMoveTime, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archMoveYaw, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archGrabHits, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archMeleeHits, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archBackHits, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archRecentHit, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archNeedRelease, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archGrabWindow, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_grabInfo, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_grabBeatLeft, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_doomInfo, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archSlam, PLAYER_STILETTO)
	EVALUATE_FIELD(m_archInstallMode, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_archInstall, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_stilettoPrevButtons, PLAYER_STILETTO)
	EVALUATE_FIELD(m_stilettoDoubleJumpCharges, PLAYER_STILETTO)
	EVALUATE_FIELD(m_julietChargeLevel, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_julietStoredCharge, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_julietReloadSequence, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_julietOrbsOut, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_julietCharging, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_julietDashRecovery, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_julietMoveLatch, PLAYER_STILETTO)

	EVALUATE_FIELD(m_stilettoEchoSequence, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_stilettoEchoKind, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroWarpTime, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroWarpRecovery, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroWarpStart, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroWarpDestination, PLAYER_HERO_ACTIONS)

	EVALUATE_FIELD(m_heroGuardState, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroWeaponMode, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroGrooveType, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroGuardHP, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroGuardHPMax, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_drive, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_driveMax, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_ex, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_exMax, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroGrooveActionSequence, PLAYER_HERO_ACTIONS)
	EVALUATE_FIELD(m_heroGrooveActionKind, PLAYER_HERO_ACTIONS)

	for (int i = 0i; i < MAX_AMMO_TYPES; i++) {
		EVALUATE_VECTOR(m_ammoTypes, i, PLAYER_AMMOTYPES)
	}
}

float
ncPlayer::SendEntity(entity ePEnt, float flChanged)
{
	/* don't broadcast invisible players */
	if (IsFakeSpectator() && ePEnt != this) {
		return (0);
	}
	if (!GetModelindex() && ePEnt != this) {
		return (0);
	}

	flChanged = OptimiseChangedFlags(ePEnt, flChanged);

	if (ePEnt != this) {
		flChanged &= ~PLAYER_ITEMS;
		flChanged &= ~PLAYER_WEAPON;
		flChanged &= ~PLAYER_PUNCHANGLE;
		flChanged &= ~PLAYER_WEAPONFRAME;
		flChanged &= ~PLAYER_SPECTATE;
		flChanged &= ~PLAYER_AMMOTYPES;
	}

	WriteByte(MSG_ENTITY, ENT_PLAYER);
	WriteFloat(MSG_ENTITY, flChanged);

	SENDENTITY_INT(entityDefID, PLAYER_MODELINDEX)
	SENDENTITY_INT(modelindex, PLAYER_MODELINDEX)
	SENDENTITY_INT(vw_index, PLAYER_MODELINDEX)
	SENDENTITY_BYTE(colormap, PLAYER_MODELINDEX)
	
	if (flChanged & PLAYER_MODELINDEX) {
		userinfo.SetFloat(this, "*mi", modelindex);
	}

	/* crap the render mode updates in here */
	SENDENTITY_BYTE(m_renderMode, PLAYER_MODELINDEX)
	SENDENTITY_BYTE(m_renderFX, PLAYER_MODELINDEX)
	SENDENTITY_BYTE(m_renderColor[0], PLAYER_MODELINDEX)
	SENDENTITY_BYTE(m_renderColor[1], PLAYER_MODELINDEX)
	SENDENTITY_BYTE(m_renderColor[2], PLAYER_MODELINDEX)
	SENDENTITY_BYTE(m_renderAmount, PLAYER_MODELINDEX)

	SENDENTITY_ENTITY(m_itemList, PLAYER_ITEMS)
	SENDENTITY_ENTITY(m_activeWeapon, PLAYER_WEAPON)

	SENDENTITY_COORD(origin[0], PLAYER_ORIGIN)
	SENDENTITY_COORD(origin[1], PLAYER_ORIGIN)
	SENDENTITY_COORD(origin[2], PLAYER_ORIGIN)
	SENDENTITY_ANGLE(v_angle[0], PLAYER_ANGLES)
	SENDENTITY_ANGLE(v_angle[1], PLAYER_ANGLES)
	SENDENTITY_ANGLE(v_angle[2], PLAYER_ANGLES)
	SENDENTITY_ANGLE(angles[0], PLAYER_ANGLES)
	SENDENTITY_ANGLE(angles[1], PLAYER_ANGLES)
	SENDENTITY_ANGLE(angles[2], PLAYER_ANGLES)
	SENDENTITY_COORD(velocity[0], PLAYER_VELOCITY)
	SENDENTITY_COORD(velocity[1], PLAYER_VELOCITY)
	SENDENTITY_COORD(velocity[2], PLAYER_VELOCITY)
	SENDENTITY_COORD(m_pmoveBaseVelocity[0], PLAYER_PUNCHANGLE)
	SENDENTITY_COORD(m_pmoveBaseVelocity[1], PLAYER_PUNCHANGLE)
	SENDENTITY_COORD(m_pmoveBaseVelocity[2], PLAYER_PUNCHANGLE)
	SENDENTITY_COORD(m_pmoveHookVelocity[0], PLAYER_PUNCHANGLE)
	SENDENTITY_COORD(m_pmoveHookVelocity[1], PLAYER_PUNCHANGLE)
	SENDENTITY_COORD(m_pmoveHookVelocity[2], PLAYER_PUNCHANGLE)
	SENDENTITY_FLOAT(effects, PLAYER_FLAGS)
	SENDENTITY_FLOAT(flags, PLAYER_FLAGS)
	SENDENTITY_INT(m_nuclideFlags, PLAYER_FLAGS)
	SENDENTITY_FLOAT(gflags, PLAYER_FLAGS)
	SENDENTITY_FLOAT(gravity, PLAYER_FLAGS)
	SENDENTITY_FLOAT(friction, PLAYER_FLAGS)
	SENDENTITY_FLOAT(m_timeSinceJump, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_timeSinceTeleport, PLAYER_TIMINGS)
	SENDENTITY_BYTE(m_weaponAnimSequence, PLAYER_WEAPONFRAME)
	SENDENTITY_BYTE(health, PLAYER_HEALTH)
	SENDENTITY_BYTE(armor, PLAYER_HEALTH)
	SENDENTITY_COORD(mins[0], PLAYER_SIZE)
	SENDENTITY_COORD(mins[1], PLAYER_SIZE)
	SENDENTITY_COORD(mins[2], PLAYER_SIZE)
	SENDENTITY_COORD(maxs[0], PLAYER_SIZE)
	SENDENTITY_COORD(maxs[1], PLAYER_SIZE)
	SENDENTITY_COORD(maxs[2], PLAYER_SIZE)
	SENDENTITY_BYTE(view_ofs[2], PLAYER_SIZE)
	SENDENTITY_BYTE(movetype, PLAYER_MOVETYPE)
	SENDENTITY_BYTE(solid, PLAYER_MOVETYPE)
	SENDENTITY_FLOAT(m_punchAngle[0], PLAYER_PUNCHANGLE)
	SENDENTITY_FLOAT(m_punchAngle[1], PLAYER_PUNCHANGLE)
	SENDENTITY_FLOAT(m_punchAngle[2], PLAYER_PUNCHANGLE)
	SENDENTITY_FLOAT(m_punchVelocity[0], PLAYER_PUNCHANGLE)
	SENDENTITY_FLOAT(m_punchVelocity[1], PLAYER_PUNCHANGLE)
	SENDENTITY_FLOAT(m_punchVelocity[2], PLAYER_PUNCHANGLE)
	SENDENTITY_FLOAT(viewzoom, PLAYER_VIEWZOOM)
	SENDENTITY_FLOAT(sndindex_idle, PLAYER_VIEWZOOM)
	SENDENTITY_FLOAT(m_timeSinceTeleport, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_currentStamina, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_weaponAnimTime, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_timeUntilNextAttack, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_timeUntilNextIdle, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_timeUntilReloaded, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_heroMeleeHolster, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_heroMeleeCooldown, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_vagrantKnifeAway, PLAYER_TIMINGS)
	SENDENTITY_FLOAT(m_meleeClashLock, PLAYER_TIMINGS)
	SENDENTITY_ENTITY(vehicle, PLAYER_VEHICLE)
	SENDENTITY_BYTE(m_spectatingEntity, PLAYER_SPECTATE)
	SENDENTITY_BYTE(m_spectatingMode, PLAYER_SPECTATE)
	SENDENTITY_BYTE(m_spectatingFlags, PLAYER_SPECTATE)

	SENDENTITY_BYTE(m_animBackend, PLAYER_TOPFRAME)
	SENDENTITY_SHORT(anim_top, PLAYER_TOPFRAME)
	SENDENTITY_FLOAT(anim_top_time, PLAYER_TOPFRAME)
	SENDENTITY_FLOAT(anim_top_delay, PLAYER_TOPFRAME)
	SENDENTITY_SHORT(anim_bottom, PLAYER_BOTTOMFRAME)
	SENDENTITY_FLOAT(anim_bottom_time, PLAYER_BOTTOMFRAME)

	SENDENTITY_INT(m_stilettoGrappleCharges, PLAYER_STILETTO)
	SENDENTITY_COORD(m_stilettoWallNorm[0], PLAYER_STILETTO)
	SENDENTITY_COORD(m_stilettoWallNorm[1], PLAYER_STILETTO)
	SENDENTITY_COORD(m_stilettoWallNorm[2], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallJumpCooldown, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_limbDisarmTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_archEscapeLock, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_limbSlowTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_limbSlowTotal, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoAirDodgeCharges, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoAirStallCharges, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoAirStallTime, PLAYER_STILETTO)
	SENDENTITY_COORD(m_stilettoDashAddVel[0], PLAYER_STILETTO)
	SENDENTITY_COORD(m_stilettoDashAddVel[1], PLAYER_STILETTO)
	SENDENTITY_COORD(m_stilettoDashAddVel[2], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoParryTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoAirTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunNorm[0], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunNorm[1], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunNorm[2], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunLockTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunLockNorm[0], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunLockNorm[1], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallRunLockNorm[2], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoClingDashTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoClingDashDir[0], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoClingDashDir[1], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoClingDashDir[2], PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoWallTapTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoClingWindup, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoClingWindupAct, PLAYER_STILETTO)
	SENDENTITY_INT(m_stilettoPunishState, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_stilettoPunishTime, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_stilettoBackstabSlowTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_julietOrbDebuffTime, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_julietOrbInside, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoSnareInside, PLAYER_STILETTO)
	SENDENTITY_INT(m_stilettoLungeCharging, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_stilettoLungeCharge, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_stilettoLungeSeqStrength, PLAYER_STILETTO)
	SENDENTITY_INT(m_stilettoLungeFlight, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoLungeCooldown, PLAYER_STILETTO)
	SENDENTITY_INT(m_stilettoLungeLaunch, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoLungeQuickTime, PLAYER_STILETTO)
	SENDENTITY_INT(m_archMove, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_archMoveTime, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_archMoveYaw, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_archGrabHits, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_archMeleeHits, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_archBackHits, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_archRecentHit, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_archNeedRelease, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_archGrabWindow, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_grabInfo, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_grabBeatLeft, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_doomInfo, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_archSlam, PLAYER_STILETTO)
	SENDENTITY_INT(m_archInstallMode, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_archInstall, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_stilettoPrevButtons, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_stilettoDoubleJumpCharges, PLAYER_STILETTO)
	SENDENTITY_FLOAT(m_julietChargeLevel, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_julietStoredCharge, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_julietReloadSequence, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_julietOrbsOut, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_julietCharging, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_julietDashRecovery, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_julietMoveLatch, PLAYER_STILETTO)

	SENDENTITY_INT(m_stilettoEchoSequence, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_stilettoEchoKind, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpTime, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpRecovery, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpStart[0], PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpStart[1], PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpStart[2], PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpDestination[0], PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpDestination[1], PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_heroWarpDestination[2], PLAYER_HERO_ACTIONS)

	SENDENTITY_INT(m_heroGuardState, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_heroWeaponMode, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_heroGrooveType, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_heroGuardHP, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_heroGuardHPMax, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_drive, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_driveMax, PLAYER_HERO_ACTIONS)
	SENDENTITY_FLOAT(m_ex, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_exMax, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_heroGrooveActionSequence, PLAYER_HERO_ACTIONS)
	SENDENTITY_INT(m_heroGrooveActionKind, PLAYER_HERO_ACTIONS)

	for (int i = 0i; i < MAX_AMMO_TYPES; i++) {
		SENDENTITY_BYTE(m_ammoTypes[i], PLAYER_AMMOTYPES)
	}

	return (1);
}

float
ncPlayer::OptimiseChangedFlags(entity ePEnt, float flChanged)
{
	bool is_spec = false;
	bool spectarget = false;

	/* figure out if we should optimise this player */
	if (ePEnt.flags & FL_CLIENT && ePEnt != this) {
		ncSpectator sp = (ncSpectator)ePEnt;
		is_spec = (sp.IsFakeSpectator() || sp.IsRealSpectator());
		spectarget = (is_spec == true && edict_num(sp.m_spectatingEntity) == this);
	}

	/* if we're a spectator of any type and spectate this player */
	if (ePEnt != this && spectarget == false) {
		flChanged &= ~PLAYER_ITEMS;
		//flChanged &= ~PLAYER_HEALTH;
		flChanged &= ~PLAYER_TIMINGS;
		//flChanged &= ~PLAYER_FLAGS;
		flChanged &= ~PLAYER_PUNCHANGLE;
		flChanged &= ~PLAYER_VIEWZOOM;
		flChanged &= ~PLAYER_SPECTATE;
		flChanged &= ~PLAYER_STILETTO;
	} else {
		/* always keep us alive to ourselves or the person spectating */
		/* this will make prediction smoother */
		//flChanged |= PLAYER_MODELINDEX;
	}

	return flChanged;
}

void
_ncPlayer_useworkaround(entity eTarget)
{
	eActivator = (ncEntity)self;
	entity eOldSelf = self;
	self = eTarget;
	self.PlayerUse();
	self = eOldSelf;
}


void
_ncPlayer_unuseworkaround(entity eTarget)
{
	eActivator = (ncEntity)self;
	entity eOldSelf = self;
	self = eTarget;
	if (self.PlayerUseUnpressed)
		self.PlayerUseUnpressed();
	self = eOldSelf;
}

void
Holding_UpdatePos(void)
{
	ncEntity meSelf = (ncEntity)self;
	ncPlayer ourOwner = (ncPlayer)meSelf.m_holdingPlayer;

	/* did the owner die? unpickup */
	if (ourOwner.health <= 0) {
		ourOwner.m_holdingEntity = false;
		meSelf.m_holdingPlayer = __NULL__;
		meSelf.think = __NULL__;
		meSelf.nextthink = 0.0f;
		meSelf.m_lastHeldTime = time;
		ourOwner.m_nuclideFlags &= ~VFL_HOLDING;
#ifdef SERVER
		ncLog("%s stopped holding onto %s", ourOwner.netname, meSelf.classname);
#endif
		return;
	}

	vector forwardDir = anglesToForward(ourOwner.v_angle);
	vector targetOrg = ourOwner.GetEyePos() + forwardDir * 96.0f;
	meSelf.velocity = (targetOrg - meSelf.origin) * 10.0;
	meSelf.nextthink = time;
	meSelf.think = Holding_UpdatePos;
}

void
ncPlayer::PickupEntity(ncEntity toPickUp)
{
	if (!toPickUp) {
		EntError("Cannot pickup null entity.");
		return;
	}

	/* make it impossible to pick it back up in a short amount of time */
	if ((toPickUp.m_lastHeldTime + 1.0f) > time) {
		return;
	}

	m_nuclideFlags |= VFL_HOLDING;
	m_holdingEntity = toPickUp;
	toPickUp.m_holdingPlayer = this;
	toPickUp.ScheduleThink(Holding_UpdatePos, 0.0f);
	EntLog("Now holding %s", toPickUp.classname);
}

void
ncPlayer::InputUse_Down(void)
{
	if (IsDead()) {
		return;
	} else if (!(m_nuclideFlags & VFL_USE_RELEASED)) {
		return;
	}

	if (m_nuclideFlags & VFL_HOLDING) {
		ncEntity heldProp = (ncEntity)m_holdingEntity;
		m_holdingEntity = false;
		heldProp.m_holdingPlayer = __NULL__;
		heldProp.think = __NULL__;
		heldProp.nextthink = 0.0f;
		heldProp.m_lastHeldTime = time;
		m_nuclideFlags &= ~VFL_HOLDING;
		return;
	}

	vector vecSource, vecDest;
	entity eRad = __NULL__;
	bool found_use = false;

	/* TODO: Expand this to provide for XR input based pickup. instead of casting a trace from
	 * the eye position, we see if we're able close to our desired input hand. */

	/* how way we trace from the FPS/HMD view */
	vecSource = GetEyePos();
	vecDest = vecSource + (anglesToForward(GetViewAngle()) * 96);
	traceline(vecSource, vecDest, MOVE_EVERYTHING, this);

	/* first see if we traced something head-on, else we'll findradius something */
	if (trace_fraction < 1.0f) {
		if (trace_ent.PlayerUse) {
			found_use = true;
			eRad = trace_ent;
		} else {
			/* find anything in a 8 unit radius, including certain non-solids (func_door, func_rot_button etc. */
			eRad = findradius(trace_endpos, 8);

			/* loop through our chain and just pick the first valid one */
			while (eRad) {
				if (eRad.PlayerUse) {
					found_use = true;
					break;
				}
				eRad = eRad.chain;
			}
		}
	}

	/* TODO: maybe eRad will return something in the future that'll suppress a successfull use? */
	if (eRad && found_use == true) {
		RemoveVFlags(VFL_USE_RELEASED);
		_ncPlayer_useworkaround(eRad);
		last_used = eRad;

		/* Some entities want to support Use spamming */
		if (HasVFlags(VFL_USE_RELEASED) == false) {
			StartSoundDef(m_sndUseSuccess, CHAN_ITEM, false);
		}
	} else {
		StartSoundDef(m_sndUseDeny, CHAN_ITEM, false);
		RemoveVFlags(VFL_USE_RELEASED);
	}
}

void
ncPlayer::InputUse_Up(void)
{
	if (HasVFlags(VFL_USE_RELEASED) == false) {
		_ncPlayer_unuseworkaround(last_used);
		last_used = world;
		AddVFlags(VFL_USE_RELEASED);
	}
}
#endif

void
ncPlayer::Spawned(void)
{
	super::Spawned();

	_isPlayer = true;
	vehicle = __NULL__;

#ifdef CLIENT
	vehicle_entnum = 0;
#endif

	/* Before MakePlayer â€” it SetSizes from standing mins/maxs. */
	_UpdatePMoveVars();

#ifdef SERVER
	/* we really need to check if whether we're a real client yet. */
	if (clienttype(this) == CLIENTTYPE_REAL || clienttype(this) == CLIENTTYPE_BOT) {
		MakePlayer();
		HeroActions_EnsureMeleeWeapon(this);
	} else {
		Disappear(); /* hide us for now */
	}
#endif

	Physics_SetViewParms();
	/* Relink clip hull â€” field assigns alone do not update engine size. */
	setsize(this, m_pmoveVars.GetStandingMins(), m_pmoveVars.GetStandingMaxs());

	m_animBackend = GetSpawnFloat("animBackend");

	/* Same as MakePlayer â€” skeletal backends need act_* resolved too. */
	RefreshPlayerAnimations();
}

void
ncPlayer::RefreshPlayerAnimations(void)
{
	/* CSQC may Refresh before/without a MODELINDEX bit; ensure declclass. */
	if (!STRING_SET(declclass) && entityDefID != 0) {
		declclass = EntityDef_NameFromNetID(entityDefID);
	}

	if (m_activeWeapon) {
		SetAnimationPrefix(m_activeWeapon.classname);
	} else {
		SetAnimationPrefix("");
	}
}

float
ncPlayer::WeaponAnimTime(void)
{
	return (m_weaponAnimTime);
}

void
ncPlayer::Footsteps_Update(void)
{
#ifdef SERVER
	string mat_name = "";
	string tex_name = "";
	string sound = "";

	/* mp_footsteps is only available in MP matches */
	if (Util_IsSingleplayer() == false) {
		if (autocvar(mp_footsteps, 1) == 0) {
			return;
		}
	}

	if (GetMovetype() != MOVETYPE_WALK) {
		return;
	}

	if ((velocity[0] == 0 && velocity[1] == 0) || m_timeUntilNextFootstep > time)
		return;

	if (waterlevel == 1) {
		StartSoundDef(m_sndWaterWade, CHAN_BODY, true);
		m_timeUntilNextFootstep = time + 2.0f;
		return;
	} else if (waterlevel == 2) {
		StartSoundDef(m_sndWaterWade, CHAN_BODY, true);
		m_timeUntilNextFootstep = time + 2.0f;
		return;
	} else if (waterlevel == 3) {
		StartSoundDef(m_sndWaterSwim, CHAN_BODY, true);
		m_timeUntilNextFootstep = time + 2.0f;
		return;
	} else {
		/* make it so we step once we land */
		if (HasFlags(FL_ONGROUND) == false && HasVFlags(VFL_ONLADDER) == false) {
			m_timeUntilNextFootstep = 0.0f;
			return;
		}
	}

	/* the footsteps call might overwrite this later */
	m_timeUntilNextFootstep = time + 0.35;

	//tracebox(origin, PHY_HULL_MIN, PHY_HULL_MAX, origin + [0,0,-48], MOVE_NORMAL, target);
	traceline(origin + view_ofs, origin + [0,0,-48], MOVE_NORMAL, this);
	/* The trace already names the surface. getsurfacenearpoint needs render
	 * surfaces, which FTE's dedicated server does not load for Q3-family
	 * BSPs (duel_alley): there it dereferences NULL and the server crashes
	 * on the first footstep. Only fall back on map formats where it's safe. */
	tex_name = trace_surfacename;
	if (STRING_SET(tex_name) == false) {
		float bspVer = serverkeyfloat("*bspversion");
		if (bspVer != BSPVER_Q2 && bspVer != BSPVER_Q2W && bspVer != BSPVER_Q3 && bspVer != BSPVER_RTCW && bspVer != BSPVER_RBSP) {
			tex_name = getsurfacetexture(trace_ent, getsurfacenearpoint(trace_ent, trace_endpos));
		}
	}

	/* don't step in air */
	if (HasFlags(FL_ONGROUND) == false && HasVFlags(VFL_ONLADDER) == false) {
		return;
	} else if (HasVFlags(VFL_ONLADDER) && HasFlags(FL_ONGROUND) == false) { /* play ladder sounds */
		if (step)
			StartSoundDef(m_sndStepLadderLeft, CHAN_BODY, true);
		else
			StartSoundDef(m_sndStepLadderRight, CHAN_BODY, true);

		/* switch between feet */
		step = 1 - step;
		return;
	} else if (HasVFlags(VFL_ONLADDER) && HasFlags(FL_ONGROUND)) { /* at a ladder, but not moving */
		return;
	}

	if (step) {
		StartSoundDef(
			SurfData_GetInfo(SurfData_TexToSurfData(tex_name), SURFDATA_SND_STEPLEFT),
			CHAN_BODY,
			true);
	} else {
		StartSoundDef(
			SurfData_GetInfo(SurfData_TexToSurfData(tex_name), SURFDATA_SND_STEPRIGHT),
			CHAN_BODY,
			true);
	}

	/* switch between feet */
	step = 1 - step;
#endif
}

void
ncPlayer::Damage(entity inflictor, entity attacker, ncDict damageDecl, float damageScale, vector dmgDir, vector hitLocation)
{
#ifdef SERVER
    if (!PP_Compatible(this, inflictor ? inflictor : attacker)) return;
#endif

#ifdef SERVER
	float armorDamage = 0;
	bool isFriendlyFire = false;
	bool vanishLethal = false;
	string damageString = ReadString(damageDecl.GetString("damage"));
	float damagePoints = (float)rint(stof(damageString) * damageScale);
	ncSurfacePropEntity ourAttacker = (ncSurfacePropEntity)attacker;
	ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
	float igniteTime = 0.0f;

	/* sanity check */
	if (is.Alive(this) == false) {
		return;
	}

	/* Just out of ArchStiletto's grab: orbs, wells and shots they already had
	 * out don't hurt anyone either (arch_charge.qc). Doom still runs out. */
	if (this != attacker && is.Player(attacker) && !damageDecl.GetBool("archGrab")
	    && ArchGrab_EscapeLocked(attacker)) {
		return;
	}

	/* Vanish Install: nothing lands until its own timer kills the boss. */
	if (ArchInstall_Impervious(this, damageDecl)) {
		return;
	}

	/* friendly fire check */
	if (this != attacker && attacker != world) {
		if (rules.IsTeamplay()) {
			if (is.Player(this) && is.Player(attacker)) {
				if (team == attacker.team) {
					if (autocvar_sv_friendlyFire == false) {
						return;
					} else {
						isFriendlyFire = true;
					}
				}
			}
		}
	}

	/* already dead, please avoid recursion */
	if (GetHealth() <= 0) {
		return;
	}

	/* player god mode */
	if (damageDecl.GetBool("noGod") == false && is.GodMode(this)) {
		return;
	}

	/* don't allow any damage */
	if (rules.PlayerCanAttack(this) == false) {
		return;
	}

	/* ArchStiletto's stance, shoulder charge and flurry armor */
	if (ArchCharge_AbsorbHit(this, inflictor, attacker, damageDecl, damagePoints, dmgDir, hitLocation)) {
		return;
	}

	/* health pacing: ignore repeat hits inside the post-hit i-frame window */
	if (Stiletto_Combat_DamageBlocked(this, damageDecl)) {
		return;
	}

	if (damagePoints > 0) {
		/* Only the internal boss def takes double airborne damage. */
		if (GetDefFloat("stiletto_arch_boss") && !(flags & FL_ONGROUND)
		    && !damageDecl.GetBool("bossBackstab") && !damageDecl.GetBool("bossFixedDamage"))
			damagePoints *= 2;
		/* A boss in Vanish kills with any connecting hit. Guard and perfect
		 * parries still stop it; armor cannot cushion it. */
		if (this != attacker && ArchInstall_LethalAttacker(attacker)) {
			damagePoints = ceil(GetHealth()) + 1.0f;
			vanishLethal = true;
		}
		float preGuardDamage = damagePoints;
		float prePunishState = m_stilettoPunishState;
		bool parryWindow = damageDecl.GetBool("guardParry") && m_heroGuardParryEnd > 0
			&& time <= m_heroGuardParryEnd;
		/* The boss piledrive kills through Guard and perfect parries. */
		if (damageDecl.GetBool("unblockable") == false) {
			damagePoints = HeroActions_ApplyGuardDamageRules(this, attacker, damagePoints,
				damageDecl.GetBool("guardParry"));
		}
		if (damagePoints < preGuardDamage) {
			HeroGuardImpact_Send(this, attacker, dmgDir, hitLocation);
			if (attacker != this && (attacker.flags & FL_CLIENT))
				HeroActions_GainEX(this, autocvar_groove_ex_onBlock, "block");
			if (m_stilettoPunishState == prePunishState) {
				ArchCharge_OnGuardBlock(this);
				ArchDoom_OnGuardHit(this, attacker);
			}
			/* Guard repels a melee swinger, except on the hit that breaks
			 * Guard: the attacker gets to punish that stun (MeleeClash.qc). */
			if (damageDecl.GetBool("melee") && m_stilettoPunishState == prePunishState) {
				MeleeClash_GuardPushback(this, attacker, parryWindow);
			}
		}
		if (damagePoints <= 0) {
			/* Absorbed hits must not trigger view punch, ignition, knockback,
			 * or Pain's invulnerability flash after guard stopped the damage. */
			StartSoundDef("Player.BlockImpact", CHAN_AUTO, true);
			return;
		}
	}

	/* skip armor */
	if (damageDecl.GetBool("noArmor") == false && !vanishLethal) {
		if (GetArmor() >= 1.0f && damagePoints >= 1.0f) {
			float postArmorDamage = 0;
			float armorRatio = GetDefFloat("armorProtection");
			float armorBonus = GetDefFloat("armorBonus");

			/* amount of damage the armor absorbs */
			if (armorRatio <= 0.0) {
				armorRatio = 0.2;
			}

			/* armor point cost for health point */
			if (armorBonus <= 0.0) {
				armorBonus = 1.0;
			}

			/* damage to be applied to health value */
			postArmorDamage = (damagePoints * armorRatio);

			/* figure out how much to deduct from armor. */
			armorDamage = (damagePoints - postArmorDamage) * armorBonus;

			/* to-deduct value exceeds armor value */
			if (armorDamage > GetArmor()) {
				/* armor points left will cushion whatever damage they can */
				armorDamage = GetArmor() * (1.0 / armorBonus);
				SetArmor(0);
				postArmorDamage = (damagePoints - armorDamage);
			} else {
				SetArmor(GetArmor() - armorDamage);
			}

			damagePoints = postArmorDamage;
		}
	}

	/* Archstiletto-mode boss: mid-air hits count double (stiletto_combat.qc) */
	damagePoints *= Stiletto_Combat_DamageScale(this);

	damagePoints = rint(damagePoints);
	SetHealth(GetHealth() - damagePoints);
	if (damagePoints > 0 || armorDamage > 0)
		MeleeImpact_Send(this, hitLocation, dmgDir, damageDecl.GetFloat("meleeImpact"));

	/* Round tallies for the arena rules: damage and hits this player has
	 * landed on other players, healed or not. Blocked and parried hits
	 * returned above, so they never count. Duel's time-up decision
	 * (duel_timeUpRule) reads these; Arena_SetupRound clears them. */
	if (damagePoints > 0 && attacker != this && (attacker.flags & FL_CLIENT)) {
		HeroActions_GainEX(this, autocvar_groove_ex_onHit, "hit");
		userinfo.SetInteger(attacker, "*rdmg",
			userinfo.GetInteger(attacker, "*rdmg") + (int)damagePoints);
		userinfo.SetInteger(attacker, "*rhits",
			userinfo.GetInteger(attacker, "*rhits") + 1i);
		if (damageDecl.GetBool("melee") && damageDecl.GetString("weapon") == "weapon_archstiletto") {
			ArchGrab_OnAxeHit(attacker);
		}
	}

	/* health pacing + tool punish: evaluate punish while the hook/tool is
	 * still set, then stamp i-frames and always cut the rope. Breaking first
	 * made OnDamaged miss the tool; breaking only inside OnDamaged skipped
	 * the rope when punish early-outed. */
	if (damagePoints > 0) {
		if (damageDecl.GetBool("bossBackstab") && GetDefFloat("stiletto_arch_boss") && GetHealth() > 0) {
			m_stilettoBackstabSlowTime = 2.0f;
			SendFlags |= PLAYER_STILETTO;
		}
		if (damageDecl.GetBool("julietOrbDebuff") && GetHealth() > 0) {
			m_julietOrbDebuffTime = 3.0f;
			m_julietOrbInside = 1.0f;
			/* Cancel an active stall/dash; preserve ordinary vertical motion. */
			m_stilettoAirStallTime = 0.0f;
			m_stilettoDashAddVel = g_vec_null;
			SendFlags |= PLAYER_STILETTO;
		}
		/* Boss Installs: Rage meter gain, or Vanish at the threshold. */
		ArchInstall_OnDamaged(this, damagePoints);
		Stiletto_Combat_OnDamaged(this, damagePoints);
		if (damageDecl.GetBool("noIFrameStamp") == false) {
			Stiletto_Combat_StampDamage(this);
		}
		if (m_julietCharging) {
			m_julietCharging = 0;
			m_julietChargeLevel = 0.0f;
			m_julietMoveLatch = 0;
			StopSound(CHAN_WEAPON, true);
			SendFlags |= PLAYER_STILETTO;
		}
	}

	igniteTime = ReadFloat(damageDecl.GetString("ignite"));

	if (igniteTime > 0.0f) {
		Ignite(attacker, igniteTime, damageDecl.GetString("weapon"));
		EntLog("damage causes entity to burn for %f seconds", igniteTime);
	}

	/* friendly fire penalty */
	if (isFriendlyFire) {
		int lastDmg = 0i;
		ncPlayer plC = (ncPlayer)attacker;
		lastDmg = plC.m_friendlyFireDamageDealt;
		plC.m_friendlyFireDamageDealt += damagePoints;

		/* kick the client. */
		if (plC.m_friendlyFireDamageDealt >= autocvar_mp_td_dmgToKick) {
			ncLog("Kicking %S due to team damage rules.", plC.netname);
			dropclient(plC);
		} else if (plC.m_friendlyFireDamageDealt >= autocvar_mp_td_dmgToWarn) {
			if (lastDmg < autocvar_mp_td_dmgToKick) {
				// warn player here
				sprint(plC, PRINT_CHAT, "Keep attacking teammates and you will be kicked!\n");
			}
		}

		bprint(PRINT_CHAT, sprintf("%s ^7attacked a teammate.\n", attacker.netname));
	}

	if (damagePoints > 0 || armorDamage > 0) {
		vector dmg_origin;

		if (attacker.origin == [0,0,0])
			dmg_origin = this.origin;
		else
			dmg_origin = attacker.origin;

		WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
		WriteByte(MSG_MULTICAST, EV_DAMAGE);
		WriteCoord(MSG_MULTICAST, dmg_origin[0]);
		WriteCoord(MSG_MULTICAST, dmg_origin[1]);
		WriteCoord(MSG_MULTICAST, dmg_origin[2]);
		WriteInt(MSG_MULTICAST, damagePoints);
		WriteInt(MSG_MULTICAST, damageDecl.GetInteger("flags"));
		msg_entity = this;
		multicast([0,0,0], MULTICAST_ONE_R);
	}

	/* only hit notify on clients */
	if ((this.flags & FL_CLIENT) || (this.flags & FL_MONSTER)) {
		/* server-side hitnotify */
		if ((attacker.flags & FL_CLIENT) && (this != attacker)) {
			WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
			WriteByte(MSG_MULTICAST, EV_HITNOTIFY);
			msg_entity = attacker;
			multicast([0,0,0], MULTICAST_ONE);
		}
	}

	/* apply knockback, but only on death */
	float knockBack = damageDecl.GetFloat("knockback");
	if (knockBack >= 0) {
		AddVelocity(dmgDir * knockBack);
	}

	/* Knockback must not restore momentum after the downward redirect. */
	if (m_stilettoPunishState == STILETTO_PUNISH_STANDARD
	    && m_stilettoPunishTime <= 0.0f) {
		velocity = [0, 0, -STILETTO_PUNISH_FALL_SPEED];
	}

	/* they died */
	if (GetHealth() <= 0) {
		int attackerOldScore = (int)attacker.frags;
		int deadOldScore = (int)this.frags;
		string attackerWeapon = damageDecl.GetString("weapon");
		string deadWeapon = this.m_activeWeapon.declclass;
		rules.PlayerDeath(this, (ncActor)inflictor, (ncActor)attacker, attackerWeapon);
		/* An arena rule may replace death with a recoverable frozen body. */
		if (HasVFlags(VFL_INCAPACITATED)) {
			return;
		}
		Death(inflictor, attacker, (int)damagePoints, dmgDir, hitLocation, 0i);
		ncStats::Kill(this, (ncEntity)inflictor, (ncEntity)attacker, attacker.frags - attackerOldScore, attackerWeapon, this.frags - deadOldScore, deadWeapon);
	} else {
		rules.PlayerPain(this, (ncActor)attacker, damageDecl);
		Pain(inflictor, attacker, (int)damagePoints, dmgDir, hitLocation, 0i);
	}

#endif
}
