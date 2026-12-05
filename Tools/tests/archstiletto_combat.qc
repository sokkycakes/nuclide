int archCombatChecks;
class ArchCombatPlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void ArchCombatPlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}
void ArchExpect(bool ok, string label) {
    if (!ok) error(strcat("ARCH_COMBAT_FAIL: ", label));
    archCombatChecks++;
}
void ArchCombatRun(void) {
    float savedTime = time;
    time = 32;
    ArchCombatPlayer pl = spawn(ArchCombatPlayer);
    pl.classname = pl.declclass = "hero_archstiletto_boss";
    pl.health = pl.max_health = 100;
    pl.MakeVulnerable();
    pl.flags |= FL_CLIENT;
    ncDict hit = spawn(ncDict);
    hit.AddKey("damage", "3");
    hit.AddKey("noArmor", "1");
    hit.AddKey("noGod", "0");
    ArchExpect(pl.GetDefFloat("max_health") == 100, "boss def has 100 HP");
    ArchExpect(pl.GetDefString("weapon") == "weapon_archstiletto", "boss inherits current axe");
    ArchExpect(pl.GetDefString("hero_tool") == "lunge", "boss inherits lunge");
    pl.flags |= FL_ONGROUND;
    pl.Damage(world, world, hit, 1, '0 0 0', pl.origin);
    ArchExpect(pl.health == 97, "grounded damage stays normal");
    pl.flags &= ~FL_ONGROUND;
    pl.m_stilettoLungeFlight = 1;
    pl.m_heroToolHeld = true;
    pl.m_stilettoToolPunishUntil = time + 1;
    pl.Damage(world, world, hit, 1, '0 0 0', pl.origin);
    ArchExpect(pl.health == 91, "airborne damage doubles");
    ArchExpect(pl.m_stilettoPunishState == 0, "boss never enters tool stun");
    pl.flags |= FL_ONGROUND;
    pl.m_stilettoAirTime = 0.1;
    pl.Damage(world, world, hit, 1, '0 0 0', pl.origin);
    ArchExpect(pl.health == 88, "stale air timer cannot double a grounded hit");
    pl.m_stilettoLastDamageTime = time - 20;
    Stiletto_Combat_PostMove(pl);
    ArchExpect(pl.health == 88, "boss cannot regenerate to full");
    ArchExpect(pl.m_stilettoInvulnEnd == 0, "boss hits never start post-hit immunity");
    pl.m_stilettoInvulnEnd = time + 10;
    ArchExpect(!Stiletto_Combat_DamageBlocked(pl, hit), "boss ignores a stale immunity timer");
    pl.classname = pl.declclass = "hero_archstiletto";
    pl.health = pl.max_health = 8;
    pl.m_stilettoAirTime = 0;
    Stiletto_Combat_Respawn(pl);
    pl.flags &= ~FL_ONGROUND;
    pl.m_stilettoLungeFlight = 1;
    pl.m_heroToolHeld = true;
    pl.m_stilettoToolPunishUntil = time + 1;
    pl.Damage(world, world, hit, 1, '0 0 0', pl.origin);
    ArchExpect(pl.health == 5, "normal Arch takes normal airborne damage");
    ArchExpect(pl.m_stilettoInvulnEnd > time, "normal Arch retains post-hit immunity");
    pl.Damage(world, world, hit, 1, '0 0 0', pl.origin);
    ArchExpect(pl.health == 5, "normal Arch still blocks immediate repeat hits");

    pl.m_stilettoPunishState = 0;
    pl.m_stilettoLastDamageTime = time - 20;
    Stiletto_Combat_PostMove(pl);
    ArchExpect(pl.health == 8, "normal Arch still regenerates");
    // Exercise the real Vagrant melee path, not just a synthetic damage decl.
    pl.classname = pl.declclass = "hero_archstiletto_boss";
    pl.health = pl.max_health = 100;
    pl.flags |= FL_ONGROUND;
    pl.angles = pl.v_angle = '0 0 0';
    pl.origin = '0 0 128';
    Stiletto_Combat_Respawn(pl);
    pl._UpdatePMoveVars();
    float normalSpeed = pl.Physics_MaxSpeed();
    ncPlayer stabber = spawn(ncPlayer);
    stabber.classname = stabber.declclass = "hero_vagrant";
    stabber.origin = '-64 0 128';
    ncWeaponVagrantMelee knife = spawn(ncWeaponVagrantMelee);
    knife.owner = stabber;
    knife.declclass = "hero_vagrant_melee";
    knife.ApplyMeleeDamage(pl, pl.origin, '1 0 0');
    ArchExpect(pl.health == 88, "real boss backstab deals exactly 12 damage");
    ArchExpect(stabber.m_heroMeleeCooldown == 2, "successful backstab starts two-second melee recovery");
    stabber.m_timeUntilNextAttack = 0;
    knife.PrimaryAttack();
    ArchExpect(stabber.m_timeUntilNextAttack == 0 && pl.health == 88, "backstab recovery prevents another melee swing");
    ArchExpect(knife.CanFire(), "melee recovery does not block ordinary weapon fire");
    float cooldownStep = input_timelength;
    input_timelength = 0.25;
    for (int tick = 0; tick < 7; tick++) stabber.Physics_InputPostMove();
    ArchExpect(stabber.m_heroMeleeCooldown == 0.25, "melee recovery still active at 1.75 seconds");
    stabber.Physics_InputPostMove();
    ArchExpect(stabber.m_heroMeleeCooldown == 0, "melee recovery ends at two seconds");
    input_timelength = cooldownStep;
    ArchExpect(pl.m_stilettoBackstabSlowTime == 2, "real backstab starts two-second slow");
    ArchExpect(fabs(pl.Physics_MaxSpeed() - normalSpeed * 0.3) < 0.01, "boss movement speed is 30 percent");
    pl.velocity = [normalSpeed, 0, 150];
    Stiletto_Backstab_ClampSpeed(pl);
    ArchExpect(fabs(pl.velocity[0] - normalSpeed * 0.3) < 0.01 && pl.velocity[2] == 150,
        "slow clamps horizontal momentum and preserves vertical motion");
    pl.m_stilettoBackstabSlowTime = 0.5;
    knife.ApplyMeleeDamage(pl, pl.origin, '1 0 0');
    ArchExpect(pl.health == 76 && pl.m_stilettoBackstabSlowTime == 2, "repeat backstab damages and refreshes instead of stacking");
    pl.flags &= ~FL_ONGROUND;
    knife.ApplyMeleeDamage(pl, pl.origin, '1 0 0');
    ArchExpect(pl.health == 64, "airborne backstab remains exactly 12");
    float savedStep = input_timelength;
    input_timelength = 0.25;
    for (int step = 0; step < 7; step++) Stiletto_Combat_PostMove(pl);
    ArchExpect(pl.m_stilettoBackstabSlowTime == 0.25 && pl.Physics_MaxSpeed() < normalSpeed,
        "slow lasts through 1.75 seconds");
    Stiletto_Combat_PostMove(pl);
    ArchExpect(pl.m_stilettoBackstabSlowTime == 0 && pl.Physics_MaxSpeed() == normalSpeed,
        "full speed returns at two seconds");
    input_timelength = savedStep;
    stabber.m_heroMeleeCooldown = 0;
    stabber.origin = '64 0 128';
    pl.flags |= FL_ONGROUND;
    knife.ApplyMeleeDamage(pl, pl.origin, '-1 0 0');
    ArchExpect(pl.health == 63 && pl.m_stilettoBackstabSlowTime == 0, "front stab retains normal damage without slowing");
    ArchExpect(stabber.m_heroMeleeCooldown == 0, "front stab has no backstab recovery");
    pl.flags |= FL_GODMODE;
    stabber.origin = '-64 0 128';
    knife.ApplyMeleeDamage(pl, pl.origin, '1 0 0');
    ArchExpect(pl.health == 63 && pl.m_stilettoBackstabSlowTime == 0, "blocked damage cannot apply slow");
    ArchExpect(stabber.m_heroMeleeCooldown == 0, "blocked backstab has no successful-hit recovery");
    stabber.m_heroMeleeCooldown = 2;
    HeroActions_InitResources(stabber);
    ArchExpect(stabber.m_heroMeleeCooldown == 0, "new life clears melee recovery");
    pl.flags &= ~FL_GODMODE;
    pl.m_stilettoBackstabSlowTime = 1;
    Stiletto_Combat_Respawn(pl);
    ArchExpect(pl.m_stilettoBackstabSlowTime == 0, "respawn clears slow");
    ArchExpect(fabs(pl.GetDefFloat("modelscale") - 1.2) < 0.0001, "boss def is 1.2x scale");
    knife.Destroy(); stabber.Destroy();
    int starts = 0;
    for (entity spot = world; (spot = nextent(spot));) {
        if (spot.classname != "info_player_start" && spot.classname != "info_player_team1" && spot.classname != "info_player_team2") continue;
        tracebox(spot.origin, VEC_HULL_MIN, VEC_HULL_MAX, spot.origin - '0 0 80', MOVE_NOMONSTERS, world);
        ArchExpect(!trace_startsolid && trace_fraction < 1 && trace_plane_normal[2] > 0.9, "Alley spawn has clear hull and solid floor");
        if (spot.classname == "info_player_start") {
            ArchExpect(fabs(trace_endpos[2] + VEC_HULL_MIN[2] + 368) < 0.1,
                "boss stands on the interior center platform");
            traceline(spot.origin, spot.origin + '0 0 600', MOVE_NOMONSTERS, world);
            ArchExpect(trace_fraction < 1 && fabs(trace_endpos[2]-48) < 0.1,
                "boss is underneath the arena roof");
        }
        starts++;
    }
    ArchExpect(starts == 9, "one center and eight side starts exist");
    pl.Destroy(); remove(hit);
    time = savedTime;
    print(sprintf("ARCH_COMBAT_PASS: %i native assertions\n", archCombatChecks));
    localcmd("quit\n");
}
bool archCombatRan;
__wrap void StartFrame(void) {
    prior();
    if (!archCombatRan && time > 2) { archCombatRan = true; ArchCombatRun(); }
}
