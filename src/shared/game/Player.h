/*
 * Copyright (c) 2016-2022 Vera Visions LLC.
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

noref .vector v_angle;

/* Bullet limb hits (game/LimbHits.qc). Shared so client prediction matches. */
#define LIMB_SLOW_STRENGTH 0.5f /* speed lost at the moment of the hit; fades to 0 */
#define LIMB_DISARM_HAND 2.0f
#define LIMB_DISARM_ARM 1.0f
#define LIMB_SLOW_FOOT 1.0f
#define LIMB_SLOW_LEG 0.5f

/** This entity class represents every player client.

When clients connect via the connect command, they will findthemselves
of type ncPlayer.

# KEYS
- "armorProtection" : Amount of damage the armor absorbs.
- "armorBonus" : Armor point cost per health point.

## PHYSICS KEYS
- "pm_accelerate" : Movement speed acceleration.
- "pm_airaccelerate" : Movement speed acceleration when in air.
- "pm_airstepsize" : In-air stepping size. You will be able to climb stair-steps this high.
- "pm_boxcenter" : When 1, will indicate that the [0,0,0] coordinate is at the center of the bounding box.
- "pm_boxwidth" : Width of the bounding box, in in-game units.
- "pm_crouchheight" : Physical height when crouched.
- "pm_crouchspeed" : Movement speed when crouched.
- "pm_crouchviewheight" : Eye height from local [0,0,0] player coordinate when crouched.
- "pm_edgefriction" : Friction value to use when near edges, helps to prevent falling off ledges.
- "pm_friction" : Friction value for when walking on ground.
- "pm_gravity" : Gravity for this player.
- "pm_jumpheight" : Jump height (vertical upwards velocity, units per second) the player can perform.
- "pm_maxviewpitch" : Maximum camera pitch.
- "pm_minviewpitch" : Minimum camera pitch.
- "pm_noclipaccelerate" : Movement speed acceleration when noclip/spectating.
- "pm_noclipspeed" : Movement speed when noclip/spectating.
- "pm_normalheight" : Physical height when standing.
- "pm_normalviewheight" : Eye height from local [0,0,0] player coordinate when standing.
- "pm_nospeedcap" : When 1, will enable limit-less bunnyhopping exploits.
- "pm_proneheight" : Physical height when prone.
- "pm_pronespeed" : Movement speed when prone.
- "pm_proneviewheight" : Eye height from local [0,0,0] player coordinate when prone.
- "pm_runspeed" : Movement speed when running.
- "pm_runfiring" : When 1, will enable firing weapons while running.
- "pm_stamina" : Stamina, the number of seconds you're able to run.
- "pm_staminarate" : The rate at which stamina replenishes.
- "pm_staminathreshold" : The stamina-value at which speed will be reduced.
- "pm_stepsize" : Stepping size. You will be able to climb stair-steps this high.
- "pm_stopspeed" : The speed at which the player stops moving.
- "pm_walkspeed" : Movement speed when walking (regular movement).
- "pm_wateraccelerate" : Movement speed acceleration, when underwater.
- "pm_waterjumpheight" : Jump height when underwater.

## ANIMATION KEYS

- "act_idle" : Animation to play when standing still.
- "act_idle_crouch"  : Animation to play when standing still, while crouched.
- "act_idle_prone" : Animation to play when standing still, while prone.
- "act_walk" : Animation to play when walking.
- "act_walk_crouch" : Animation to play when moving while crouched.
- "act_walk_prone" : Animation to play when moving while prone.
- "act_run" : Animation to play when running.
- "act_jump" : Animation to play when jumping in the air.
- "act_charge" : Full-body pose while holding a stored charge on the ground.
- "act_charge_air" : Same pose while airborne; landing switches to act_charge.
- "act_charge_dodge" : Full-body pose while dodge-cancelling a stored charge.
- "act_swim" : Animation to play when swimming underwater.
- "act_treadwater" : Animation to play when treading through water.
- "act_aim" : Torso animation to play when standing still, aiming your gun.
- "act_draw" : Torso animation to play when drawing a weapon.
- "act_attack" : Torso animation to play when attacking with a weapon.
- "act_reload" : Torso animation to play when reloading a weapon.

@note Much like the rest of Nuclide, we abstracted animations through [Activities](@ref activities). [Read up on Activities before proceeding](@ref activities).

The player animation system that is built-into Nuclide allows for players to strafe,
look up/down and flap character their mouths when they're talking on voice chat.

- "spine" : The bone to be treated as a spine bone. This one will be twisted according to the pitch of the first-person camera.
- "torsoStart" : First bone in the skeleton that belongs to the upper body/torso.
- "torsoStart" Last bone in the skeleton that belongs to the upper body/torso.

If your model format doesn't let you define activities, you can always force them in the decl.

### Making Weapons Use Different Animation Sets

When a weapon sets an "animPrefix", it will switch to an alternative set of activities, but only if it is present. T

For example, if you're firing a weapon with the "animPrefix" set to `foobar` while crouching, then we will first look if `act_attack_crouch_foobar` is set, and if that doesn't exist it will check for `act_attack_crouch`, and as a last resort possibly even `act_attack`. The weapon and stance are optional, as you will see. This will also allow you to set up a fallback for any unknown stances.

A more colorful example, from Rad-Therapy, highlighting the fields relevant to player animation:

`valve/decls/def/player.def`:
```
entityDef player
{
...
	"model"				"models/player.mdl"
	"spine"				"Bip01 Spine"
	"torsoStart"		"Bip01 Spine"
	"torsoEnd"			"Bip01 R Finger12"
	"act_idle"			"0"
	"act_jump"			"8"
	"act_walk_crouch"	"6"
	"act_idle_crouch"	"7"
	"act_run"			"12"
	"act_walk"			"13"

	"act_aim"			"16,14"
	"act_attack"		"17,15"

	"act_aim_crowbar"				"25"
	"act_attack_crowbar"			"26"
	"act_aim_crouch_crowbar"		"27"
	"act_attack_crouch_crowbar"		"28"
...
}
```

`valve/decls/def/weapons/crowbar.def`:
```
entityDef weapon_crowbar
{
...
	"model_player"		"models/p_crowbar.mdl"
	"animPrefix"		"crowbar"
...
}
```

With the above definitions, the crowbar will select the activities for `act_aim_crowbar` instead of `act_aim`, same with `act_attack` - in both regular and crouched stance.

@ingroup baseclass
*/
class
ncPlayer:ncSpectator
{
public:
	void ncPlayer(void);

	virtual void PlayGesture(float gestureAnim, float overrideTime);
	virtual float MeleeGestureSpeed(float gestureAnim);
	virtual float MeleeGestureTime(float gestureAnim, float elapsed);
	
	virtual void ProcessInput(void);
	virtual void PreFrame(void);
	virtual void PostFrame(void);
	
	virtual void Physics_Fall(float);
	virtual void Physics_Crouch(void);
	virtual void Physics_Prone(void);
	virtual void Physics_Jump(void);
	virtual void Physics_CheckJump(float);
	virtual void Physics_SetViewParms(void);
	virtual void Physics_WaterJump(void);
	virtual void Physics_WaterMove(void);
	virtual float Physics_MaxSpeed(void);
	virtual void Physics_InputPreMove(void);
	virtual void Physics_InputPostMove(void);
	virtual void Physics_Run(void);
	/** Our model's head height next to a Deadlock hero's, for camera distances. */
	nonvirtual float ThirdPersonCameraScale(void);
	virtual void Physics_InputSprint(void);
	
	virtual bool IsFakeSpectator(void);
	virtual bool IsRealSpectator(void);
	virtual bool IsDead(void);
	virtual bool IsPlayer(void);
	virtual void SharedInputFrame(void);

	/** Overridable: Returns whether the client can sprint, with the command +sprint */
	virtual bool CanSprint(void);
	/** Overridable: Returns whether the client can prone, with the commands +prone and goprone */
	virtual bool CanProne(void);
	/** Overridable: Returns whether the client can crouch, with the commands +crouch and gocrouch */
	virtual bool CanCrouch(void);
	/** Overridable: Returns whether the client can lean, with the commands +leanleft and +leanright */
	virtual bool CanLean(void);
	
	/** Empty & shared between Client and Server. This is run on every player, every frame, to update their animation cycle. */
	virtual void UpdatePlayerAnimation(float);

	nonvirtual void RefreshPlayerAnimations(void);

	virtual void Damage(entity, entity, ncDict, float, vector, vector);
	virtual bool CanPickupEntity(ncEntity toPickUp, float massLimit, float sizeLimit);

#ifdef CLIENT
	virtual void OnRemoveEntity(void);
	/* Displayed poses are deliberately outside prediction/network rollback. */
	float m_poseLastSkeleton;
	float m_poseFromSkeleton;
	float m_poseModel;
	float m_poseSequence;
	float m_poseSampleTime;
	bool m_poseGesture;
	float m_poseBlendStart;
	float m_poseBlendDuration;
	float m_poseLastDraw;
	nonvirtual void ClearPoseBlend(void);
	nonvirtual void RenderPoseBlend(void);
	nonvirtual void ReceivePlayerEntity(float,float);
	virtual void _ReceiveComplete(float, float);
	virtual void PredictPreFrame(void);
	virtual void PredictPostFrame(void);
	virtual void ClientInputFrame(void);

	virtual vector CalculateLean(vector);
	virtual void UpdateAliveCam(void);
	nonvirtual vector ThirdPersonCameraOrigin(vector, bool);
	nonvirtual void ThirdPersonAimInput(void);

	/** Empty. Updates the bone controller responsible for mouth movement. */
	virtual void UpdatePlayerJaw(float);

	/** Empty. This is run on every player, every frame to update attachments. */
	virtual void UpdatePlayerAttachments(bool);

	virtual float predraw(void);
	virtual void postdraw(void);

#endif

	virtual void Spawned(void);

#ifdef SERVER
	/* overrides */
	virtual void Save(float);
	virtual void Restore(string,string);
	virtual void Respawn(void);
	virtual void EvaluateEntity(void);
	virtual float SendEntity(entity,float);
	virtual void Death(entity, entity, int, vector, vector, int);
	virtual void Pain(entity, entity, int, vector, vector, int);
	/** Restores render FX after invuln flash expires. Used as think callback. */
	nonvirtual void ClearInvulnFlash(void);
	virtual void ServerInputFrame(void);
	virtual void Input(entity, string, string);

	/** Helper function that will optimise the changed-flags of your player entity. */
	virtual float OptimiseChangedFlags(entity,float);

	/** When called, will turn the client into a proper player. */
	virtual void MakePlayer(void);
	/** When called, will turn the client into a spectator until the next round. */
	virtual void MakeTempSpectator(void);
	/** When called, will turn the client into a general spectator. */
	virtual void MakeSpectator(void);

	/** Called when we press the button bound to +use. */
	virtual void InputUse_Down(void);
	/** Called when we let go of the button bound to +use. */
	virtual void InputUse_Up(void);

	/* Returns whether we're able to pick up an entity in the game with +use. If `true` you can then use PickupEntity() to attach it to the player. */
	virtual bool  CanPickupEntity(ncEntity, float, float);
	/* Will attach an entity to the player. It's position will continously update in front of the player camera, but in XR modes it may be attached to one of the hands instead.*/
	nonvirtual void PickupEntity(ncEntity);

#endif

	nonvirtual float WeaponAnimTime(void);

	virtual void Footsteps_Update(void);

private:
	nonvirtual void _UpdatePMoveVars(void);

#ifdef CLIENT
	NETWORKED_INT(m_weaponAnimSequence)
	NETWORKED_FLOAT(vehicle_entnum)

	float clsndindex_idle;
#endif

#ifdef SERVER
	float m_weaponCookingTime;
#endif

	NETWORKED_FLOAT(health)
	NETWORKED_FLOAT(sndindex_idle)

	/* animation */
	NETWORKED_FLOAT(anim_top)
	NETWORKED_FLOAT(anim_top_time)
	NETWORKED_FLOAT(anim_top_delay)
	NETWORKED_FLOAT(anim_bottom)
	NETWORKED_FLOAT(anim_bottom_time)

	NETWORKED_FLOAT_N(colormap)
	NETWORKED_FLOAT_N(gflags)
	NETWORKED_FLOAT(viewzoom)
	NETWORKED_VECTOR_N(view_ofs)
	NETWORKED_FLOAT_N(vw_index)
	NETWORKED_VECTOR_N(m_pmoveBaseVelocity)
	NETWORKED_VECTOR_N(v_angle)
	NETWORKED_FLOAT_N(gravity)
	NETWORKED_FLOAT_N(friction)

	NETWORKED_FLOAT(m_timeUntilNextAttack)
	NETWORKED_FLOAT(m_timeUntilNextIdle)
	NETWORKED_FLOAT(m_timeUntilReloaded)
	/* Countdown: hide active-weapon viewmodel + block gun while > 0 (hero ALT melee). */
	NETWORKED_FLOAT(m_heroMeleeHolster)
	/* Backstab recovery blocks melee only, including client prediction. */
	NETWORKED_FLOAT(m_heroMeleeCooldown)
	/* Vagrant: seconds until the thrown knife is back (HeroActions.qc) */
	NETWORKED_FLOAT(m_vagrantKnifeAway)
	/* melee clash lockout (MeleeClash.qc): melee only, never EX moves */
	NETWORKED_FLOAT(m_meleeClashLock)
	NETWORKED_FLOAT(m_timeSinceJump)
	NETWORKED_FLOAT(m_timeSinceTeleport)
	NETWORKED_VECTOR(m_punchAngle)
	NETWORKED_VECTOR(m_punchVelocity)

	NETWORKED_INT(m_weaponAnimSequence)
	NETWORKED_FLOAT(m_weaponAnimTime)

	/* We can't use the default .items field, because FTE will assume
	 * effects of some bits. Such as invisibility, quad, etc. 
	 * also, modders probably want 32 bits for items. */
	NETWORKED_FLOAT_N(activeweapon)
	ncItem m_itemList_net;
	int m_ammoTypes_net[MAX_AMMO_TYPES];

	/* vehicle info */
	NETWORKED_ENT(vehicle)
	NETWORKED_VECTOR(m_pmoveHookVelocity)
	NETWORKED_INT(m_stilettoGrappleCharges)
	float m_stilettoGrappleChargeTimers[3];
	float m_stilettoGrappleChargeTimers_net[3];
	int m_stilettoGrappleUsedInMidair;
	PREDICTED_INT_N(m_stilettoGrappleUsedInMidair)
	int m_stilettoGrappleHeld;
	int m_stilettoGrappleActionHeld;
	NETWORKED_VECTOR(m_stilettoWallNorm)
	NETWORKED_FLOAT(m_stilettoWallJumpCooldown)
	/* bullet limb hits (LimbHits.qc): weapon lockout, fading slow.
	 * Owner-predicted like the other PLAYER_STILETTO timers. */
	NETWORKED_FLOAT(m_limbDisarmTime)
	/* no attacks or abilities after escaping ArchStiletto's grab */
	NETWORKED_FLOAT(m_archEscapeLock)
	NETWORKED_FLOAT(m_limbSlowTime)
	NETWORKED_FLOAT(m_limbSlowTotal)
	NETWORKED_FLOAT(m_stilettoAirDodgeCharges)
	NETWORKED_FLOAT(m_stilettoAirStallCharges)
	NETWORKED_FLOAT(m_stilettoDoubleJumpCharges)
	NETWORKED_FLOAT(m_julietChargeLevel)
	/* Gun charge banked by the ability button for her signature tool; 0 = none. */
	NETWORKED_FLOAT(m_julietStoredCharge)
	/* Bumped per Quick Reload; clients flash the body when it rises. */
	NETWORKED_INT(m_julietReloadSequence)
	/* Her charged orbs still in the world (server counts; caps new charges). */
	NETWORKED_INT(m_julietOrbsOut)
#ifdef SERVER
	/* Paused audio clock, including the full-charge A-B loop phase. */
	float m_julietChargeSoundTime;
#endif
	/* Public PLAYER_HERO_ACTIONS state: also drives remote charge/dodge poses. */
	NETWORKED_INT(m_julietCharging)
	NETWORKED_FLOAT(m_julietDashRecovery)
	/* 1 = ignore held move until stick returns to neutral (dodge needs re-press). */
	NETWORKED_INT(m_julietMoveLatch)
	NETWORKED_FLOAT(m_stilettoAirStallTime)
	NETWORKED_VECTOR(m_stilettoDashAddVel)
	/* Public input-command ID (counter for unsequenced input), plus move kind.
	 * Private PLAYER_STILETTO timers are owner-only. */
	NETWORKED_INT(m_stilettoEchoSequence)
	NETWORKED_INT(m_stilettoEchoKind)
	NETWORKED_FLOAT(m_heroWarpTime)
	NETWORKED_FLOAT(m_heroWarpRecovery)
	NETWORKED_VECTOR(m_heroWarpStart)
	NETWORKED_VECTOR(m_heroWarpDestination)

	NETWORKED_FLOAT(m_stilettoParryTime)
	/* Elapsed airborne time, advanced by input_timelength (not a wall-clock stamp). */
	NETWORKED_FLOAT(m_stilettoAirTime)
	NETWORKED_FLOAT(m_stilettoWallRunTime)
	NETWORKED_VECTOR(m_stilettoWallRunNorm)
	NETWORKED_FLOAT(m_stilettoWallRunLockTime)
	NETWORKED_VECTOR(m_stilettoWallRunLockNorm)
	NETWORKED_FLOAT(m_stilettoClingDashTime)
	NETWORKED_VECTOR(m_stilettoClingDashDir)
	NETWORKED_FLOAT(m_stilettoWallTapTime)
	NETWORKED_FLOAT(m_stilettoClingWindup)
	NETWORKED_FLOAT(m_stilettoClingWindupAct)
	bool m_stilettoJumpKicked;
	/* Goomba stomp (server-only timing; not networked). */
	float m_goombaFallSpeed;
	float m_goombaStompSoundTime;
	/* Boss piledrive (server-only): the held opponent and when the grab began. */
	entity m_archSlamVictim;
	/* arch_charge.qc, server-only */
	entity m_archPartner;
	entity m_archLastHitBy;
	float m_archLastHit;
	bool m_archDashHit;
	bool m_archSwingStacked;
	float m_grabBeatEnd;
	entity m_doomArch;
	float m_doomDrain;
	int m_doomStart;	/* what it began at; Guard hits wind back no further */
	float m_archSlamStart;
	/* Active Install timing (arch_install.qc): end time, length, and the Rage
	 * meter value at activation that drains to 0 over the run. */
	float m_archInstallEnd;
	float m_archInstallDuration;
	float m_archInstallMeter;
	/* Wall-clock stamp: hit before this still counts as mid-tool. */
	float m_stilettoToolPunishUntil;
	/* Damage eligibility survives tool release until the next landing. */
	bool m_stilettoToolAirborne;

	/* combat-reaction (stiletto_combat.qc): networked so the shared
	 * Physics_Run punish movement-lock predicts identically client+server. */
	NETWORKED_INT(m_stilettoPunishState)
	NETWORKED_FLOAT(m_stilettoPunishTime)
	/* Remaining boss backstab slow; predicted with movement commands. */
	NETWORKED_FLOAT(m_stilettoBackstabSlowTime)
	/* Full-charge orb: three-second dash/stall lock; slow only during overlap. */
	NETWORKED_FLOAT(m_julietOrbDebuffTime)
	NETWORKED_FLOAT(m_julietOrbInside)
	/* EX snare (Vagrant Tether Knife field, Juliet gravity well): the
	 * server sets it while inside; slows and locks air dodge/stall/double
	 * jump in predicted movement (HeroEXActions.qc). */
	NETWORKED_FLOAT(m_stilettoSnareInside)

	/* Archstiletto lunge: charging/charge are public for the body glow;
	 * the remaining movement state is owner-predicted. */
	NETWORKED_INT(m_stilettoLungeCharging)
	NETWORKED_FLOAT(m_stilettoLungeCharge)
	NETWORKED_FLOAT(m_stilettoLungeSeqStrength)
	NETWORKED_INT(m_stilettoLungeFlight)
	NETWORKED_FLOAT(m_stilettoLungeCooldown)
	NETWORKED_INT(m_stilettoLungeLaunch)
	/* Quick (standing) lunge: seconds left of its fast burst. */
	NETWORKED_FLOAT(m_stilettoLungeQuickTime)
	/* Charge stance, dash, flurry and grab (arch_charge.qc). Public: the
	 * glow, the stun pose and both players' mini game screens need them. */
	NETWORKED_INT(m_archMove)
	NETWORKED_FLOAT(m_archMoveTime)
	NETWORKED_FLOAT(m_archMoveYaw)
	NETWORKED_INT(m_archGrabHits)
	NETWORKED_INT(m_archMeleeHits)
	NETWORKED_INT(m_archBackHits)
	NETWORKED_FLOAT(m_archRecentHit)
	NETWORKED_INT(m_archNeedRelease)
	NETWORKED_FLOAT(m_archGrabWindow)
	/* this beat's direction (each side keeps its own copy) */
	int m_grabPick;
	NETWORKED_INT(m_grabInfo)
	NETWORKED_FLOAT(m_grabBeatLeft)
	/* Doom Counter on this player (arch_doom.qc): count | paused bit. */
	NETWORKED_INT(m_doomInfo)
	/* Boss piledrive phase (ARCH_SLAM_*), owner-predicted like the lunge. */
	NETWORKED_INT(m_archSlam)
	/* Boss Installs (ARCH_INSTALL_*, arch_install.qc): the countdown selection
	 * and the active kind. Public so every client can draw them; the owner
	 * predicts the Rage move scale and the Vanish lunge charge scale. */
	NETWORKED_INT(m_archInstallMode)
	NETWORKED_INT(m_archInstall)

	NETWORKED_INT(m_stilettoPrevButtons)

	/* Hero actions / Groove (PLAYER_HERO_ACTIONS). */
	NETWORKED_INT(m_heroGuardState)
	NETWORKED_INT(m_heroWeaponMode)
	NETWORKED_INT(m_heroGrooveType)
	NETWORKED_INT(m_heroGuardHP)
	NETWORKED_INT(m_heroGuardHPMax)
	NETWORKED_INT(m_drive)
	NETWORKED_INT(m_driveMax)
	NETWORKED_FLOAT(m_ex)
	NETWORKED_INT(m_exMax)
	/* Public use counter plus HERO_GROOVE_ACTION_* kind, for the overhead label. */
	NETWORKED_INT(m_heroGrooveActionSequence)
	NETWORKED_INT(m_heroGrooveActionKind)

#ifdef CLIENT
	int sequence;

	/* external weapon model */
	ncRenderableEntity p_model;
	entity m_guardFXModel;
	entity m_onionGhosts[6];
	int m_onionCursor;
	int m_onionSeenSequence;
	int m_onionKind;
	bool m_onionInitialized;
	float m_onionEmitUntil;
	float m_onionNextSample;
	float m_onionLastDraw;
	vector m_onionLastOrigin;
	int m_grooveLabelSeenSequence;
	int m_grooveLabelKind;
	float m_grooveLabelUntil;
	int m_grabHudInfo;
	float m_grooveLabelDrawTime;
	vector m_grooveLabelOrigin;
	bool m_grooveLabelVisible;
	float m_doomLabelHeight;	/* eased height of the Doom number above the feet */
	float m_doomLabelTime;
	int m_guardFXShieldCount;
	bool m_frozenGlintsActive;
	float m_frozenGlintsStart;
	float m_frozenGlintsRate;
	int m_frozenGlintsSeed;
	bool m_guardFXActive;
	float m_guardFXStart;
	float m_guardFXEnd;
	float m_guardFXNextGlow;
	int m_julietReloadSeenSequence;
	bool m_julietReloadSeenValid;
	float m_julietReloadFlashStart;
	int p_hand_bone;
	int p_model_bone;
	float lastweapon;
#endif
	ncPMoveVars m_pmoveVars;

#ifdef SERVER
	/* Per-player practice cheat; never trusted from client state. */
	bool m_infiniteGroove;
	bool m_exDeathAwardPending;
	float m_exClashNext;
	string m_exHero;	/* server: hero whose EX meter this is */	/* server: next time a clash can pay EX */
	float m_exLaserCastEnd;
	int m_exLaserSavedMovetype;
	vector m_exLaserAim;
	/* Which EX move the shared cast timer above is winding up (EX_CAST_*). */
	int m_exCastKind;
	/* Magnum zoom: primary was let go since the zoom began (a fresh press fires) */
	bool m_exMagnumArmed;
	/* Vault cleave landing: no attacks or guard until this time. */
	float m_archCleaveRecoverEnd;
	/* Vagrant's EX Tether Knife and whether she has warped to it yet. */
	entity m_exTetherKnife;
	/* The EX tether field that already hit this player. */
	entity m_exSnareHitBy;	/* last tether field that took its 1 damage */
	int voted;
	int step;
	float m_timeUntilNextFootstep;

	int m_underwaterDamageDealt;
	float m_timeUnderwater;
	float m_timeUntilNextPainSFX;

	entity last_used;

	float pb_angle_delta;
	float pb_player_delta;
	vector pb_last_angles;

	int m_friendlyFireDamageDealt;

	/* combat-reaction state (server-authoritative; stiletto_combat.qc) */
	float m_stilettoInvulnEnd;
	float m_stilettoLastDamageTime;
	float m_stilettoArchBuffer;
	int m_stilettoIsArch;

	/* Non-selectable auxiliary melee entity (server-owned). */
	ncWeapon m_heroMeleeWeapon;

	/* Player-owned warpknife tool state (Vagrant). */
	entity m_heroWarpKnife;
	entity m_heroWarpTarget;
	vector m_heroWarpApproach;
	vector m_heroWarpSafeOrigin;
	float m_heroWarpRange;
	bool m_heroToolHeld;
	float m_heroWarpThrowTime;
	float m_heroWarpNextTime;
	float m_heroWarpPickupHoldStart;
	float m_heroWarpReloadEnd;

	bool m_heroGuardHeld;
	float m_heroGuardExpire;
	float m_heroGuardParryEnd;
	float m_heroGuardReleaseEnd;
	float m_heroActionNextTime;
	float m_heroMeleeNextTime;
#endif

	entity m_holdingEntity;
	NETWORKED_FLOAT(m_animBackend)

#ifdef CLIENT
	bool m_agInit;
	float m_agBodyYaw;
	float m_agTurnTimer;
	float m_agPeakSpeed;
	float m_agPeakTimer;
	float m_agLastWallSide;
	float m_agPrevWallJumpCd;
	/* Deadlock wall-jump burst/trail (UpdateDeadlockMoveFX) */
	float m_dlPrevWallJumpCd;
	float m_dlLastWallTime;
	vector m_dlLastWallNorm;
	float m_dlTrailEnd;
	vector m_dlTrailPrev;
	float m_dlRingTime0;
	float m_dlRingTime1;
	vector m_dlRingOrg0;
	vector m_dlRingOrg1;
	vector m_dlRingNorm0;
	vector m_dlRingNorm1;
	float m_dlRingRoll0;
	float m_dlRingRoll1;
	float m_dlRingSlot;
	float m_agPrevAirStallTime;
	bool m_agStallFlip;
	float m_agPrevHealth;
	bool m_agPrevOnGround;
	bool m_agPrevStunned;
	float m_agPrevBall;
	float m_agCleaveSpinAt;	/* client: when the Vault cleave's ball spin began */
	int m_agPrevArchSlam;
	float m_agPrevVelZ;
	float m_agPrevTop;
	float m_agPrevTopTime;
	float m_agPrevTopDelay;
	float m_agPrevMeleeHolster;
	float m_agPrevAirDodge;
	float m_agPrevAirStall;
	/* fullBodyGestures over an animgraph (ArchStiletto's axe swings) */
	float m_agGestureWeight;
	float m_agGestureFrame;
	float m_agGestureTime;
#endif

	virtual void Event_DrawWeapon(void);
	virtual void Event_FireWeapon(void);
	virtual void Event_ReloadWeaponStart(void);
	virtual void Event_ReloadWeapon(void);
	virtual void Event_ReloadWeaponEnd(void);
	virtual void Event_HolsterWeapon(void);

	nonvirtual void UpdatePlayerAnimation_Skeletal(float timelength);
	nonvirtual void UpdatePlayerAnimation_Goose(float timelength);
	nonvirtual void UpdatePlayerAnimation_Valve(float timelength);
#ifdef CLIENT
	nonvirtual void UpdatePlayerAnimGraph(float dt);
	nonvirtual void UpdateDeadlockMoveFX(void);
#endif
};

/* all potential SendFlags bits we can possibly send */
enumflags
{
	PLAYER_MODELINDEX,
	PLAYER_ORIGIN,
	PLAYER_ANGLES,
	PLAYER_VELOCITY,
	PLAYER_FLAGS,
	PLAYER_WEAPON,
	PLAYER_ITEMS,
	PLAYER_HEALTH,
	PLAYER_SIZE,
	PLAYER_MOVETYPE,
	PLAYER_PUNCHANGLE,
	PLAYER_VIEWZOOM,
	PLAYER_TIMINGS,
	PLAYER_VEHICLE,
	PLAYER_SPECTATE,
	PLAYER_AMMOTYPES,
	PLAYER_WEAPONFRAME,
	PLAYER_TOPFRAME,
	PLAYER_BOTTOMFRAME,
	PLAYER_STILETTO,
	PLAYER_HERO_ACTIONS,
	PLAYER_CUSTOMFIELDSTART,
};

.bool _isPlayer;
