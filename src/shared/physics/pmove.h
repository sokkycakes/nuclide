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

.float waterlevel;
.float watertype;
.float maxspeed;
.vector view_ofs;
int trace_endcontentsi;
.vector m_pmoveBaseVelocity;
.entity groundentity;


/** @defgroup pmove Player Movement
    @brief Physics routine for complex, moving characters.
    @ingroup shared

@{
*/

typedef enum
{
	WATERLEVEL_OUTSIDE,
	WATERLEVEL_KNEE,
	WATERLEVEL_CHEST,
	WATERLEVEL_SUBMERGED
} waterlevel_t;


/** This class networks pmove related variables to each client. */
class
ncPMoveVars:ncEntity
{
public:
	void ncPMoveVars(void);

	NETWORKED_FLOAT(g_gravity)
	NETWORKED_FLOAT(pm_accelerate)
	NETWORKED_FLOAT(pm_airaccelerate)
	NETWORKED_FLOAT(pm_airstepsize)
	NETWORKED_FLOAT(pm_boxcenter)
	NETWORKED_FLOAT(pm_boxwidth)
	NETWORKED_FLOAT(pm_crouchheight)
	NETWORKED_FLOAT(pm_crouchspeed)
	NETWORKED_FLOAT(pm_crouchviewheight)
	NETWORKED_FLOAT(pm_edgefriction)
	NETWORKED_FLOAT(pm_friction)
	NETWORKED_FLOAT(pm_gravity)
	NETWORKED_FLOAT(pm_jumpheight)
	NETWORKED_FLOAT(pm_maxviewpitch)
	NETWORKED_FLOAT(pm_minviewpitch)
	NETWORKED_FLOAT(pm_noclipaccelerate)
	NETWORKED_FLOAT(pm_noclipspeed)
	NETWORKED_FLOAT(pm_normalheight)
	NETWORKED_FLOAT(pm_normalviewheight)
	NETWORKED_FLOAT(pm_nospeedcap)
	NETWORKED_FLOAT(pm_proneheight)
	NETWORKED_FLOAT(pm_pronespeed)
	NETWORKED_FLOAT(pm_proneviewheight)
	NETWORKED_FLOAT(pm_runspeed)
	NETWORKED_FLOAT(pm_runfiring)
	NETWORKED_FLOAT(pm_stamina)
	NETWORKED_FLOAT(pm_staminarate)
	NETWORKED_FLOAT(pm_staminathreshold)
	NETWORKED_FLOAT(pm_stepsize)
	NETWORKED_FLOAT(pm_stopspeed)
	NETWORKED_FLOAT(pm_walkspeed)
	NETWORKED_FLOAT(pm_wateraccelerate)
	NETWORKED_FLOAT(pm_waterjumpheight)

	/** Returns the standing player collision box mins. Calculated from pm_normalheight. */
	nonvirtual vector GetStandingMins(void);
	/** Returns the standing player collision box maxs. */
	nonvirtual vector GetStandingMaxs(void);
	/** Returns the standing player view offset. Calculated from pm_normalviewheight and pm_boxcenter. */
	nonvirtual vector GetStandingViewOffset(void);
	/** Returns the crouching/ducked player collision box mins. */
	nonvirtual vector GetCrouchMins(void);
	/** Returns the crouching/ducked player collision box maxs. */
	nonvirtual vector GetCrouchMaxs(void);
	/** Returns the crouching/ducked player view offset. Calculated from pm_crouchviewheight and pm_boxcenter. */
	nonvirtual vector GetCrouchViewOffset(void);
	/** Returns the prone player collision box maxs. */
	nonvirtual vector GetProneMins(void);
	/** Returns the prone player collision box maxs. */
	nonvirtual vector GetProneMaxs(void);
	/** Returns the prone player view offset. Calculated from pm_proneviewheight and pm_boxcenter. */
	nonvirtual vector GetProneViewOffset(void);

#ifdef SERVER
	virtual void Save(float);
	virtual void Restore(string,string);
	virtual void RestoreComplete(void);
	virtual void EvaluateEntity(void);
	virtual bool SendEntity(entity, float);
#endif

#ifdef CLIENT
	virtual void ReceiveEntity(float, float);
#endif

private:
	nonvirtual void Refresh(void);
	nonvirtual void UpdateBoundingBoxes(void);
	nonvirtual void LinkToEntity(string declClass);

	vector m_vecStandingMins;
	vector m_vecStandingMaxs;
	vector m_vecCrouchMins;
	vector m_vecCrouchMaxs;
	vector m_vecProneMins;
	vector m_vecProneMaxs;
	vector m_vecNormalViewOffset;
	vector m_vecCrouchViewOffset;
	vector m_vecProneViewOffset;
	string m_defLink;
};

/** The global, shared object containing all currently valid pmove parameters. */
ncPMoveVars g_pmoveVars;
ncDict g_waterDecl;
ncDict g_slimeDecl;
ncDict g_lavaDecl;
ncDict g_fallDamageDecl;
var float g_punchDecayRate = 4;
ncDict g_goombaStompDecl;
ncDict g_waterDamageDecl;
ncDict g_slimeDamageDecl;
ncDict g_lavaDamageDecl;

void GoombaStomp_Init(void);
void GoombaStomp_OnTouch(entity stomper, entity other);
void GoombaStomp_PostMove(entity e, float fallSpeed);

/* Archstiletto boss piledrive (arch_piledrive.qc). Phases of ncPlayer.m_archSlam. */
#define ARCH_SLAM_NONE				0
#define ARCH_SLAM_RISE				1
#define ARCH_SLAM_PLUNGE			2
#define ARCH_SLAM_HOP_SPEED			380.0f	/* upward kick on the grab */
#define ARCH_SLAM_PLUNGE_SPEED		1500.0f	/* forced downward speed after the apex */
#define ARCH_SLAM_RADIUS			320.0f	/* shockwave reach from the impact point */
#define ARCH_SLAM_KNOCKBACK			900.0f	/* horizontal launch at the centre */
#define ARCH_SLAM_KNOCKBACK_UP		320.0f	/* upward launch at the centre */
#define ARCH_SLAM_TIMEOUT			2.5f	/* let go if the hold never lands */
#define ARCH_SLAM_CARRY_FORWARD		40.0f	/* victim offset ahead of the boss hull */
#define ARCH_SLAM_CARRY_UP			8.0f
#define ARCH_SLAM_PROBE				24.0f	/* grab probe along the lunge path */
void ArchSlam_Init(void);
void ArchSlam_OnTouch(entity mover, entity hitEnt);
void ArchSlam_PreMove(entity pl);
void ArchSlam_PostMove(entity pl);
void ArchChallengers_UpdateCollision(entity pl);

/* Archstiletto boss Installs (arch_install.qc). ncPlayer.m_archInstall kinds
 * and the m_archInstallMode countdown selection. */
#define ARCH_INSTALL_NONE			0
#define ARCH_INSTALL_RAGE			1
#define ARCH_INSTALL_VANISH			2
#define ARCH_INSTALL_MODE_RAGE		0
#define ARCH_INSTALL_MODE_VANISH	1
#define ARCH_RAGE_PER_DAMAGE		3.0f	/* Rage meter points per HP of damage taken */
#define ARCH_RAGE_MANUAL_MIN		50.0f	/* Gauge Action may start Rage from here */
#define ARCH_RAGE_AUTO_TIME			15.0f	/* full-meter activation */
#define ARCH_RAGE_MANUAL_TIME		5.0f	/* early Gauge Action activation */
#define ARCH_RAGE_MOVE_SCALE		1.25f
#define ARCH_RAGE_ATTACK_SPEED		2.0f
#define ARCH_VANISH_HEALTH			3.0f	/* a hit leaving the boss alive BELOW this (1-2 HP) starts Vanish; landing on it or killing does not */
#define ARCH_VANISH_TIME			10.0f	/* impervious window; the boss dies after */
#define ARCH_VANISH_ATTACK_SPEED	1.2f
#define ARCH_VANISH_LUNGE_CHARGE	2.0f
bool ArchInstall_IsBoss(entity pl);
float ArchInstall_MoveScale(entity pl);
float ArchInstall_AttackSpeed(entity pl);
float ArchInstall_LungeChargeScale(entity pl);
#ifdef SERVER
void ArchInstall_Respawn(entity pl);
void ArchInstall_Clear(entity pl);
void ArchInstall_InputFrame(entity pl, int currentButtons, int previousButtons);
bool ArchInstall_GrooveRelease(entity pl);
void ArchInstall_OnDamaged(entity pl, float damagePoints);
bool ArchInstall_Impervious(entity pl, ncDict damageDecl);
bool ArchInstall_LethalAttacker(entity attacker);
void ArchInstall_ServerFrame(entity pl);
#endif

#define STILETTO_GRAPPLE_HOOK_SPEED_QUAKE	(40.0f * 39.37008f)

/* Archstiletto lunge tunables (playtest bands from origin requirements). */
#define STILETTO_LUNGE_LAUNCH_AIR		2
#define STILETTO_LUNGE_CHARGE_TIME		1.125f
#define STILETTO_LUNGE_MIN_STRENGTH		0.25f
#define STILETTO_LUNGE_COOLDOWN			1.5f
#define STILETTO_LUNGE_MOVE_SCALE		0.75f
#define STILETTO_LUNGE_IMPULSE_MIN		380.0f
#define STILETTO_LUNGE_IMPULSE_MAX		920.0f

/* Quick lunge (right click while standing): a fixed, fast hop with some lift
 * that runs out of speed early, so it covers mid range only. On flat ground
 * it travels about 300u (0.2s at 860u/s, then the rest of a ~0.6s arc at
 * 300u/s). Crouching charges the full lunge instead (see WeaponArchstiletto). */
#define STILETTO_LUNGE_LAUNCH_QUICK		3
#define STILETTO_LUNGE_FLIGHT_QUICK		2
#define STILETTO_LUNGE_QUICK_SPEED		860.0f
#define STILETTO_LUNGE_QUICK_LIFT		240.0f
#define STILETTO_LUNGE_QUICK_TIME		0.2f
#define STILETTO_LUNGE_QUICK_CARRY		300.0f
#define STILETTO_LUNGE_QUICK_COOLDOWN	1.5f

/* Fixed damage the boss takes from Vagrant backstabs and goomba stomps. */
#define STILETTO_BOSS_BACKSTAB_DAMAGE	12

/** Called by Nuclide. Sets up g_pmoveVars. */
void PMove_Init(void);

bool Stiletto_WallStickActive(entity pl, int buttons, vector moveWish);
void Stiletto_ApplyMoveTuning(entity pl);
float Stiletto_GrapplePullSpeed(void);
float Stiletto_GrappleMaxRange(entity pl);
void Stiletto_Grapple_CheckFlyingMiss(entity pl);
void Stiletto_GrappleHop(entity pl);
void Stiletto_Server_GrappleRecharge(entity pl);
void Stiletto_ParryWindow(entity pl);
void Stiletto_UpdateWallState(entity pl, vector moveWish);
void Stiletto_OnPhysicsStart(entity pl);
void Stiletto_PmGunjumpAir(entity pl, int curButtons, vector moveWish);
bool Juliet_ChargePress(entity player);
void Juliet_ChargePMove(entity player);
void Juliet_ChargeReset(entity player);
void Juliet_ChargeStore(entity player);
bool Juliet_OrbCapReached(entity player);
bool Juliet_ChargeBank(entity player);
void Juliet_ToolPress(entity player, vector move);
string Juliet_MeleeDef(entity player);
void Juliet_MeleeConsume(entity player);
void Stiletto_WallJump(entity pl, int curButtons);
void Stiletto_WallSlidePostMove(entity pl);
bool Stiletto_WallMoves_PreMove(entity pl, int curButtons, vector moveWish);
void Stiletto_WallMoves_PostMove(entity pl);
void Stiletto_WallMoves_Clear(entity pl);
void Stiletto_EndPhysicsFrame(entity pl, int curButtons);
void Stiletto_Lunge_PreMove(entity pl);
void Stiletto_Lunge_PostMove(entity pl);
void Stiletto_Lunge_RequestLaunch(entity pl, float strength);
void Stiletto_Lunge_Clear(entity pl);
void Stiletto_Combat_MarkTool(entity pl);
#ifdef SERVER
bool Stiletto_Combat_GuardBreak(entity pl);
#endif
void Archstiletto_AbilityPress(entity pl);
void Archstiletto_AbilityRelease(entity pl);
void Archstiletto_CrouchChargeFrame(entity pl);
#ifdef SERVER
void ArchSlam_Release(entity pl);
void Stiletto_FireGrapple(entity pl);
void Stiletto_ReleaseGrapple(entity pl);
#endif
void Stiletto_PredReplayCheck(entity pl);

void PMoveCustom_RunPlayerPhysics(entity);
void PMoveCustom_RunCrouchPhysics(entity);

/** @} */ // end of pmove
