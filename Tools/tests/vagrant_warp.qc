int warpChecks;
void WarpExpect(bool result, string label) {
    if (!result) error(strcat("VAGRANT_WARP_FAIL: ", label));
    print(strcat("VAGRANT_WARP_OK: ", label, "\n"));
    warpChecks++;
}
class WarpPlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void WarpPlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}
WarpPlayer WarpSpawn(vector pos) {
    WarpPlayer pl = spawn(WarpPlayer);
    pl.classname = pl.declclass = "hero_vagrant";
    pl.flags |= FL_CLIENT;
    pl.health = pl.max_health = 20;
    pl.MakeVulnerable();
    pl.SetSolid(SOLID_SLIDEBOX);
    setsize(pl, VEC_HULL_MIN, VEC_HULL_MAX);
    setorigin(pl, pos);
    return pl;
}
ncProjectile WarpAttach(ncPlayer ownerPlayer, ncPlayer target) {
    ncProjectile knife = ncProjectile_SpawnDefAtPosition("projectile_vagrant_warpknife", ownerPlayer, target.origin + '-12 0 0', '0 0 0');
    setorigin(knife, target.origin + '-12 0 0');
    trace_endpos = knife.origin;
    trace_plane_normal = '-1 0 0';
    knife.Touch(target);
    ownerPlayer.m_heroWarpKnife = knife;
    return knife;
}
WarpPlayer liveOwner;
WarpPlayer liveTarget;
ncProjectile liveKnife;
float liveStart;
int warpRan;
void WarpTests(void) {
    float savedTime = time;
    float savedStep = input_timelength;
    time = 32;
    WarpPlayer pl = WarpSpawn('16 -200 -260');
    WarpPlayer target = WarpSpawn('16 200 -260');
    ncProjectile knife = WarpAttach(pl, target);
    WarpExpect(knife.m_warpAttachedPlayer == target && knife.solid == SOLID_NOT && knife.movetype == MOVETYPE_NONE, "impact attaches and disables knife collision");
    float hp = target.health;
    knife.Touch(target);
    WarpExpect(target.health == hp, "attached knife cannot repeat impact damage");
    vector offset = knife.origin - target.origin;
    setorigin(target, target.origin + '40 0 0');
    knife._WarpAttachThink();
    WarpExpect(vlen(knife.origin - target.origin - offset) < 0.01, "knife follows attached player");
    HeroActions_WarpknifePress(pl);
    WarpExpect(pl.m_heroWarpTime == 1.6f && pl.m_heroWarpTarget == target && !pl.m_heroWarpKnife, "attached activation consumes knife and starts 1.6 second charge");
    WarpExpect(pl.solid == SOLID_NOT && !HeroActions_CanAttack(pl), "charge phases and locks offensive actions");
    WarpExpect(fabs(pl.m_heroWarpRange - 133.5) < 0.01, "arrival uses 1.5 times actual melee range");
    WarpExpect(pl.m_stilettoEchoKind == 3 && pl.m_stilettoEchoSequence > 0, "charge signals networked onion effect");
    ncWeaponVagrantKnife weapon = (ncWeaponVagrantKnife)EntityDef_CreateClassname("weapon_vagrant_knife");
    weapon.SetOwner(pl);
    float reloadBefore = weapon.m_flReloadEnd;
    weapon.PrimaryAttack();
    WarpExpect(weapon.m_flReloadEnd == reloadBefore && !weapon.CanFire(), "direct knife throw and weapon fire cannot bypass transit lock");
    input_timelength = 0.8;
    HeroActions_WarpMove(pl);
    WarpExpect(fabs(pl.m_heroWarpTime - 0.8) < 0.001 && vlen(pl.origin - (pl.m_heroWarpStart + pl.m_heroWarpDestination) * 0.5) < 0.01, "halfway through travel after 0.8 seconds");
    setorigin(target, target.origin + '40 0 0');
    input_timelength = 0.79;
    HeroActions_WarpMove(pl);
    WarpExpect(pl.m_heroWarpTime > 0 && pl.solid == SOLID_NOT, "does not arrive before 1.6 seconds");
    input_timelength = 0.011;
    HeroActions_WarpMove(pl);
    WarpExpect(pl.m_heroWarpTime == 0 && pl.solid == SOLID_SLIDEBOX, "arrival restores player collision");
    WarpExpect(fabs(vlen(pl.origin - target.origin) - 133.5) < 0.1, "arrival follows target movement at requested range");
    WarpExpect(pl.m_heroWarpRecovery == 0.8f && pl.m_heroWarpNextTime == time + 4, "arrival starts 0.8 second recovery and four second cooldown");
    HeroActions_MeleePress(pl);
    weapon.PrimaryAttack();
    HeroActions_WarpknifePress(pl);
    WarpExpect(pl.m_heroMeleeCooldown == 0 && weapon.m_flReloadEnd == reloadBefore && !pl.m_heroWarpKnife, "all three offensive moves remain blocked after arrival");
    input_timelength = 0.79;
    HeroActions_WarpMove(pl);
    WarpExpect(!HeroActions_CanAttack(pl), "recovery lasts the full 0.8 seconds");
    input_timelength = 0.011;
    HeroActions_WarpMove(pl);
    WarpExpect(HeroActions_CanAttack(pl), "attacks unlock after recovery");
    time += 3.99;
    HeroActions_WarpknifeFire(pl);
    WarpExpect(!pl.m_heroWarpKnife, "fresh throw cannot bypass four second cooldown");
    time += 0.02;
    HeroActions_WarpknifeFire(pl);
    WarpExpect(pl.m_heroWarpKnife != __NULL__, "warpknife returns after four seconds");
    HeroActions_WarpknifeClear(pl);
    // Cross the map's solid middle platform vertically, with a moving endpoint.
    setorigin(pl, '16 48 -450');
    setorigin(target, '16 48 -260');
    knife = WarpAttach(pl, target);
    HeroActions_WarpChargeStart(pl, knife);
    vector start = pl.origin;
    vector finish = pl.m_heroWarpDestination;
    tracebox(start, pl.mins, pl.maxs, finish, MOVE_NORMAL, pl);
    WarpExpect(trace_fraction < 1, "test route is blocked by real Alley geometry");
    input_timelength = 1.6f;
    HeroActions_WarpMove(pl);
    WarpExpect(vlen(pl.origin - finish) < 0.01 && pl.m_heroWarpTime == 0, "charge crosses geometry in exactly 1.6 seconds");
    tracebox(pl.origin, pl.mins, pl.maxs, pl.origin, MOVE_NORMAL, pl);
    WarpExpect(!trace_startsolid && !trace_allsolid, "arrival hull is outside geometry");
    pl.m_heroWarpRecovery = 0;
    knife = WarpAttach(pl, target);
    HeroActions_WarpChargeStart(pl, knife);
    target.health = 0;
    input_timelength = 0.01;
    HeroActions_WarpMove(pl);
    WarpExpect(pl.m_heroWarpTime == 0 && pl.solid == SOLID_SLIDEBOX && !pl.m_heroWarpTarget, "target death exits charge without leaving noclip");
    target.health = 20;
    pl.m_heroWarpRecovery = 0;
    knife = WarpAttach(pl, target);
    HeroActions_WarpChargeStart(pl, knife);
    HeroActions_Reset(pl);
    WarpExpect(pl.m_heroWarpTime == 0 && pl.m_heroWarpRecovery == 0 && pl.solid == SOLID_SLIDEBOX, "death or class reset clears phase and recovery");
    knife = WarpAttach(pl, target);
    HeroActions_WarpChargeStart(pl, knife);
    pl.MakeTempSpectator();
    WarpExpect(pl.m_heroWarpTime == 0 && pl.solid == SOLID_NOT && pl.HasVFlags(VFL_FAKESPEC),
        "spectating during charge keeps spectator collision disabled");
    pl.MakePlayer();
    WarpExpect(pl.m_heroWarpTime == 0 && pl.m_heroWarpNextTime == 0 && pl.solid == SOLID_SLIDEBOX,
        "respawn restores normal collision and clears old cooldown");
    knife = WarpAttach(pl, target);
    HeroActions_WarpChargeStart(pl, knife);
    pl.Death(target, target, 1, '0 0 0', pl.origin, 0);
    WarpExpect(pl.m_heroWarpTime == 0 && pl.solid == SOLID_NOT && pl.health == 0,
        "actual death stops charge immediately and preserves corpse collision");
    pl.MakePlayer();
    knife = WarpAttach(pl, target);
    target.health = 0;
    knife._WarpAttachThink();
    WarpExpect(knife.removed || wasfreed(knife), "dead attachment target removes knife cleanly");
    HeroActions_WarpknifeFrame(pl);
    WarpExpect(!pl.m_heroWarpKnife, "owner discards stale knife handle");
    weapon.Destroy();
    pl.Destroy(); target.Destroy();
    time = savedTime;
    input_timelength = savedStep;
    liveOwner = WarpSpawn('16 -150 -260');
    liveTarget = WarpSpawn('16 60 -260');
    liveKnife = ncProjectile_SpawnDefAtPosition("projectile_vagrant_warpknife", liveOwner, liveOwner.origin, '0 90 0');
    liveOwner.m_heroWarpKnife = liveKnife;
    liveStart = time;
}
__wrap void StartFrame(void) {
    prior();
    if (!warpRan && time > 2) { warpRan = 1; WarpTests(); }
    else if (warpRan == 1 && time > liveStart + 0.4) {
        WarpExpect(liveKnife.m_warpAttachedPlayer == liveTarget, "engine-driven projectile collision attaches to player");
        setorigin(liveTarget, liveTarget.origin + '50 0 0');
        warpRan = 2;
    } else if (warpRan == 2 && time > liveStart + 0.5) {
        WarpExpect(fabs(liveKnife.origin[0] - liveTarget.origin[0]) < 20,
            "real scheduled attachment think follows target between inputs");
        liveOwner.m_stilettoLastDamageTime = time;
        HeroActions_WarpknifeFrame(liveOwner);
        WarpExpect(liveOwner.m_heroWarpKnife == liveKnife, "owner damage does not detach a stuck player knife");
        HeroActions_WarpknifeClear(liveOwner);
        liveOwner.Destroy(); liveTarget.Destroy();
        print(sprintf("VAGRANT_WARP_PASS: %i native assertions\n", warpChecks));
        localcmd("quit\n");
        warpRan = 3;
    }
}
