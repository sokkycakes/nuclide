/* Warpknife hits for 1 HP (sokky 2027-01-01); the throw and the EX Tether
 * Knife keep 3, and the phase charge still follows a warpknife hit. */
int wdChecks;
int wdFailures;
bool wdRan;
void WDExpect(bool ok, string label)
{
    print(sprintf("VAGRANT_WKDMG_CHECK %s %s\n", ok ? "PASS" : "FAIL", label));
    wdChecks++;
    if (!ok) wdFailures++;
}
class WDPlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void WDPlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}
WDPlayer WDSpawn(string hero, vector pos)
{
    WDPlayer pl = spawn(WDPlayer);
    pl.classname = pl.declclass = hero;
    pl.flags |= FL_CLIENT;
    pl._UpdatePMoveVars();
    pl.MakePlayer();
    pl.health = pl.max_health = stof(EntityDef_GetKeyValue(hero, "max_health"));
    pl.MakeVulnerable();
    pl.SetSolid(SOLID_SLIDEBOX);
    setsize(pl, VEC_HULL_MIN, VEC_HULL_MAX);
    setorigin(pl, pos);
    return pl;
}
float WDHit(ncPlayer owner, ncPlayer target, string def)
{
    float before = target.health;
    ncProjectile p = ncProjectile_SpawnDefAtPosition(def, owner, target.origin + '-12 0 0', '0 0 0');
    setorigin(p, target.origin + '-12 0 0');
    trace_endpos = p.origin;
    trace_plane_normal = '-1 0 0';
    p.Touch(target);
    if (def == "projectile_vagrant_warpknife") owner.m_heroWarpKnife = p;
    return before - target.health;
}
__wrap void StartFrame(void)
{
    prior();
    if (wdRan || time < 2) return;
    wdRan = true;
    float savedTime = time;
    time = 40;
    WDPlayer vag = WDSpawn("hero_vagrant", '16 -200 -260');
    WDPlayer arch = WDSpawn("hero_archstiletto", '16 200 -260');
    WDExpect(arch.max_health == 6, "ArchStiletto still has 6 HP");
    /* hits are 2 s apart so the 1.3 s hit i-frames don't eat one */
    float d = WDHit(vag, arch, "projectile_vagrant_warpknife");
    WDExpect(d == 1, sprintf("warpknife does 1 (did %g)", d));
    ncProjectile knife = (ncProjectile)vag.m_heroWarpKnife;
    WDExpect(knife.m_warpAttachedPlayer == arch, "the warpknife hit still attaches to the target");
    time += 2;
    d = WDHit(vag, arch, "projectile_vagrant_throwknife");
    WDExpect(d == 3, sprintf("primary throw still does 3 (did %g)", d));
    WDExpect(arch.health == 2, sprintf("warpknife + throw leaves a 6 HP ArchStiletto alive (hp %g)", arch.health));
    arch.health = 5;
    vag.m_heroWarpNextTime = 0;
    HeroActions_WarpknifePress(vag);
    WDExpect(vag.m_heroWarpTime == 1.6f && vag.m_heroWarpTarget == arch && !vag.m_heroWarpKnife,
        "phase charge starts on the warpknife stuck in the target");
    WDExpect(EntityDef_GetKeyValue("projectile_ex_tether_knife", "def_damage") == "damage_vagrant_throw"
        && EntityDef_GetKeyValue("projectile_ex_tether_knife", "damage") == "3",
        "EX Tether Knife keeps the throw's damage def");
    time = savedTime;
    print(sprintf("VAGRANT_WKDMG_DONE %i checks %i failures\n", wdChecks, wdFailures));
    localcmd("quit\n");
}
