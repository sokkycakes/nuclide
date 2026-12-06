/* Exercise the real equip callback and ALT melee with shipped hero defs. */
int spawnAttackChecks;
int spawnAttackFailures;
bool spawnAttackRan;
void SpawnAttackExpect(bool ok, string label)
{
    print(sprintf("SPAWN_ATTACK_CHECK %s %s\n", ok ? "PASS" : "FAIL", label));
    spawnAttackChecks++;
    if (!ok) spawnAttackFailures++;
}
void SpawnAttackHero(string hero)
{
    ncPlayer pl = spawn(ncPlayer);
    pl.declclass = pl.classname = hero;
    pl.health = pl.max_health = 4;
    pl.origin = '256 256 3072';
    pl.SetModel(pl.GetDefString("model"));
    pl.RefreshPlayerAnimations();
    pl.m_pmoveVars = spawn(ncPMoveVars);
    ncWeapon weapon = (ncWeapon)EntityDef_CreateClassname(pl.GetDefString("weapon"));
    weapon.SetOwner(pl);
    pl.m_activeWeapon = weapon;
    for (int pass = 0; pass < 2; pass++) {
        // Fresh equip and re-equip both run this callback on round spawn.
        weapon._SwitchedToCallback();
        print(sprintf("SPAWN_ATTACK_TIMING %s pass=%i delay=%g\n", hero, pass, pl.m_timeUntilNextAttack));
        // Hero equip must not lock round-start attacks behind a viewmodel draw.
        bool ready = pl.m_timeUntilNextAttack == 0;
        input_buttons = 0;
        input_timelength = 0.11;
        pl.Physics_InputPostMove();
        SpawnAttackExpect(ready && weapon.CanFire(), strcat(hero, " fire ready within first 110ms"));
        weapon.Idle();
        SpawnAttackExpect(pl.m_timeUntilNextAttack == 0, strcat(hero, " idle does not relock attacks"));
        if (hero == "hero_juliet") {
            // Juliet has no ALT melee in her loadout; check her charge control.
            SpawnAttackExpect(ready && Juliet_ChargePress(pl) && pl.m_julietCharging,
                "Juliet can start charging immediately");
            SpawnAttackExpect(Juliet_ChargePress(pl) && !weapon.CanFire(),
                "Juliet shot retains normal recovery");
        } else {
            pl.m_heroMeleeNextTime = 0;
            HeroActions_MeleePress(pl);
            bool meleeVisible = hero == "hero_vagrant"
                ? pl.m_heroMeleeHolster == 0 && (pl.m_weaponAnimSequence == frameforname(weapon.m_viewModel,"midslash1")
                    || pl.m_weaponAnimSequence == frameforname(weapon.m_viewModel,"midslash2"))
                : pl.m_heroMeleeHolster > 0;
            SpawnAttackExpect(ready && pl.m_timeUntilNextAttack > 0 && meleeVisible,
                strcat(hero, " immediate ALT melee starts swing"));
            SpawnAttackExpect(!weapon.CanFire(), strcat(hero, " melee recovery still blocks primary"));
        }
    }
    pl.Destroy();
}
__wrap void StartFrame(void)
{
    prior();
    if (spawnAttackRan || time < 2) return;
    spawnAttackRan = true;
    float savedInputTime = input_timelength;
    int savedButtons = input_buttons;
    SpawnAttackHero("hero_collier");
    SpawnAttackHero("hero_juliet");
    SpawnAttackHero("hero_archstiletto");
    SpawnAttackHero("hero_vagrant");
    input_timelength = savedInputTime;
    input_buttons = savedButtons;
    print(sprintf("SPAWN_ATTACK_DONE %i checks %i failures\n", spawnAttackChecks, spawnAttackFailures));
    localcmd("quit\n");
}
