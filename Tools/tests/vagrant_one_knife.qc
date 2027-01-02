/* Vagrant has one knife (sokky 2027-01-01, melee tweaks 2027-01-02).
 * Throw / warpknife send the knife away for 2 s (no throws meanwhile); the
 * melee still works while it is away, as the unarmed hit: 1 HP, short reach,
 * 0.8 s. With the knife: 2 HP, 1 s, backstab 2 s. A melee holds off the
 * throws for its cooldown. Warping to the warpknife brings the knife back. */
int okChecks;
int okFailures;
bool okRan;
class OKTarget : ncSurfacePropEntity {
    virtual void Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos);
};
void OKTarget::Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos)
{
    health -= decl.GetFloat("damage") * scale;
}
void OKExpect(bool ok, string label)
{
    print(sprintf("VAGRANT_ONEKNIFE_CHECK %s %s\n", ok ? "PASS" : "FAIL", label));
    okChecks++;
    if (!ok) okFailures++;
}
int OKThrowCount(void)
{
    int count = 0;
    for (entity e = world; (e = find(e, ::classname, "projectile_vagrant_throwknife")); ) count++;
    return count;
}
void OKAdvance(ncPlayer pl, ncWeaponVagrantKnife w, float dt)
{
    /* what pmove and the weapon's InputFrame do each input frame */
    time += dt;
    pl.m_heroMeleeCooldown = max(0, pl.m_heroMeleeCooldown - dt);
    pl.m_vagrantKnifeAway = max(0, pl.m_vagrantKnifeAway - dt);
    pl.m_timeUntilNextAttack = max(0, pl.m_timeUntilNextAttack - dt);
    pl.m_heroMeleeNextTime = 0;
    w.InputFrame();
}
OKTarget okTarget;
/* place the target dist ahead; facing away = backstab position */
void OKPlace(ncPlayer pl, float dist, bool facingAway)
{
    okTarget.health = 10;
    setorigin(okTarget, pl.origin + [dist, 0, 0]);
    okTarget.angles = facingAway ? [0,0,0] : [0,180,0];
    pl.v_angle = [0,0,0];
}
/* melee press; returns damage dealt, or -1 if no swing started */
float OKMelee(ncPlayer pl)
{
    float before = pl.m_heroMeleeCooldown;
    float hp = okTarget.health;
    HeroActions_MeleePress(pl);
    if (!(before <= 0 && pl.m_heroMeleeCooldown > 0)) return -1;
    return hp - okTarget.health;
}
void OKStick(ncPlayer pl, vector where)
{
    ncProjectile wk = (ncProjectile)pl.m_heroWarpKnife;
    wk.SetMovetype(MOVETYPE_NONE);
    wk.velocity = [0,0,0];
    setorigin(wk, where);
    wk.m_lastPlaneNormal = [0,0,1];
}
void OKWarpThrow(ncPlayer pl)
{
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
}
__wrap void StartFrame(void)
{
    prior();
    if (okRan || time < 2) return;
    okRan = true;
    float savedTime = time;
    float savedStep = input_timelength;
    float d;
    time = 100;
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = pl.declclass = "hero_vagrant";
    pl.flags |= FL_CLIENT;
    pl._UpdatePMoveVars();
    pl.MakePlayer();
    pl.health = pl.max_health = 4;
    setorigin(pl, [256,256,3072]);
    ncWeaponVagrantKnife weapon = (ncWeaponVagrantKnife)EntityDef_CreateClassname("weapon_vagrant_knife");
    weapon.SetOwner(pl);
    pl.m_activeWeapon = weapon;
    pl.m_itemList = weapon;
    weapon._SwitchedToCallback();
    okTarget = spawn(OKTarget);
    okTarget.health = okTarget.max_health = 10;
    okTarget.MakeVulnerable();
    okTarget.solid = SOLID_BBOX;
    setsize(okTarget, [-16,-16,-36], [16,16,36]);
    int n = OKThrowCount();

    /* 1. knife melee: 2 HP, 1 s, holds off both throws */
    OKPlace(pl, 80, false);
    d = OKMelee(pl);
    OKExpect(d == 2 && pl.m_heroMeleeCooldown == 1, sprintf("knife melee at 80u does 2 and starts 1 s (dmg %g cd %g)", d, pl.m_heroMeleeCooldown));
    OKExpect(fabs(HeroActions_VagrantKnifeWait(pl) - 1) < 0.001, "HUD knife wait shows the 1 s melee cooldown");
    OKAdvance(pl, weapon, 0.5);
    OKExpect(OKMelee(pl) == -1, "knife melee can't repeat inside 1 s");
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n, "throw is blocked during the melee cooldown");
    OKWarpThrow(pl);
    OKExpect(!pl.m_heroWarpKnife, "warpknife throw is blocked during the melee cooldown");
    OKAdvance(pl, weapon, 0.51);

    /* 2. throw: knife away 2 s, unarmed melee works meanwhile */
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n + 1, "throw is accepted once the melee cooldown ends");
    n = OKThrowCount();
    OKExpect(pl.m_vagrantKnifeAway == 2 && pl.m_heroMeleeCooldown == 0, "throw sends the knife away for 2 s and leaves melee free");
    OKExpect(fabs(HeroActions_VagrantKnifeWait(pl) - 2) < 0.001, "HUD knife wait shows the 2 s rearm");
    OKAdvance(pl, weapon, 0.1);
    OKWarpThrow(pl);
    OKExpect(!pl.m_heroWarpKnife, "warpknife throw is blocked while the knife is away");
    OKPlace(pl, 80, false);
    d = OKMelee(pl);
    OKExpect(d == 0 && fabs(pl.m_heroMeleeCooldown - 0.8) < 0.001, sprintf("unarmed melee swings at 0.8 s but can't reach 80u (dmg %g cd %g)", d, pl.m_heroMeleeCooldown));
    OKAdvance(pl, weapon, 0.5);
    OKPlace(pl, 40, false);
    OKExpect(OKMelee(pl) == -1, "unarmed melee can't repeat inside 0.8 s");
    OKAdvance(pl, weapon, 0.31);
    d = OKMelee(pl);
    OKExpect(d == 1, sprintf("unarmed melee at 40u does 1 (dmg %g)", d));
    OKAdvance(pl, weapon, 0.81);
    OKPlace(pl, 40, true);
    d = OKMelee(pl);
    OKExpect(d == 1 && fabs(pl.m_heroMeleeCooldown - 0.8) < 0.001, sprintf("unarmed hit from behind is no backstab: 1 HP, 0.8 s (dmg %g)", d));

    /* 3. knife back: backstab is lethal and starts 2 s */
    OKAdvance(pl, weapon, 0.81);
    OKExpect(pl.m_vagrantKnifeAway == 0 && HeroActions_VagrantArmed(pl), "knife is back 2 s after the throw");
    OKPlace(pl, 48, true);
    d = OKMelee(pl);
    OKExpect(okTarget.health <= 0 && pl.m_heroMeleeCooldown == 2, sprintf("armed backstab kills and starts 2 s (hp %g cd %g)", okTarget.health, pl.m_heroMeleeCooldown));
    OKAdvance(pl, weapon, 1.5);
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n, "throw is blocked during the backstab's 2 s");
    OKAdvance(pl, weapon, 0.51);

    /* 4. warpknife: knife away while out, unarmed melee; warping brings it back */
    OKWarpThrow(pl);
    OKExpect(pl.m_heroWarpKnife != __NULL__ && pl.m_vagrantKnifeAway == 2, "warpknife throw is accepted and sends the knife away");
    OKAdvance(pl, weapon, 0.6);
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n, "throw is blocked while the warpknife is out");
    OKPlace(pl, 40, false);
    d = OKMelee(pl);
    OKExpect(d == 1, sprintf("melee while the warpknife is out is the unarmed 1 HP hit (dmg %g)", d));
    OKAdvance(pl, weapon, 2.0);
    OKStick(pl, pl.origin + [300,0,0]);
    HeroActions_WarpknifeFrame(pl);
    OKExpect(pl.m_vagrantKnifeAway > 0, "the knife stays away (networked) while the warpknife is out");
    vector knifeAt = pl.m_heroWarpKnife.origin;
    OKWarpThrow(pl);
    OKExpect(!pl.m_heroWarpKnife && vlen(pl.origin - knifeAt) < 40, "warping to the knife still works");
    OKAdvance(pl, weapon, 0.11);
    OKExpect(!HeroActions_VagrantKnifeBusy(pl), "after the warp the throws are free again");
    OKPlace(pl, 80, false);
    d = OKMelee(pl);
    OKExpect(d == 2, sprintf("after the warp the knife is back in hand: 2 HP at 80u (dmg %g)", d));

    /* 5. warping inside the 2 s gives the knife back for melee but not throws */
    OKAdvance(pl, weapon, 1.01);
    pl.m_heroWarpNextTime = 0; pl.m_heroWarpReloadEnd = 0;
    OKWarpThrow(pl);
    OKAdvance(pl, weapon, 0.6);
    OKStick(pl, pl.origin + [200,0,0]);
    OKWarpThrow(pl);
    OKExpect(!pl.m_heroWarpKnife && HeroActions_VagrantArmed(pl), "warp at 0.6 s puts the knife back in hand");
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n && pl.m_vagrantKnifeAway > 0, "but the throw still waits out the 2 s");

    /* 6. other heroes are untouched */
    ncPlayer other = spawn(ncPlayer);
    other.classname = other.declclass = "hero_collier";
    other._UpdatePMoveVars();
    other.MakePlayer();
    HeroActions_VagrantKnifeSpend(other);
    HeroActions_VagrantMeleeSpend(other, true);
    OKExpect(other.m_heroMeleeCooldown == 0 && other.m_vagrantKnifeAway == 0
        && !HeroActions_VagrantKnifeBusy(other), "non-Vagrant heroes are not affected");

    time = savedTime;
    input_timelength = savedStep;
    print(sprintf("VAGRANT_ONEKNIFE_DONE %i checks %i failures\n", okChecks, okFailures));
    localcmd("quit\n");
}
