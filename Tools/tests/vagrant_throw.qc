/* Exercise the real primary callback, cooldown, idle and ALT interruption. */
int nataThrowChecks;
int nataThrowFailures;
bool nataThrowRan;
class ColdSteelTarget : ncSurfacePropEntity {
    bool blockDamage;
    virtual void Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos);
};
void ColdSteelTarget::Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos)
{
    if (!blockDamage) health -= decl.GetFloat("damage") * scale;
}
void NataThrowExpect(bool ok, string label)
{
    print(sprintf("VAGRANT_THROW_CHECK %s %s\n", ok ? "PASS" : "FAIL", label));
    nataThrowChecks++;
    if (!ok) nataThrowFailures++;
}
int NataProjectileCount(void)
{
    int count = 0;
    for (entity e = world; (e = find(e, ::classname, "projectile_vagrant_throwknife")); ) count++;
    return count;
}
__wrap void StartFrame(void)
{
    prior();
    if (nataThrowRan || time < 2) return;
    nataThrowRan = true;
    float savedTime = time;
    float savedStep = input_timelength;
    int savedButtons = input_buttons;
    time = 100;
    ncPlayer pl = spawn(ncPlayer);
    pl.declclass = pl.classname = "hero_vagrant";
    pl.health = pl.max_health = 4;
    pl.origin = [256,256,3072];
    pl.SetModel(pl.GetDefString("model"));
    pl.RefreshPlayerAnimations();
    pl.m_pmoveVars = spawn(ncPMoveVars);
    ncWeaponVagrantKnife weapon = (ncWeaponVagrantKnife)EntityDef_CreateClassname("weapon_vagrant_knife");
    weapon.SetOwner(pl);
    pl.m_activeWeapon = weapon;
    weapon._SwitchedToCallback();
    NataThrowExpect(pl.m_timeUntilNextAttack == 0, "equip remains immediately ready");
    float clip = frameforname(weapon.m_viewModel, "throw");
    float idleClip = weapon.GetSubDefActVM(weapon.m_primaryFireInfo, "idle", weapon.m_viewModel);
    NataThrowExpect(clip == 8 && frameduration(weapon.m_viewModel, clip) > .9
        && frameduration(weapon.m_viewModel, clip) < 1.1, "one-second throw clip loads");
    NataThrowExpect(weapon.GetSubDefActVM(weapon.m_primaryFireInfo, "fire", weapon.m_viewModel) == clip,
        "primary resolves the appended throw clip");
    int before = NataProjectileCount();
    weapon.PrimaryAttack();
    NataThrowExpect(NataProjectileCount() == before + 1, "accepted primary launches one projectile");
    NataThrowExpect(pl.m_weaponAnimSequence == clip && pl.m_weaponAnimTime == 0,
        "accepted primary starts throw from zero");
    NataThrowExpect(weapon.m_flReloadEnd == time + 2 && pl.hudReloadEnd == weapon.m_flReloadEnd,
        "two-second projectile cooldown and HUD remain unchanged");
    NataThrowExpect(pl.m_timeUntilNextIdle == 2 && pl.m_timeUntilNextAttack == 0,
        "animation holds through rearm without adding an attack lock");
    ncProjectile projectile = (ncProjectile)find(world, ::classname, "projectile_vagrant_throwknife");
    NataThrowExpect(projectile && projectile.movetype == MOVETYPE_TOSS && projectile.gravity == 1,
        "throw retains its existing arc physics");
    pl.m_weaponAnimTime = .25;
    time += .1;
    for (int i = 0; i < 10; i++) weapon.PrimaryAttack();
    NataThrowExpect(NataProjectileCount() == before + 1,
        "held primary cannot duplicate a projectile during cooldown");
    NataThrowExpect(pl.m_weaponAnimSequence == clip && pl.m_weaponAnimTime == .25,
        "held primary does not restart the throw animation");
    weapon.Release();
    NataThrowExpect(pl.m_weaponAnimSequence == clip,
        "releasing primary does not interrupt the throw");
    time = 102.01;
    input_buttons = 0;
    input_timelength = 2.01;
    pl.Physics_InputPostMove();
    weapon.InputFrame();
    weapon.Release();
    NataThrowExpect(pl.m_weaponAnimSequence == idleClip && weapon.m_weaponClip == weapon.m_weaponClipSize,
        "rearmed knife returns to idle with a full clip");
    float reloadBefore = weapon.m_flReloadEnd;
    HeroActions_SetGuardHeld(pl, true);
    weapon.PrimaryAttack();
    NataThrowExpect(pl.m_weaponAnimSequence == idleClip && weapon.m_flReloadEnd == reloadBefore
        && NataProjectileCount() == before + 1, "guard-rejected primary starts neither throw nor projectile");
    HeroActions_ClearGuard(pl);
    weapon.PrimaryAttack();
    NataThrowExpect(pl.m_weaponAnimSequence == clip && pl.m_weaponAnimTime == 0
        && NataProjectileCount() == before + 2, "next accepted primary starts a fresh throw");
    pl.m_heroMeleeNextTime = 0;
    HeroActions_MeleePress(pl);
    NataThrowExpect((pl.m_weaponAnimSequence == frameforname(weapon.m_viewModel,"midslash1")
        || pl.m_weaponAnimSequence == frameforname(weapon.m_viewModel,"midslash2"))
        && pl.m_heroMeleeHolster == 0, "ALT uses the Cold Steel full slash animations");
    ColdSteelTarget target = spawn(ColdSteelTarget);
    target.health = target.max_health = 10;
    target.MakeVulnerable();
    target.solid = SOLID_BBOX;
    target.flags |= FL_MONSTER;
    setsize(target,[-16,-16,-36],[16,16,36]);
    setorigin(target,pl.origin + [48,0,0]);
    target.angles = [0,0,0];
    pl.v_angle = [0,0,0];
    anglesToForward([0,1,0]);
    pl.m_timeUntilNextAttack = pl.m_heroMeleeCooldown = pl.m_heroMeleeNextTime = 0;
    HeroActions_MeleePress(pl);
    NataThrowExpect(target.health == 0 && pl.m_weaponAnimSequence == frameforname(weapon.m_viewModel,"stab"),
        "confirmed lethal backstab plays the Cold Steel stab clip");
    NataThrowExpect(pl.m_heroMeleeCooldown == 2,
        "successful backstab retains its two-second recovery");
    target.health = 10;
    target.angles = [0,180,0];
    pl.m_timeUntilNextAttack = pl.m_heroMeleeCooldown = pl.m_heroMeleeNextTime = 0;
    HeroActions_MeleePress(pl);
    NataThrowExpect(target.health == 9 && (pl.m_weaponAnimSequence == 6 || pl.m_weaponAnimSequence == 7),
        "front hit keeps normal damage and slash animation");
    target.health = 10;
    target.angles = [0,0,0];
    target.blockDamage = true;
    pl.m_timeUntilNextAttack = pl.m_heroMeleeCooldown = pl.m_heroMeleeNextTime = 0;
    HeroActions_MeleePress(pl);
    NataThrowExpect(target.health == 10 && (pl.m_weaponAnimSequence == 6 || pl.m_weaponAnimSequence == 7)
        && pl.m_heroMeleeCooldown == 0, "blocked backstab keeps slash and grants no backstab recovery");
    setorigin(target,pl.origin + [5000,0,0]);
    pl.m_timeUntilNextAttack = pl.m_heroMeleeCooldown = pl.m_heroMeleeNextTime = 0;
    HeroActions_MeleePress(pl);
    NataThrowExpect(pl.m_weaponAnimSequence == 6 || pl.m_weaponAnimSequence == 7,
        "miss after a backstab cannot reuse its stab animation");
    remove(target);
    time = savedTime;
    input_timelength = savedStep;
    input_buttons = savedButtons;
    print(sprintf("VAGRANT_THROW_DONE %i checks %i failures\n", nataThrowChecks, nataThrowFailures));
    localcmd("quit\n");
}
