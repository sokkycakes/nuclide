/* Real entityDefs, damage path, engine collision and timed overlap polling. */
int julietOrbChecks;
class JulietOrbPlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void JulietOrbPlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}
void OrbExpect(bool result, string label) {
    if (!result) error(strcat("JULIET_ORB_FAIL: ", label));
    julietOrbChecks++;
}
JulietOrbPlayer OrbPlayer(vector pos) {
    JulietOrbPlayer pl = spawn(JulietOrbPlayer);
    pl.classname = pl.declclass = "hero_collier";
    pl.flags |= FL_CLIENT | FL_ONGROUND;
    pl.health = pl.max_health = 20;
    pl.MakeVulnerable();
    pl.SetSolid(SOLID_BBOX);
    setsize(pl, VEC_HULL_MIN, VEC_HULL_MAX);
    setorigin(pl, pos);
    return pl;
}
ncProjectile movingOrb;
JulietOrbPlayer movingVictim;
JulietOrbPlayer movingOwner;
float movingStart;
int orbTestStage;
void OrbUnitChecks(void) {
    float savedTime = time;
    time = 32;
    vector center = '16 48 -260';
    JulietOrbPlayer attacker = OrbPlayer(center + '-100 0 0');
    JulietOrbPlayer a = OrbPlayer(center);
    JulietOrbPlayer b = OrbPlayer(center + '0 30 0');
    ncProjectile orb = ncProjectile_SpawnDefAtPosition("projectile_juliet_full", attacker, center, '0 0 0');
    setorigin(orb, center);
    OrbExpect(orb.solid == SOLID_TRIGGER && orb.movetype == MOVETYPE_FLY, "full charge is a nonblocking flying volume");
    OrbExpect(fabs(orb.scale - 3.2) < 0.001 && fabs(orb.maxs[0] - 35.2) < 0.001, "hit area enlarged 1.6x");
    OrbExpect(fabs(orb.m_damageVolumeInterval - 0.2) < 0.001, "full charge ticks every 0.2 seconds");
    orb.Touch(a);
    OrbExpect(!orb.removed && a.health == 20, "actor touch neither detonates nor adds impact damage");
    a._UpdatePMoveVars();
    float normalSpeed = a.Physics_MaxSpeed();
    Stiletto_Combat_UpdateOrbOverlap(a);
    OrbExpect(a.m_julietOrbDebuffTime == 0 && a.m_julietOrbInside == 1,
        "occupancy slow is independent of the last-damage timer");
    a.m_stilettoAirStallTime = 0.2;
    a.m_stilettoDashAddVel = '300 0 0';
    orb._VolumeDamageThink();
    OrbExpect(a.health == 19 && b.health == 19, "each overlapping target takes one damage");
    OrbExpect(a.m_julietOrbDebuffTime == 3 && b.m_julietOrbDebuffTime == 3,
        "damaging tick applies three-second debuff to each victim");
    OrbExpect(a.m_stilettoAirStallTime == 0 && a.m_stilettoDashAddVel == '0 0 0',
        "damaging tick cancels active air stall and dash");
    OrbExpect(fabs(a.Physics_MaxSpeed() - normalSpeed * 0.75) < 0.01, "orb slow is 75 percent speed");
    a.velocity = [normalSpeed * 2, 0, 120];
    Stiletto_Backstab_ClampSpeed(a);
    OrbExpect(fabs(a.velocity[0] - normalSpeed * 0.75) < 0.01 && a.velocity[2] == 120,
        "slow caps existing horizontal momentum while preserving vertical motion");
    a.velocity = '0 0 0';
    a.m_stilettoBackstabSlowTime = 1;
    OrbExpect(fabs(a.Physics_MaxSpeed() - normalSpeed * 0.3) < 0.01, "stronger backstab slow wins without multiplicative stacking");
    a.m_stilettoBackstabSlowTime = 0;
    OrbExpect(attacker.health == 20, "owner is excluded");
    orb._VolumeDamageThink();
    OrbExpect(a.health == 19 && b.health == 19, "repeated polling cannot double hit");
    time += 0.199;
    orb._VolumeDamageThink();
    OrbExpect(a.health == 19, "no tick before 0.2 seconds");
    a.m_julietOrbDebuffTime = 0.4;
    time += 0.002;
    orb._VolumeDamageThink();
    OrbExpect(a.health == 18 && b.health == 18, "next tick bypasses ordinary post-hit immunity");
    OrbExpect(a.m_julietOrbDebuffTime == 3, "next damaging tick refreshes to three seconds");
    OrbExpect(a.velocity == '0 0 0', "ticks do not push players out of the volume");
    setorigin(a, center + '0 150 0');
    Stiletto_Combat_UpdateOrbOverlap(a);
    OrbExpect(a.m_julietOrbInside == 0 && a.Physics_MaxSpeed() == normalSpeed && a.m_julietOrbDebuffTime > 0,
        "leaving orb immediately restores speed while dash lock persists");
    time += 0.201;
    orb._VolumeDamageThink();
    OrbExpect(a.health == 18 && b.health == 17, "damage stops outside while other targets continue");
    setorigin(a, center);
    orb._VolumeDamageThink();
    OrbExpect(a.health == 17 && b.health == 17, "re-entry has independent target cadence");
    Stiletto_Combat_UpdateOrbOverlap(a);
    OrbExpect(a.m_julietOrbInside == 1 && fabs(a.Physics_MaxSpeed() - normalSpeed * 0.75) < 0.01,
        "re-entering orb reapplies movement slow");
    ncProjectile overlappingOrb = ncProjectile_SpawnDefAtPosition("projectile_juliet_full", attacker, center, '0 0 0');
    setorigin(overlappingOrb, center);
    setorigin(orb, center + '200 0 0');
    Stiletto_Combat_UpdateOrbOverlap(a);
    OrbExpect(a.m_julietOrbInside == 1, "second orb maintains slow after leaving first");
    overlappingOrb.Destroy();
    Stiletto_Combat_UpdateOrbOverlap(a);
    OrbExpect(a.m_julietOrbInside == 0, "orb removal ends overlap slow");
    setorigin(orb, center);
    setorigin(a, center + '0 150 0');
    setorigin(a, center);
    orb._VolumeDamageThink();
    OrbExpect(a.health == 17, "re-entry cannot evade tick cooldown");
    a.m_julietOrbDebuffTime = 1;
    a.flags |= FL_GODMODE;
    time += 0.201;
    orb._VolumeDamageThink();
    OrbExpect(a.health == 17, "periodic damage still respects god mode");
    OrbExpect(a.m_julietOrbDebuffTime == 1, "blocked damage does not refresh debuff");
    a.flags &= ~FL_GODMODE;
    // Move bodies away and trace a player hull through just the orb.
    setorigin(a, center + '0 150 0');
    setorigin(b, center + '0 200 0');
    tracebox(center + '-80 0 0', VEC_HULL_MIN, VEC_HULL_MAX, center + '80 0 0', MOVE_NORMAL, attacker);
    OrbExpect(trace_fraction == 1, "player hull can walk through the orb");
    // Native map's solid platform separates these two overlapping bounds.
    setorigin(orb, '16 48 -350');
    setsize(a, '-4 -4 -4', '4 4 4');
    setorigin(a, '16 48 -380');
    time += 0.201;
    orb._VolumeDamageThink();
    OrbExpect(a.health == 17, "volume cannot damage through platform geometry");
    ncTimer timer = orb.m_damageVolumeTimer;
    orb._FuseEnded();
    OrbExpect((orb.removed || wasfreed(orb)) && (timer.removed || wasfreed(timer)), "fuse cleans up orb and damage polling");
    ncProjectile nearShot = ncProjectile_SpawnDefAtPosition("projectile_juliet_near", attacker, center, '0 0 0');
    OrbExpect(nearShot.solid == SOLID_BBOX && nearShot.m_bDetonateOnActor && nearShot.m_damageVolumeInterval == 0,
        "partial charge retains impact behavior");
    nearShot.Destroy();
    ncProjectile wallShot = ncProjectile_SpawnDefAtPosition("projectile_juliet_full", attacker, center, '0 0 0');
    wallShot.Touch(world);
    OrbExpect(wallShot.removed || wasfreed(wallShot), "world contact still ends the orb");
    // Verify movement gates and the full countdown using shared PMove code.
    a.m_julietOrbDebuffTime = 3;
    a.flags &= ~FL_ONGROUND;
    a.m_stilettoAirDodgeCharges = a.m_stilettoAirStallCharges = 1;
    a.m_stilettoPrevButtons = 0;
    a.velocity = '0 0 0';
    Stiletto_PmGunjumpAir(a, INPUT_JUMP, '200 0 0');
    OrbExpect(a.m_stilettoAirDodgeCharges == 1 && a.m_stilettoDashAddVel == '0 0 0', "debuff blocks air dash without spending charge");
    Stiletto_PmGunjumpAir(a, INPUT_JUMP, '0 0 0');
    OrbExpect(a.m_stilettoAirStallCharges == 1 && a.m_stilettoAirStallTime == 0, "debuff blocks air stall without spending charge");
    Stiletto_PmGunjumpAir(a, INPUT_JUMP | INPUT_STILETTO_DASH, '0 0 0');
    OrbExpect(a.velocity[2] == 0, "debuff blocks drop dash");
    int oldButtons = input_buttons;
    vector oldMove = input_movevalues;
    float oldStep = input_timelength;
    input_buttons = 0;
    input_movevalues = '200 0 0';
    a.flags |= FL_ONGROUND;
    a.m_julietCharging = 1;
    Juliet_ChargePMove(a);
    OrbExpect(a.m_julietDashRecovery == 0 && a.m_julietCharging == 1, "debuff blocks Juliet charge dodge");
    a.m_julietCharging = 0;
    input_timelength = 0.25;
    for (int tick = 0; tick < 11; tick++) Stiletto_Combat_PostMove(a);
    OrbExpect(a.m_julietOrbDebuffTime == 0.25 && a.Physics_MaxSpeed() == normalSpeed,
        "dash lock remains at 2.75 seconds but speed is normal outside the orb");
    Stiletto_Combat_PostMove(a);
    OrbExpect(a.m_julietOrbDebuffTime == 0 && a.Physics_MaxSpeed() == normalSpeed,
        "dash lock expires at three seconds");
    a.flags &= ~FL_ONGROUND;
    Stiletto_PmGunjumpAir(a, INPUT_JUMP, '200 0 0');
    OrbExpect(a.m_stilettoAirDodgeCharges == 0 && vlen(a.m_stilettoDashAddVel) > 0, "air dash returns after debuff expires");
    Stiletto_PmGunjumpAir(a, INPUT_JUMP, '0 0 0');
    OrbExpect(a.m_stilettoAirStallCharges == 0 && a.m_stilettoAirStallTime > 0, "air stall returns after debuff expires");
    a.m_julietOrbDebuffTime = 3;
    Stiletto_Combat_Respawn(a);
    OrbExpect(a.m_julietOrbDebuffTime == 0, "respawn clears orb debuff");
    input_timelength = oldStep;
    input_buttons = oldButtons;
    input_movevalues = oldMove;
    attacker.Destroy(); a.Destroy(); b.Destroy();
    time = savedTime;
    // Run real server frames: the moving orb must pass through a stationary player.
    movingOwner = OrbPlayer('16 -220 -260');
    movingVictim = OrbPlayer('16 -70 -260');
    movingOrb = ncProjectile_SpawnDefAtPosition("projectile_juliet_full", movingOwner, movingOwner.origin, '0 90 0');
    movingStart = time;
}
__wrap void StartFrame(void) {
    prior();
    if (!orbTestStage && time > 2) { orbTestStage = 1; OrbUnitChecks(); }
    else if (orbTestStage == 1 && time > movingStart + 2.2) {
        OrbExpect(!movingOrb.removed && movingOrb.origin[1] > movingVictim.origin[1] + 35,
            "engine moves full orb through target without stopping or detonating");
        OrbExpect(movingVictim.health <= 18 && movingVictim.health >= 13,
            "real timed overlap delivers multiple ticks to stationary target");
        orbTestStage = 2;
    } else if (orbTestStage == 2 && time > movingStart + 4.2) {
        OrbExpect(movingOrb.removed || wasfreed(movingOrb), "real four-second fuse expires");
        print(sprintf("JULIET_ORB_PASS: %i native assertions\n", julietOrbChecks));
        localcmd("quit\n"); orbTestStage = 3;
    }
}
