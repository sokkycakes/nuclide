/* Native lifecycle checks plus a networked rig for the visual preview. */
int grappleChecks, grappleFailures;
bool grappleTestsRan;
ncPlayer grappleTestPlayer;
entity grappleTestWall;
void GrappleExpect(bool ok, string label)
{
    print(sprintf("GRAPPLE_CHECK %s %s\n", ok ? "PASS" : "FAIL", label));
    grappleChecks++;
    if (!ok) grappleFailures++;
}
int GrappleRopeCount(void)
{
    int count = 0;
    for (entity e = world; (e = find(e, classname, "stiletto_grapple_rope"));) count++;
    return count;
}
entity GrappleTestFire(void)
{
    ncPlayer pl = grappleTestPlayer;
    pl.health = 4;
    pl.RemoveVFlags(VFL_FAKESPEC);
    pl.m_stilettoGrappleCharges = 3;
    pl.m_stilettoGrappleActionHeld = 1;
    setorigin(pl, [0, 0, 1024]);
    pl.v_angle = g_vec_null;
    /* Prime FTE's cached zero-angle query in an otherwise idle server. */
    anglesToForward([0,1,0]);
    pl.view_ofs = [0, 0, 20];
    ncAttack_SpawnDef("attack_stiletto_grapple_hook", pl);
    return pl.m_hook;
}
void GrappleTestUpdate(entity hook)
{
    entity savedSelf = self;
    self = hook;
    Grapple_UpdateRope();
    self = savedSelf;
}
void GrappleTestLatch(entity hook)
{
    entity savedSelf = self, savedOther = other;
    self = hook; other = world;
    Grapple_Touch();
    self = savedSelf; other = savedOther;
}
void GrappleRunTests(void)
{
    grappleTestWall = spawn();
    grappleTestWall.solid = SOLID_BBOX;
    setsize(grappleTestWall, [-8,-64,-64], [8,64,64]);
    setorigin(grappleTestWall, [400,0,1044]);
    grappleTestPlayer = spawn(ncPlayer);
    ncPlayer pl = grappleTestPlayer;
    pl.declclass = "hero_collier";
    pl.classname = "player";
    ncWeapon weapon = (ncWeapon)EntityDef_CreateClassname(pl.GetDefString("weapon"));
    weapon.SetOwner(pl);
    pl.m_activeWeapon = weapon;
    entity hook = GrappleTestFire();
    GrappleExpect(hook != world, "real attack launches");
    if (!hook) { localcmd("quit\n"); return; }
    GrappleExpect(hook.model == "models/projectiles/collier_grapple/hook.mdl", "MegaTF hook model");
    GrappleExpect(GrappleRopeCount() == 1 && hook.goalentity.skin == 0, "continuous rope while flying");
    GrappleExpect(pl.m_stilettoGrappleCharges == 2, "one charge spent");
    GrappleExpect(fabs(vlen(hook.velocity) - STILETTO_GRAPPLE_HOOK_SPEED_QUAKE) < 0.01, "flight speed unchanged");
    entity oldHull = spawn();
    setsize(oldHull, [-4,-4,-4], [4,4,4]);
    setmodel(oldHull, "progs/s_spike.mdl");
    GrappleExpect(hook.mins == oldHull.mins && hook.maxs == oldHull.maxs, "original collision bounds");
    remove(oldHull);
    setorigin(hook, [320,0,1044]);
    GrappleTestLatch(hook);
    GrappleExpect(pl.m_pmoveHookVelocity == hook.origin && hook.solid == SOLID_NOT, "latch still anchors");
    setorigin(pl, [40,20,1024]);
    GrappleTestUpdate(hook);
    entity rope = hook.goalentity;
    GrappleExpect(rope.owner == pl && rope.enemy == hook && rope.skin == 1, "rope tracks owner and latched hook");
    GrappleExpect(rope.solid == SOLID_NOT && rope.model == "", "rope adds no collision or link models");
    setorigin(pl, hook.origin - [20,0,0]);
    GrappleTestUpdate(hook);
    GrappleExpect(GrappleRopeCount() == 1 && pl.m_hook == hook, "close approach keeps rope connected");
    Grapple_Clear(pl);
    GrappleExpect(!pl.m_hook && pl.m_pmoveHookVelocity == g_vec_null, "release clears anchor");
    hook = GrappleTestFire();
    Grapple_BreakFromHit(pl);
    GrappleExpect(!pl.m_hook && GrappleRopeCount() == 0 && !pl.m_stilettoGrappleActionHeld, "damage removes flying hook and rope");
    hook = GrappleTestFire();
    pl.health = 0;
    GrappleTestUpdate(hook);
    GrappleExpect(!pl.m_hook && GrappleRopeCount() == 0, "death removes all visuals");
    hook = GrappleTestFire();
    pl.AddVFlags(VFL_FAKESPEC);
    GrappleTestUpdate(hook);
    GrappleExpect(!pl.m_hook && GrappleRopeCount() == 0, "spectating removes all visuals");
    hook = GrappleTestFire();
    pl.m_hook = world;
    GrappleTestUpdate(hook);
    GrappleExpect(GrappleRopeCount() == 0, "orphaned hook removes its rope");
    for (int i = 0; i < 16; i++) { GrappleTestFire(); Grapple_Clear(pl); }
    GrappleExpect(GrappleRopeCount() == 0, "repeated fire and release leave no rope");

    /* Isolate the Parallel Play inheritance check from the test map. */
    bool savedParallel = g_ppInitialized;
    int savedGeneration = g_ppGeneration[2];
    g_ppInitialized = true; g_ppGeneration[2] = 7;
    PP_Assign(pl, 2);
    PP_Assign(grappleTestWall, 2);
    hook = GrappleTestFire();
    bool masksOK = hook && hook.pp_instance == 2;
    rope = hook.goalentity;
    masksOK = masksOK && rope.pp_instance == 2 && rope.pp_generation == 7
        && rope.dimension_seen == hook.dimension_seen;
    GrappleExpect(masksOK, "rope stay in owner's Parallel Play instance");
    Grapple_Clear(pl);
    PP_Assign(pl, 0); PP_Assign(grappleTestWall, 0);
    g_ppInitialized = savedParallel; g_ppGeneration[2] = savedGeneration;
    print(sprintf("GRAPPLE_DONE %i checks %i failures\n", grappleChecks, grappleFailures));

    if (cvar("grapple_visual_preview")) {
        hook = GrappleTestFire();
        setorigin(hook, [320,0,1044]);
        GrappleTestLatch(hook);
        GrappleTestUpdate(hook);
        hook.pvsflags = PVSF_IGNOREPVS;
        forceinfokey(world, "grapple_hook", ftos(num_for_edict(hook)));
        pl.pvsflags = PVSF_IGNOREPVS;
        precache_model(pl.GetDefString("model"));
        pl.SetModel(pl.GetDefString("model"));
        pl.entityDefID = EntityDef_NetIDFromName("hero_collier");
        pl.SendFlags = -1;
        forceinfokey(world, "grapple_owner", ftos(num_for_edict(pl)));
    } else {
        localcmd("quit\n");
    }
}
__wrap void StartFrame(void)
{
    prior();
    if (grappleTestsRan) {
        if (cvar("grapple_visual_preview") && grappleTestPlayer.m_hook) {
            if (cvar("grapple_preview_phase") == 2) grappleTestPlayer.m_pmoveHookVelocity = g_vec_null;
            if (cvar("grapple_preview_phase") == 3) setorigin(grappleTestPlayer.m_hook, [40,0,1044]);
            if (cvar("grapple_preview_phase") == 4) Grapple_Clear(grappleTestPlayer);
        }
        return;
    }
    if (time < 2) return;
    grappleTestsRan = true;
    GrappleRunTests();
}
