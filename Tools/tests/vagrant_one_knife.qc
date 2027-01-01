/* Vagrant has one knife (sokky 2027-01-01): the primary throw, the warpknife
 * throw and the melee share one cooldown, and the throw and the melee wait
 * while the warpknife is out. Warping to the knife is not a knife use. */
int okChecks;
int okFailures;
bool okRan;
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
void OKAdvance(ncPlayer pl, float dt)
{
    /* what pmove does to the countdowns each input frame */
    time += dt;
    pl.m_heroMeleeCooldown = max(0, pl.m_heroMeleeCooldown - dt);
    pl.m_timeUntilNextAttack = max(0, pl.m_timeUntilNextAttack - dt);
}
bool OKMelee(ncPlayer pl)
{
    float before = pl.m_heroMeleeCooldown;
    HeroActions_MeleePress(pl);
    return (before <= 0 && pl.m_heroMeleeCooldown > 0);
}
void OKStick(ncPlayer pl, vector where)
{
    ncProjectile wk = (ncProjectile)pl.m_heroWarpKnife;
    wk.SetMovetype(MOVETYPE_NONE);
    wk.velocity = [0,0,0];
    setorigin(wk, where);
    wk.m_lastPlaneNormal = [0,0,1];
}
void OKClearKnife(ncPlayer pl)
{
    if (pl.m_heroWarpKnife) remove(pl.m_heroWarpKnife);
    pl.m_heroWarpKnife = __NULL__;
}
__wrap void StartFrame(void)
{
    prior();
    if (okRan || time < 2) return;
    okRan = true;
    float savedTime = time;
    float savedStep = input_timelength;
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
    weapon._SwitchedToCallback();
    int n = OKThrowCount();

    /* 1. throw first */
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n + 1, "primary throw is accepted when ready");
    n = OKThrowCount();
    OKExpect(pl.m_heroMeleeCooldown == 2 && pl.m_heroWarpReloadEnd == time + 2
        && pl.hudReloadEnd == time + 2, "throw starts the shared 2 s cooldown");
    OKAdvance(pl, 0.1);
    OKExpect(!OKMelee(pl), "melee is blocked right after a throw");
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
    OKExpect(!pl.m_heroWarpKnife, "warpknife throw is blocked right after a throw");
    OKAdvance(pl, 1.0);
    OKExpect(!OKMelee(pl), "melee still blocked 1.1 s after a throw");

    /* 2. melee first */
    OKAdvance(pl, 0.91);
    OKExpect(OKMelee(pl), "melee is accepted once the shared cooldown ends");
    OKExpect(pl.m_heroMeleeCooldown == 2 && pl.m_heroWarpReloadEnd == time + 2,
        "melee starts the same shared cooldown");
    OKAdvance(pl, 0.1);
    weapon.m_flReloadEnd = 0; weapon.m_weaponClip = weapon.m_weaponClipSize;
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n, "throw is blocked right after a melee");
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
    OKExpect(!pl.m_heroWarpKnife, "warpknife throw is blocked right after a melee");
    OKAdvance(pl, 0.6);
    OKExpect(!OKMelee(pl), "melee cannot repeat at its old 0.5 s rate");

    /* 3. warpknife first */
    OKAdvance(pl, 1.31);
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
    OKExpect(pl.m_heroWarpKnife != __NULL__, "warpknife throw is accepted once the cooldown ends");
    OKExpect(pl.m_heroMeleeCooldown == 2 && pl.hudReloadEnd == time + 2,
        "warpknife throw starts the same shared cooldown");
    OKAdvance(pl, 0.1);
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n, "throw is blocked right after a warpknife throw");
    OKExpect(!OKMelee(pl), "melee is blocked right after a warpknife throw");
    OKAdvance(pl, 2.0);
    OKStick(pl, pl.origin + [300,0,0]);
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n, "throw stays blocked while the warpknife is out");
    OKExpect(!OKMelee(pl), "melee stays blocked while the warpknife is out");
    vector knifeAt = pl.m_heroWarpKnife.origin;
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
    OKExpect(!pl.m_heroWarpKnife && vlen(pl.origin - knifeAt) < 40,
        "warping to the knife still works after the cooldown");
    OKExpect(pl.m_heroMeleeCooldown == 0, "the warp itself is not a knife use");
    OKAdvance(pl, 0.1);
    OKExpect(OKMelee(pl), "melee is back once the warpknife is used");

    /* 4. warp right after the warpknife sticks, inside the shared cooldown */
    OKAdvance(pl, 2.01);
    pl.m_heroWarpNextTime = 0; pl.m_heroWarpReloadEnd = 0;
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
    OKExpect(pl.m_heroWarpKnife != __NULL__, "second warpknife throw accepted");
    OKAdvance(pl, 0.6);
    OKStick(pl, pl.origin + [200,0,0]);
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
    OKExpect(!pl.m_heroWarpKnife, "warp works 0.6 s after the throw, inside the cooldown");
    OKExpect(!OKMelee(pl), "but the shared cooldown from the throw still blocks melee");

    /* 5. vagrant_oneKnifeOut 0: a stuck warpknife does not hold the knife */
    cvar_set("vagrant_oneKnifeOut", "0");
    OKAdvance(pl, 2.01);
    pl.m_heroWarpNextTime = 0; pl.m_heroWarpReloadEnd = 0;
    HeroActions_WarpknifePress(pl); HeroActions_WarpknifeRelease(pl);
    OKAdvance(pl, 2.01);
    OKStick(pl, pl.origin + [300,0,0]);
    OKExpect(OKMelee(pl), "with vagrant_oneKnifeOut 0 melee works while the warpknife is out");
    OKClearKnife(pl);
    cvar_set("vagrant_oneKnifeOut", "1");

    /* 6. vagrant_knifeCooldown sets the length */
    cvar_set("vagrant_knifeCooldown", "0.75");
    OKAdvance(pl, 2.01);
    weapon.m_flReloadEnd = 0; weapon.m_weaponClip = weapon.m_weaponClipSize;
    OKExpect(OKMelee(pl) && pl.m_heroMeleeCooldown == 0.75, "vagrant_knifeCooldown 0.75 shortens the shared cooldown");
    OKAdvance(pl, 0.76);
    weapon.PrimaryAttack();
    OKExpect(OKThrowCount() == n + 1, "throw accepted after the shorter cooldown");
    cvar_set("vagrant_knifeCooldown", "2");

    /* 7. other heroes are untouched */
    ncPlayer other = spawn(ncPlayer);
    other.classname = other.declclass = "hero_collier";
    other._UpdatePMoveVars();
    other.MakePlayer();
    HeroActions_VagrantKnifeSpend(other);
    OKExpect(other.m_heroMeleeCooldown == 0 && !HeroActions_VagrantKnifeBusy(other), "non-Vagrant heroes are not affected");

    time = savedTime;
    input_timelength = savedStep;
    print(sprintf("VAGRANT_ONEKNIFE_DONE %i checks %i failures\n", okChecks, okFailures));
    localcmd("quit\n");
}
