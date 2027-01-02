/*
 * Player-owned hero action router.
 */

var bool autocvar_hero_actions_debug = false;

/* Vagrant has one knife (sokky 2027-01-01/02). Throwing it (primary or
 * warpknife) sends it away for this long, in seconds: no throw or warpknife
 * throw until it is back, and the melee is the unarmed one meanwhile. */
var float autocvar_vagrant_knifeCooldown = 2.0f;
/* 1: while the warpknife is out (stuck or flying) the knife stays away too,
 * until Vagrant warps to it, picks it up or it despawns. */
var float autocvar_vagrant_oneKnifeOut = 1;
/* Melee with the knife in hand: damage, reach, and the shared cooldown it
 * starts (it also holds off the throws). A backstab starts 2 s instead. */
var float autocvar_vagrant_meleeDamage = 2.0f;
var float autocvar_vagrant_meleeCooldown = 1.0f;
/* Unarmed melee while the knife is away: damage, reach (the knife's is the
 * def's melee_range, 89), cooldown. It can't backstab. */
var float autocvar_vagrant_unarmedDamage = 1.0f;
var float autocvar_vagrant_unarmedRange = 44.0f;
var float autocvar_vagrant_unarmedCooldown = 0.8f;

#define HERO_GROOVE_DRIVE 0
#define HERO_GROOVE_EX    1
/* Boss Rage meter: the EX bar fed by damage taken (arch_install.qc). */
#define HERO_GROOVE_RAGE  2
#define HERO_DRIVE_PIP_COST 200
/* Groove Type (sokky 2027-01-02): each player picks EX or Drive after the
 * hero. EX fills over the set. Drive starts with all its charges and never
 * gets one back: groove_drive_charges (5) for the whole set, one per use of
 * the hero's EX move (Guard stays free). The pick is userinfo *groove, set
 * by "cmd groove_type ex|drive"; the charges left are userinfo *drive. */
var float autocvar_groove_drive_charges = 5;
/* 1: each hit blocked by Guard also costs a Drive charge (the old Drive) */
var float autocvar_groove_drive_guardCost = 0;
#define HERO_GUARD_PARRY_TIME (6.0f / 60.0f)
#define HERO_GUARD_RELEASE_TIME 0.75f
#define HERO_GUARD_OFF 0
#define HERO_GUARD_HELD 1
#define HERO_GUARD_PARRIED 2
#define HERO_GUARD_LINGER 3
#define HERO_GROOVE_ACTION_NONE 0
#define HERO_GROOVE_ACTION_DOUBLE_LASER 1
#define HERO_GROOVE_ACTION_EX_PULSE 2
#define HERO_GROOVE_ACTION_DRIVE_PULSE 3
/* ArchStiletto's Gauge Action: Rage Install started early by Shift release */
#define HERO_GROOVE_ACTION_RAGE_INSTALL 4
/* Per-hero EX moves, HeroEXActions.qc (sokky, 2027-01-01). */
#define HERO_GROOVE_ACTION_PIERCING_MAGNUM 5
#define HERO_GROOVE_ACTION_TETHER_KNIFE 6
#define HERO_GROOVE_ACTION_SEISMIC_VAULT 7
#define HERO_GROOVE_ACTION_PSYCHO_NOVA 8
#define HERO_GROOVE_ACTION_GRAVITY_WELL 9
/* Which move the shared EX cast timer (m_exLaserCastEnd) winds up. */
#define EX_CAST_DOUBLE_LASER 0
#define EX_CAST_MAGNUM 1
/* Move speed inside an EX snare (tether field, gravity well). Shared: the
 * client predicts it, so this is a define and not a cvar. */
#define EX_SNARE_MOVE_SCALE 0.5f
#define HERO_GROOVE_LABEL_TIME 1.0f

void HeroActions_Reset(entity player);
bool HeroActions_WarpMove(entity player);
void HeroActions_InputFrame(entity player, int currentButtons, int previousButtons);
void HeroActions_HeroToolPress(entity player);
void HeroActions_HeroToolRelease(entity player);
void HeroActions_MeleePress(entity player);
void HeroActions_EnsureMeleeWeapon(entity player);
void HeroActions_ClearMeleeWeapon(entity player);

/* Phase 4+ */
void HeroActions_ClearGuard(entity player);
void HeroActions_UpdateGuard(entity player);
void HeroActions_SetGuardHeld(entity player, bool held);
bool HeroActions_IsGuardActive(entity player);
bool HeroActions_InMovementAbility(entity player);
bool HeroActions_GuardLocked(entity player);
bool HeroActions_CanAttack(entity player);
bool HeroActions_VagrantKnifeBusy(entity player);
bool HeroActions_VagrantKnifeAway(entity player);
float HeroActions_VagrantKnifeWait(entity player);
void HeroActions_VagrantKnifeSpend(entity player);
void HeroActions_VagrantMeleeSpend(entity player, bool armed);
#ifdef SERVER
bool HeroActions_VagrantArmed(entity player);
#endif
float HeroActions_ApplyGuardDamageRules(entity victim, entity attacker, float damage, bool parryable);
void HeroActions_InitResources(entity player);
#ifdef SERVER
void HeroActions_FillEXOnDeath(entity player);
#ifdef SERVER
var float autocvar_groove_ex_onHit = 25;
var float autocvar_groove_ex_onClash = 25;
var float autocvar_groove_ex_onBlock = 10;
var float autocvar_groove_ex_onRoundLoss = 50;
var float autocvar_groove_ex_clashCooldown = 0.5;
void HeroActions_GainEX(entity player, float amount, string why);
void HeroActions_ClashEX(entity a, entity b);
#endif
#endif

/* Phase 5+ */
void HeroActions_CycleWeaponMode(entity player);

/* Phase 6+ */
void HeroActions_AddDrive(entity player, int amount);
bool HeroActions_SpendDrive(entity player, int amount);
void HeroActions_UpdateGauge(entity player, float delta);
float HeroActions_EXRegenRate(float distance);
void HeroActions_AddEX(entity player, int amount);
bool HeroActions_SpendEX(entity player, int amount);
bool HeroActions_CanUseAction(entity player, string actionId);
/* The hero's EX move: a full EX bar, or one Drive charge. */
bool HeroActions_GrooveReady(entity player);
bool HeroActions_SpendGroove(entity player);
void HeroActions_RefundGroove(entity player, float keep);
int HeroActions_DriveCharges(entity player);
#ifdef SERVER
void HeroActions_SetGrooveType(entity player, string type);
#endif
bool HeroEX_IsMove(string actionId);

/* Phase 7+ */
void HeroActions_RequestSlot(entity player, int slot, string context);

#ifdef CLIENT
/* CSQC: publish Drive/EX/guard for WebCore HUD (hud.dat has no ncPlayer). */
int Juliet_ChargePercent(float charge);
void HeroActions_PublishHud(entity player);
void HeroActions_WarpknifeGhostParse(void);
void GrooveSlowmo_Parse(void);
float GrooveSlowmo_DimAmount(void);
#endif

#ifdef SERVER
void HeroActions_WarpknifeGhost(entity player, vector dest);
void HeroActions_MarkGrooveAction(entity player, int kind);
void GrooveSlowmo_Start(entity user);
void GrooveSlowmo_ServerFrame(void);
void GrooveSlowmo_Init(void);
void HeroActions_RequestGrooveRelease(entity player);
bool HeroDoubleLaser_Fire(entity player);
void HeroDoubleLaser_UpdateCast(entity player);
void HeroDoubleLaser_Reset(entity player);
void HeroEX_Init(void);
bool HeroEX_Fire(entity player, string actionId);
void HeroEX_Reset(entity player);
void HeroEX_UpdateSnare(entity player);
void HeroEXMagnum_CastFrame(entity player);
bool HeroEXMagnum_Zoomed(entity player);
void HeroEXMagnum_Cancel(entity player, float keep);
void HeroEXMagnum_PreMove(entity player);
var float autocvar_ex_magnum_cancelKeep = 0.25f;
bool HeroEXMagnum_Launch(entity player);
bool HeroEXTether_Warp(entity player);
#endif
