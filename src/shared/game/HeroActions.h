/*
 * Player-owned hero action router.
 */

var bool autocvar_hero_actions_debug = false;

/* Vagrant has one knife (sokky 2027-01-01): the primary throw, the warpknife
 * throw and the melee each start this shared cooldown, in seconds, and none
 * of them can start while it runs. */
var float autocvar_vagrant_knifeCooldown = 2.0f;
/* 1: while the warpknife is out (stuck or flying), the throw and the melee
 * are blocked too, until Vagrant warps to it, picks it up or it despawns.
 * Warping to it and the wall cling kick and dash still work. */
var float autocvar_vagrant_oneKnifeOut = 1;

#define HERO_GROOVE_DRIVE 0
#define HERO_GROOVE_EX    1
/* Boss Rage meter: the EX bar fed by damage taken (arch_install.qc). */
#define HERO_GROOVE_RAGE  2
#define HERO_DRIVE_PIP_COST 200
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
void HeroActions_VagrantKnifeSpend(entity player);
float HeroActions_ApplyGuardDamageRules(entity victim, entity attacker, float damage, bool parryable);
void HeroActions_InitResources(entity player);
#ifdef SERVER
void HeroActions_FillEXOnDeath(entity player);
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

/* Phase 7+ */
void HeroActions_RequestSlot(entity player, int slot, string context);

#ifdef CLIENT
/* CSQC: publish Drive/EX/guard for WebCore HUD (hud.dat has no ncPlayer). */
int Juliet_ChargePercent(float charge);
void HeroActions_PublishHud(entity player);
void HeroActions_WarpknifeGhostParse(void);
#endif

#ifdef SERVER
void HeroActions_WarpknifeGhost(entity player, vector dest);
void HeroActions_MarkGrooveAction(entity player, int kind);
void HeroActions_RequestGrooveRelease(entity player);
bool HeroDoubleLaser_Fire(entity player);
void HeroDoubleLaser_UpdateCast(entity player);
void HeroDoubleLaser_Reset(entity player);
#endif
