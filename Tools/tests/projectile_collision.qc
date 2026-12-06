/* Real projectile launch bounds and native swept-box collision regression. */
int projectileCollisionRan, projectileCollisionChecks;
static void ProjectileCollisionExpect(bool ok, string label) {
    if (!ok) error(strcat("PROJECTILE_COLLISION_FAIL: ", label));
    projectileCollisionChecks++;
}
__wrap void StartFrame(void) {
    prior();
    if (projectileCollisionRan || time < 2) return;
    projectileCollisionRan = 1;
    ncPlayer pl = spawn(ncPlayer);
    pl.health = 100;
    ncProjectile v = ncProjectile_SpawnDefAtPosition("projectile_vagrant_throwknife", pl, '0 0 4096', '0 0 0');
    ProjectileCollisionExpect(vlen(v.mins - '0 -5.48578 -5.48578') < 0.001 && vlen(v.maxs - '49.706616 5.48578 5.48578') < 0.001, "Vagrant hull matches scaled spike geometry");
    ncProjectile c = ncProjectile_SpawnDefAtPosition("projectile_collier", pl, '0 200 4096', '0 0 0');
    ProjectileCollisionExpect(vlen(c.mins - '0 -12.426654 -12.426654') < 0.001 && vlen(c.maxs - '49.706616 12.426654 12.426654') < 0.001, "Collier collision matches exported solid capsule, excluding flare");
    ProjectileCollisionExpect(c.scale == 1, "Collier baked geometry is not scaled twice");
    ProjectileCollisionExpect(c.model == "models/projectiles/collier_bullet.iqm" && fabs(c.maxs[0]-v.maxs[0]) < 0.001, "Godot bullet keeps previous body length");
    ncProjectile warp = ncProjectile_SpawnDefAtPosition("projectile_vagrant_warpknife", pl, '0 400 4096', '0 0 0');
    ProjectileCollisionExpect(warp.mins == '-20 -20 -20' && warp.maxs == '20 20 20', "warpknife unchanged by primary-only opt-in");
    entity target = spawn();
    target.solid = SOLID_BBOX;
    setsize(target, '-16 -16 -16', '16 16 16');
    setorigin(target, '128 0 4096');
    tracebox('64 22 4096', v.mins, v.maxs, '192 22 4096', MOVE_NORMAL, v);
    ProjectileCollisionExpect(trace_fraction == 1, "Vagrant misses beyond 21.486-unit combined half-width");
    tracebox('64 21 4096', v.mins, v.maxs, '192 21 4096', MOVE_NORMAL, v);
    ProjectileCollisionExpect(trace_ent == target, "Vagrant hits inside combined half-width");
    tracebox('64 29 4096', c.mins, c.maxs, '192 29 4096', MOVE_NORMAL, c);
    ProjectileCollisionExpect(trace_fraction == 1, "Collier misses beyond 28.427-unit combined half-width");
    tracebox('64 28 4096', c.mins, c.maxs, '192 28 4096', MOVE_NORMAL, c);
    ProjectileCollisionExpect(trace_ent == target, "Collier hits inside combined half-width");
    v.SetAngles('0 90 0'); v.UpdateRotatedCollisionBounds();
    ProjectileCollisionExpect(vlen(v.mins - '-5.48578 0 -5.48578') < 0.001 && vlen(v.maxs - '5.48578 49.706616 5.48578') < 0.001, "Vagrant hull follows 90-degree yaw");
    v.SetAngles('0 180 0'); v.UpdateRotatedCollisionBounds();
    ProjectileCollisionExpect(vlen(v.mins - '-49.706616 -5.48578 -5.48578') < 0.001 && vlen(v.maxs - '0 5.48578 5.48578') < 0.001, "Vagrant hull follows reverse aim");
    v.SetAngles('90 0 0'); v.UpdateRotatedCollisionBounds();
    ProjectileCollisionExpect(vlen(v.mins - '-5.48578 -5.48578 -49.706616') < 0.001 && vlen(v.maxs - '5.48578 5.48578 0') < 0.001, "Vagrant hull follows vertical aim");
    v.Launch('0 0 4096', '0 45 0', 0, 0, 0);
    ProjectileCollisionExpect(vlen(v.mins - '-3.879035 -3.879035 -5.48578') < 0.001 && vlen(v.maxs - '39.026911 39.026911 5.48578') < 0.001, "diagonal relaunch encloses rotated model without compounding scale");
    c.Launch('0 200 4096', '0 45 0', 0, 0, 0);
    ProjectileCollisionExpect(vlen(c.mins - '-8.786969 -8.786969 -12.426654') < 0.001 && vlen(c.maxs - '43.93486 43.93486 12.426654') < 0.001, "Collier diagonal launch encloses capsule without compounded scale");
    c.Launch('0 200 4096', '90 0 0', 0, 0, 0);
    ProjectileCollisionExpect(vlen(c.mins - '-12.426654 -12.426654 -49.706616') < 0.001 && vlen(c.maxs - '12.426654 12.426654 0') < 0.001, "Collier vertical launch encloses capsule");
    ncProjectile j = ncProjectile_SpawnDefAtPosition("projectile_juliet_min", pl, '0 600 4096', '0 0 0');
    ProjectileCollisionExpect(j.modelindex == c.modelindex && j.scale == c.scale, "Juliet zero-charge model and scale match Collier");
    ProjectileCollisionExpect(j.traileffectnum != 0 && j.traileffectnum == c.traileffectnum, "Juliet zero-charge trail matches Collier");
    ProjectileCollisionExpect(vlen(j.mins - '0 -3.429 -3.429') < 0.001 && vlen(j.maxs - '31.068 3.429 3.429') < 0.001, "Juliet zero-charge gameplay collision preserved");
    // Real sight target: the off-center cannon must converge on the crosshair.
    setorigin(target, '400 600 4096');
    j.Launch('0 600 4096', '0 0 0', 0, 0, 0);
    ProjectileCollisionExpect(vlen(j.origin-'22.567 595.67091 4087.18668') < 0.01,
        "Juliet launch matches measured first-person muzzle");
    vector aimHit = j.origin + normalize(j.velocity) * ((384-j.origin[0])/normalize(j.velocity)[0]);
    ProjectileCollisionExpect(vlen(aimHit-'384 600 4096') < 0.05,
        "muzzle trajectory converges on crosshair target");
    ProjectileCollisionExpect(fabs(vlen(j.velocity)-1380) < 0.01,
        "muzzle convergence preserves projectile speed");
    j.Launch('0 900 4096', '0 90 0', 0, 0, 0);
    ProjectileCollisionExpect(vlen(j.origin-'4.32909 922.567 4087.18668') < 0.02,
        "muzzle offset follows view yaw");
    vector pitched = '30 45 0';
    vector expected = '0 1200 4096' + anglesToForward(pitched)*22.567
        + anglesToRight(pitched)*4.32909 + anglesToUp(pitched)*-8.81332;
    j.Launch('0 1200 4096', pitched, 0, 0, 0);
    ProjectileCollisionExpect(vlen(j.origin-expected) < 0.02,
        "muzzle offset follows view pitch");
    ncProjectile charged = ncProjectile_SpawnDefAtPosition("projectile_juliet_full", pl, '0 1500 4096', '0 0 0');
    ProjectileCollisionExpect(vlen(charged.origin-'22.567 1495.67091 4087.18668') < 0.02,
        "full charge inherits the same muzzle socket without double offset");
    ProjectileCollisionExpect(fabs(vlen(charged.velocity)-70) < 0.01,
        "full charge retains slow projectile speed");
    entity cover = spawn();
    cover.solid = SOLID_BBOX;
    setsize(cover, '-1 -64 -64', '1 64 64');
    setorigin(cover, '45 600 4096');
    j.Launch('0 600 4096', '0 0 0', 0, 0, 0);
    ProjectileCollisionExpect(j.origin[0] < 22 && j.origin[0]+j.maxs[0] <= 44.1,
        "muzzle sweep keeps entire projectile on near side of thin cover");
    ProjectileCollisionExpect(j.velocity[0] > 0,
        "close cover never reverses the shot toward its owner");
    remove(cover); charged.Destroy();
    remove(target); j.Destroy(); v.Destroy(); c.Destroy(); warp.Destroy(); pl.Destroy();
    print(sprintf("PROJECTILE_COLLISION_PASS: %i native assertions\n", projectileCollisionChecks));
    localcmd("quit\n");
}
