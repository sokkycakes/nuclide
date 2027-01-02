/* Native VM regression against the real Guard and projectile damage paths. */
int parryChecks;
int parryPainCalls;
bool parryLastShotEligible;
class ParryTestPlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
    virtual void Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos);
};
void ParryTestPlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {
    parryPainCalls++;
}
void ParryTestPlayer::Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos) {
    parryLastShotEligible = decl.GetBool("guardParry");
    super::Damage(inflictor, attacker, decl, scale, dir, pos);
}
static void ParryExpect(bool result, string label) {
    if (!result) error(strcat("GUARD_PARRY_FAIL: ", label));
    parryChecks++;
}
static void ParryRaise(ncPlayer pl) {
    HeroActions_ClearGuard(pl);
    pl.m_julietDashRecovery = 0;
    /* A hit on an empty guard stuns (Guard Break); start each raise clean. */
    pl.m_stilettoPunishState = 0;
    pl.m_stilettoPunishTime = 0;
    pl.m_heroGuardHP = 2;
    pl.m_heroGuardHPMax = 2;
    pl.m_drive = 1000;
    pl.m_driveMax = 1000;
    pl.m_heroGrooveType = HERO_GROOVE_DRIVE;
    /* these checks are of the old Drive, where Guard blocks cost charges */
    autocvar_groove_drive_guardCost = 1;
    HeroActions_SetGuardHeld(pl, true);
}
static void ParryShot(ParryTestPlayer pl, entity attacker, string projectileDef, bool eligible) {
    ncProjectile shot = spawn(ncProjectile);
    shot.declclass = projectileDef;
    shot.owner = attacker;
    shot.m_eMultiTarget = pl;
    shot.m_iMultiValue = 4;
    shot.m_flDmgMultiplier = 1;
    shot._ApplyDamage();
    ParryExpect(parryLastShotEligible == eligible, strcat("projectile classification: ", projectileDef));
    shot.Destroy();
}
static void ParryRun(void) {
    float savedTime = time;
    time = 32;
    ParryTestPlayer pl = spawn(ParryTestPlayer);
    pl.health = pl.max_health = 10;
    pl.MakeVulnerable();
    pl.v_angle = '0 0 0';
    /* Prime the engine math cache before its first zero-angle query. */
    anglesToForward('0 1 0');
    pl.origin = '0 0 128';
    ncPlayer attacker = spawn(ncPlayer);
    attacker.origin = '128 0 128';
    ParryRaise(pl);
    ParryExpect(fabs(pl.m_heroGuardParryEnd - time - 0.1) < 0.00001, "six frames at 60 Hz");
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 0, "immediate bullet fully absorbed");
    ParryExpect(pl.m_heroGuardHP == 2 && pl.m_drive == 1000, "perfect parry costs no guard HP or Drive");
    ParryExpect(!HeroActions_CanAttack(pl), "held guard still blocks attacks after parry");
    float deadline = pl.m_heroGuardParryEnd;
    time = deadline;
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 0, "inclusive six-frame boundary");
    HeroActions_SetGuardHeld(pl, true);
    ParryExpect(pl.m_heroGuardParryEnd == deadline, "heartbeat does not reopen window");
    time += 0.001;
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 0, "late bullet uses regular guard");
    ParryExpect(pl.m_heroGuardHP == 1 && pl.m_drive == 800, "late hit consumes ordinary resources");
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 10, false) == 0, "ten damage hit costs final guard point and is fully blocked");
    ParryExpect(pl.m_heroGuardHP == 0 && pl.m_drive == 600, "two hits spend two guard points and Drive pips");
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 10, false) == 0
        && pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK, "third hit on an empty guard is a Guard Break");
    ParryRaise(pl);
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 0.5, false) == 0 && pl.m_heroGuardHP == 1, "fractional damage still costs one guard point");
    ParryRaise(pl);
    pl.m_heroGuardHP = pl.m_drive = 0;
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 50, true) == 0, "empty pools can perfect-parry");
    attacker.origin = '-128 0 128';
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 4, "rear shots bypass parry");
    attacker.origin = '128 0 128';
    HeroActions_SetGuardHeld(pl, false);
    ParryExpect(!pl.m_heroGuardState && !pl.m_heroGuardHeld && pl.m_heroGuardParryEnd == 0, "release clears guard immediately");
    ParryExpect(HeroActions_CanAttack(pl), "release allows immediate counterattack");
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 4, "release ends protection");
    ParryRaise(pl);
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, false) == 0, "unmarked environmental hits retain ordinary guard");
    HeroActions_ClearGuard(pl);
    pl.m_julietDashRecovery = 0.2;
    HeroActions_SetGuardHeld(pl, true);
    ParryExpect(!pl.m_heroGuardState && pl.m_heroGuardParryEnd == 0, "dash recovery cannot open parry");
    ParryRaise(pl);
    time = pl.m_heroGuardExpire + 0.01;
    HeroActions_InputFrame(pl, 0, 0);
    ParryExpect(!pl.m_heroGuardState && pl.m_heroGuardParryEnd == 0, "lost-release heartbeat expiry clears parry");
    ParryRaise(pl);
    HeroActions_InitResources(pl);
    ParryExpect(!pl.m_heroGuardState && pl.m_heroGuardParryEnd == 0, "respawn clears parry");

    /* Normal release is active guard for 0.75s, including its attack lock. */
    ParryRaise(pl);
    time += 0.2;
    HeroActions_SetGuardHeld(pl, false);
    float releaseEnd = time + 0.75;
    ParryExpect(pl.m_heroGuardState == HERO_GUARD_LINGER && pl.m_heroGuardReleaseEnd == releaseEnd, "normal release begins 0.75s linger");
    ParryExpect(!HeroActions_CanAttack(pl), "linger blocks counterattack without a perfect parry");
    time += 0.1;
    HeroActions_SetGuardHeld(pl, false);
    ParryExpect(pl.m_heroGuardReleaseEnd == releaseEnd, "duplicate release cannot extend linger");
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 0, "linger still absorbs ordinary damage");
    time = releaseEnd - 0.001;
    ParryExpect(HeroActions_IsGuardActive(pl), "guard remains active just before linger expires");
    time = releaseEnd;
    ParryExpect(HeroActions_CanAttack(pl) && !pl.m_heroGuardState, "exact linger deadline unlocks attacks without input tick");
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 4, "expired linger cannot block damage");

    ParryRaise(pl);
    deadline = pl.m_heroGuardParryEnd;
    HeroActions_SetGuardHeld(pl, false);
    HeroActions_SetGuardHeld(pl, true);
    ParryExpect(pl.m_heroGuardParryEnd == deadline && pl.m_heroGuardState == HERO_GUARD_HELD, "re-press while active does not reopen parry");
    time += 0.101;
    HeroActions_SetGuardHeld(pl, false);
    HeroActions_SetGuardHeld(pl, true);
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 0, "release/re-press cannot farm new parry windows");

    ParryRaise(pl);
    HeroActions_SetGuardHeld(pl, false);
    time += 0.05;
    ParryExpect(HeroActions_ApplyGuardDamageRules(pl, attacker, 4, true) == 0, "released tap can still parry within first six frames");
    ParryExpect(pl.m_heroGuardHP == 2 && pl.m_drive == 1000, "tap parry is free");
    ParryExpect(!pl.m_heroGuardState && HeroActions_CanAttack(pl), "perfect tap cancels linger and allows immediate counterattack");

    /* Real projectile dictionary -> real Player::Damage. */
    ParryRaise(pl);
    ParryShot(pl, attacker, "projectile_shotgun", true);
    ParryShot(pl, attacker, "projectile_nail", true);
    ParryShot(pl, attacker, "projectile_supernail", true);
    ParryShot(pl, attacker, "projectile_collier", true);
    ParryShot(pl, attacker, "projectile_juliet_min", true);
    ParryShot(pl, attacker, "projectile_juliet_mid", true);
    ParryShot(pl, attacker, "projectile_juliet_near", true);
    ParryShot(pl, attacker, "projectile_juliet_full", true);
    ParryShot(pl, attacker, "projectile_motionblue_slug", true);
    ParryExpect(pl.health == 10 && pl.m_heroGuardHP == 2 && pl.m_drive == 1000, "actual shots preserve health and resources");
    ParryExpect(parryPainCalls == 0 && pl.m_stilettoInvulnEnd == 0, "no pain or damage invulnerability on parry");
    HeroActions_SetGuardHeld(pl, false);
    ParryShot(pl, attacker, "projectile_juliet_full", true);
    ParryExpect(pl.health == 6 && parryPainCalls == 1, "same shot damages after release");
    pl.m_stilettoInvulnEnd = 0;
    ParryRaise(pl);
    ParryShot(pl, attacker, "projectile_rocket", false);
    ParryExpect(pl.health == 6 && pl.m_heroGuardHP == 1, "rocket direct hit is not a bullet parry");
    /* Real melee implementations and radius-damage API, without bullet tags. */
    pl.health = 10;
    pl.m_stilettoInvulnEnd = 0;
    ParryRaise(pl);
    ncWeaponBaseMelee melee = spawn(ncWeaponBaseMelee);
    melee.owner = attacker;
    melee.declclass = "hero_collier_melee";
    melee.ApplyMeleeDamage(pl, pl.origin, '-1 0 0');
    ParryExpect(parryLastShotEligible && pl.m_heroGuardState == HERO_GUARD_PARRIED, "base melee triggers perfect parry");
    ParryExpect(pl.health == 10 && pl.m_heroGuardHP == 2 && pl.m_drive == 1000, "melee parry preserves health and resources");
    melee.Destroy();
    ncWeaponVagrantMelee knife = spawn(ncWeaponVagrantMelee);
    knife.owner = attacker;
    knife.declclass = "hero_vagrant_melee";
    ParryRaise(pl);
    HeroActions_SetGuardHeld(pl, false);
    knife.ApplyMeleeDamage(pl, pl.origin, '-1 0 0');
    ParryExpect(parryLastShotEligible && !pl.m_heroGuardState && pl.health == 10, "Vagrant melee parry clears released guard");
    knife.Destroy();

    ParryRaise(pl);
    entity start = find(world, ::classname, "info_player_start");
    ParryExpect(start != world, "splash fixture has a valid map spawn");
    setorigin(pl, start.origin + '0 0 32');
    attacker.origin = pl.origin + '128 0 0';
    combat.RadiusDamage(pl.WorldSpaceCenter(), 64, 4, 4, attacker, "damage_motionblueSplash");
    ParryExpect(parryLastShotEligible && pl.m_heroGuardState == HERO_GUARD_PARRIED, "splash API triggers perfect parry");
    ParryExpect(pl.health == 10 && pl.m_heroGuardHP == 2 && pl.m_drive == 1000, "splash parry preserves health and resources");
    HeroActions_SetGuardHeld(pl, false);
    ParryExpect(HeroActions_CanAttack(pl), "splash parry allows immediate release counterattack");
    combat.RadiusDamage(pl.WorldSpaceCenter(), 64, 4, 4, attacker, "damage_motionblueSplash");
    ParryExpect(pl.health == 6, "real splash damages after perfect guard clears");
    HeroActions_ClearGuard(pl);
    float levels[] = {0.0, 0.249, 0.25, 0.549, 0.55, 0.85, 1.0};
    float cooldowns[] = {0.5, 0.5, 1.0, 1.0, 1.7, 1.7, 1.7};
    for (int i = 0; i < 7; i++) {
        pl.m_timeUntilNextAttack = 0;
        pl.m_julietCharging = 1;
        pl.m_julietChargeLevel = levels[i];
        ParryExpect(Juliet_ChargePress(pl), "Juliet fires charged shot");
        ParryExpect(fabs(pl.m_timeUntilNextAttack - cooldowns[i]) < 0.0001, "Juliet cooldown matches fired charge tier");
        ParryExpect(!Juliet_ChargePress(pl), "Juliet cannot restart charge during cooldown");
    }
    pl.Destroy();
    attacker.Destroy();
    time = savedTime;
    print(sprintf("GUARD_PARRY_PASS: %i native assertions\n", parryChecks));
    localcmd("quit\n");
}
bool parryRan;
__wrap void StartFrame(void) {
    prior();
    if (!parryRan && time > 2) {
        parryRan = true;
        ParryRun();
    }
}
