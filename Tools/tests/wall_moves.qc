/* Native regression for stiletto_wallrun.qc: wall run start and end rules,
 * jump kick-off, crouch slide, double-tap wall drop, warpknife cling kick
 * and cling dash into a wall run. Runs real Physics_Run commands against the
 * loaded map's walls. Prints WALL_MOVES_PASS on success. */
int wallChecks;
void WallExpect(bool result, string label) {
    if (!result) error(strcat("WALL_MOVES_FAIL: ", label));
    print(strcat("WALL_MOVES_OK: ", label, "\n"));
    wallChecks++;
}
class WallPlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void WallPlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}

vector g_wallSpot;	/* hull origin 2u off a tall wall, well above the floor */
vector g_wallNorm;	/* that wall's normal */
vector g_wallAlong;	/* a horizontal direction along it */

/* Find a tall flat wall: from spawn points, look in eight directions for a
 * vertical plane that stays flat across 400u of run and 160u of height. */
bool WallFind(entity pl) {
    entity sp;
    float yaw;
    float h;
    vector start;
    vector dir;
    vector n;
    vector along;
    vector spot;
    float ok;
    float k;
    for (sp = world; (sp = find(sp, ::classname, "info_player_deathmatch"));) {
      for (h = 64; h <= 512; h += 32) {
        for (yaw = 0; yaw < 360; yaw += 45) {
            makevectors([0, yaw, 0]);
            dir = v_forward;
            start = sp.origin + [0, 0, h];
            tracebox(start, pl.mins, pl.maxs, start, MOVE_NORMAL, pl);
            if (trace_startsolid) continue;
            tracebox(start, pl.mins, pl.maxs, start + dir * 800, MOVE_NORMAL, pl);
            if (trace_fraction >= 1 || fabs(trace_plane_normal[2]) > 0.05) continue;
            n = trace_plane_normal;
            spot = trace_endpos + n * 2;
            along = normalize(crossproduct(n, '0 0 1'));
            /* floor clearance below, and the wall runs on both ways */
            tracebox(spot, pl.mins, pl.maxs, spot - '0 0 160', MOVE_NORMAL, pl);
            if (trace_fraction < 1) continue;
            ok = 1;
            for (k = -1; k <= 1; k += 2) {
                tracebox(spot, pl.mins, pl.maxs, spot + along * 400 * k, MOVE_NORMAL, pl);
                if (trace_fraction < 1) ok = 0;
                tracebox(spot + along * 400 * k, pl.mins, pl.maxs, spot + along * 400 * k - n * 8, MOVE_NORMAL, pl);
                if (trace_fraction >= 1 || trace_plane_normal * n < 0.99) ok = 0;
                tracebox(spot + along * 300 * k - '0 0 160', pl.mins, pl.maxs, spot + along * 300 * k - '0 0 160' - n * 8, MOVE_NORMAL, pl);
                if (trace_fraction >= 1 || trace_plane_normal * n < 0.99) ok = 0;
            }
            if (!ok) continue;
            g_wallSpot = spot;
            g_wallNorm = n;
            g_wallAlong = along;
            return true;
        }
      }
    }
    return false;
}

void WallCmd(WallPlayer pl, vector move, int buttons, vector ang) {
    input_movevalues = move;
    input_buttons = buttons;
    input_angles = ang;
    input_timelength = 0.015;
    input_impulse = 0;
    pl.v_angle = ang;
    pl.Physics_Run();
    time += 0.015;
}

void WallReset(WallPlayer pl, vector vel) {
    setorigin(pl, g_wallSpot);
    pl.velocity = vel;
    pl.flags &= ~FL_ONGROUND;
    pl.m_nuclideFlags = 0;
    Stiletto_WallMoves_Clear(pl);
    pl.m_stilettoWallRunLockTime = 0;
    pl.m_stilettoWallJumpCooldown = 0;
    pl.m_stilettoAirStallTime = 0;
    pl.m_stilettoDashAddVel = g_vec_null;
    pl.m_stilettoAirDodgeCharges = 1;
    pl.m_stilettoPrevButtons = 0;
}

void WallClingSetup(WallPlayer pl) {
    WallReset(pl, '0 0 0');
    pl.m_stilettoAirStallTime = 1.5;
    pl.AddVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING);
    pl.m_stilettoWallNorm = g_wallNorm;
}
/* idle on the cling until the windup fires; returns the idle commands run */
float WallClingWait(WallPlayer pl, vector ang) {
    float k;
    for (k = 0; k < 80 && pl.m_stilettoClingWindupAct != 0; k++) {
        if (vlen(pl.velocity) != 0 || !pl.HasVFlags(VFL_WARP_CLING)) break;
        WallCmd(pl, '0 0 0', 0, ang);
    }
    return k;
}

void WallTests(void) {
    vector alongAng;
    vector v;
    float zStart;
    float n;
    ncProjectile wk;
    int i;
    float savedStep = input_timelength;
    WallPlayer pl = spawn(WallPlayer);
    pl.classname = pl.declclass = "hero_vagrant";
    pl.flags |= FL_CLIENT;
    pl._UpdatePMoveVars();
    pl.MakePlayer();
    pl.health = pl.max_health = 20;

    WallExpect(WallFind(pl), "found a tall flat wall on the map");
    alongAng = vectoangles(g_wallAlong);
    alongAng[0] = 0;

    /* 1. touching the wall in the air sticks by itself: slow fall, pulled in */
    WallReset(pl, '0 0 0');
    for (i = 0; i < 60; i++) WallCmd(pl, '0 0 0', 0, alongAng);
    WallExpect(pl.HasVFlags(VFL_STILETTO_WALL) && pl.velocity[2] < -100 && pl.velocity[2] >= -141,
        "airborne on a wall with nothing held clings and slides at the slow cap");
    WallExpect(!pl.HasVFlags(VFL_WALLRUN), "the old held-speed run stays off");
    WallReset(pl, '0 0 0');
    for (i = 0; i < 20; i++) WallCmd(pl, '0 0 0', 0, alongAng);
    WallExpect(pl.velocity[2] > -170 && pl.velocity[2] < -100, "cling uses half gravity (about 120u/s after 0.3s)");

    /* 2. moving along the wall keeps the speed while clinging */
    WallReset(pl, g_wallAlong * 400);
    for (i = 0; i < 30; i++) WallCmd(pl, '400 0 0', 0, alongAng);
    v = pl.velocity; v[2] = 0;
    WallExpect(pl.HasVFlags(VFL_STILETTO_WALL) && v * g_wallAlong > 350 && pl.velocity[2] >= -141,
        "running along the wall keeps horizontal speed and the slow fall");

    /* 3. drifting away is cancelled, steering away lets go */
    WallReset(pl, g_wallNorm * 60);
    WallCmd(pl, '0 0 0', 0, alongAng);
    WallExpect(pl.velocity * g_wallNorm <= 0.01, "drift away from the wall is cancelled");
    WallReset(pl, '0 0 0');
    for (i = 0; i < 30; i++) WallCmd(pl, '400 0 0', 0, vectoangles(g_wallNorm));
    WallExpect(!pl.HasVFlags(VFL_STILETTO_WALL), "holding a direction away from the wall lets go");

    /* 4. jump kicks off */
    WallReset(pl, g_wallAlong * 300);
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallCmd(pl, '400 0 0', INPUT_JUMP, alongAng);
    for (i = 0; i < 6; i++) WallCmd(pl, '400 0 0', INPUT_JUMP, alongAng);
    WallExpect(pl.velocity * g_wallNorm > 150 && pl.velocity[2] > 150, "jump kicks off the wall");
    WallExpect(pl.m_stilettoAirDodgeCharges == 1, "the kick does not spend the air dash");

    /* 5. crouch held: slide down faster, still on the wall */
    WallReset(pl, '0 0 0');
    for (i = 0; i < 30; i++) WallCmd(pl, '0 0 0', INPUT_CROUCH, alongAng);
    WallExpect(pl.HasVFlags(VFL_STILETTO_WALL) && pl.velocity[2] < -300 && pl.velocity[2] >= -421,
        "holding crouch slides down the wall faster");
    WallReset(pl, g_wallNorm * 60);
    WallCmd(pl, '0 0 0', INPUT_CROUCH, alongAng);
    WallExpect(pl.velocity * g_wallNorm <= 0.01, "the crouch slide also stays on the wall");

    /* 7. double-tap crouch: straight drop, still on the wall */
    WallReset(pl, g_wallAlong * 380);
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallCmd(pl, '400 0 0', INPUT_CROUCH, alongAng);
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallCmd(pl, '400 0 0', INPUT_CROUCH, alongAng);
    WallExpect(pl.HasVFlags(VFL_WALLDROP), "crouch double-tap starts the wall drop");
    WallCmd(pl, '400 0 0', INPUT_CROUCH, alongAng);
    v = pl.velocity; v[2] = 0;
    WallExpect(pl.velocity[2] < -700 && vlen(v - (v * g_wallNorm) * g_wallNorm) < 1
        && pl.HasVFlags(VFL_STILETTO_WALL), "drop goes straight down and stays on the wall");
    WallCmd(pl, '400 0 0', INPUT_JUMP | INPUT_CROUCH, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLDROP) && pl.velocity * g_wallNorm > 150, "jump during the drop kicks off");
    WallReset(pl, g_wallAlong * 380);
    WallCmd(pl, '400 0 0', INPUT_CROUCH, alongAng);
    for (i = 0; i < 25; i++) WallCmd(pl, '400 0 0', 0, alongAng);
    WallCmd(pl, '400 0 0', INPUT_CROUCH, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLDROP), "taps further apart than 0.3s do not drop");

    /* 8. warpknife cling: pinned, free look; jump winds up 0.6s, then a boosted kick */
    WallClingSetup(pl);
    WallCmd(pl, '400 0 0', 0, vectoangles(-g_wallNorm));
    WallExpect(vlen(pl.velocity) == 0 && pl.HasVFlags(VFL_WARP_CLING), "cling stays pinned with movement held");
    WallCmd(pl, '0 0 0', INPUT_JUMP, alongAng);
    WallExpect(pl.HasVFlags(VFL_WARP_CLING) && vlen(pl.velocity) == 0 && pl.m_stilettoClingWindup > 0,
        "jump on the cling starts a windup, still on the wall");
    n = WallClingWait(pl, alongAng);
    WallExpect(fabs(n * 0.015 - 0.6) < 0.02, sprintf("kick fires after the 0.6s windup (%f s)", n * 0.015 + 0.015));
    v = pl.velocity; v[2] = 0;
    WallExpect(!pl.HasVFlags(VFL_WARP_CLING) && vlen(v) > 330 && pl.velocity[2] > 280
        && v * g_wallNorm > 50 && v * g_wallAlong > 150, "cling jump is a boosted kick toward the look direction");
    WallExpect(pl.m_stilettoAirDodgeCharges == 1 && pl.m_stilettoDashAddVel == g_vec_null, "cling kick is not also an air dash");
    WallClingSetup(pl);
    pl.m_stilettoAirStallTime = 0.2;
    WallCmd(pl, '0 0 0', INPUT_JUMP, vectoangles(-g_wallNorm));
    WallClingWait(pl, vectoangles(-g_wallNorm));
    WallExpect(pl.velocity * g_wallNorm > 300, "windup keeps the cling alive past its timer; looking into the wall still kicks out of it");
    WallClingSetup(pl);
    WallCmd(pl, '0 0 0', INPUT_JUMP, alongAng);
    for (i = 0; i < 10; i++) WallCmd(pl, '0 0 0', 0, alongAng);
    WallCmd(pl, '0 0 0', INPUT_CROUCH, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WARP_CLING) && pl.m_stilettoClingWindup == 0 && pl.velocity[2] <= 0,
        "crouch during the windup lets go without kicking");

    /* 9. warping onto a wall: flush against it, no long-warp freeze */
    WallReset(pl, '0 0 0');
    wk = (ncProjectile)ncProjectile_SpawnDef("projectile_vagrant_warpknife", pl);
    setorigin(wk, g_wallSpot - g_wallNorm * 14 + g_wallAlong * 40);
    wk.m_lastPlaneNormal = g_wallNorm;
    pl.m_heroWarpKnife = wk;
    HeroActions_WarpknifeTeleport(pl, 900);
    tracebox(pl.origin, pl.mins, pl.maxs, pl.origin - g_wallNorm * 8, MOVE_NORMAL, pl);
    WallExpect(pl.HasVFlags(VFL_WARP_CLING) && trace_fraction * 8 < 0.25,
        sprintf("warp cling touches the wall (gap %f)", trace_fraction * 8));
    WallExpect(!pl.HasVFlags(VFL_FROZEN), "a long warp onto a wall does not freeze Vagrant");
    WallExpect(fabs(pl.m_stilettoAirStallTime - 2.5) < 0.01, "the warp cling lasts 2.5s");
    /* the warp's own right click reaches pmove a frame late, still held */
    for (i = 0; i < 60; i++) WallCmd(pl, '0 0 0', INPUT_HERO_TOOL, alongAng);
    WallExpect(pl.HasVFlags(VFL_WARP_CLING) && pl.m_stilettoClingWindup == 0 && pl.m_stilettoClingDashTime == 0,
        "the right click that warped does not start a dash");
    WallCmd(pl, '0 0 0', 0, alongAng);
    WallCmd(pl, '0 0 0', INPUT_HERO_TOOL, alongAng);
    WallExpect(pl.m_stilettoClingWindup > 0 && pl.m_stilettoClingWindupAct == 2, "a new right click on the wall starts the dash windup");
    WallReset(pl, '0 0 0');
    wk = (ncProjectile)ncProjectile_SpawnDef("projectile_vagrant_warpknife", pl);
    setorigin(wk, g_wallSpot - g_wallNorm * 14 + g_wallAlong * 40);
    wk.m_lastPlaneNormal = g_wallNorm;
    pl.m_heroWarpKnife = wk;
    HeroActions_WarpknifeTeleport(pl, 900);
    WallCmd(pl, '0 0 0', INPUT_JUMP, alongAng);
    WallExpect(pl.m_stilettoClingWindup > 0, "jump works right after a long warp onto a wall");
    WallReset(pl, '0 0 0');
    wk = (ncProjectile)ncProjectile_SpawnDef("projectile_vagrant_warpknife", pl);
    setorigin(wk, g_wallSpot - g_wallNorm * 14 + g_wallAlong * 40);
    wk.m_lastPlaneNormal = g_wallNorm;
    pl.m_heroWarpKnife = wk;
    HeroActions_WarpknifeTeleport(pl, 900);
    for (i = 0; i < 150; i++) WallCmd(pl, '0 0 0', 0, alongAng);
    WallExpect(pl.HasVFlags(VFL_WARP_CLING) && vlen(pl.velocity) == 0, "with no input Vagrant stays on the wall (2.25s)");
    for (i = 0; i < 30; i++) WallCmd(pl, '0 0 0', 0, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WARP_CLING) && pl.m_stilettoClingDashTime == 0, "and lets go after 2.5s without dashing");

    /* 10. cling dash: windup, then linear, then fast along the wall */
    WallClingSetup(pl);
    WallCmd(pl, '0 0 0', 0, alongAng);
    zStart = pl.origin[2];
    WallCmd(pl, '0 0 0', INPUT_HERO_TOOL, alongAng);
    WallExpect(pl.HasVFlags(VFL_WARP_CLING) && pl.m_stilettoClingWindup > 0, "tool on the cling starts a windup");
    HeroActions_WarpknifePress(pl);
    WallExpect(!pl.m_heroWarpKnife, "the dash press does not throw a warpknife");
    n = WallClingWait(pl, alongAng);
    WallExpect(fabs(n * 0.015 - 0.6) < 0.02 && pl.m_stilettoClingDashTime > 0, "dash fires after the 0.6s windup");
    WallCmd(pl, '400 0 0', 0, alongAng);
    v = pl.velocity;
    WallExpect(fabs(vlen(v) - 900) < 1, "dash is linear at 900u/s");
    for (i = 0; i < 20; i++) WallCmd(pl, '400 0 0', 0, alongAng);
    v = pl.velocity; v[2] = 0;
    WallExpect(pl.HasVFlags(VFL_STILETTO_WALL) && v * g_wallAlong > 450, "dash along the wall carries into a fast cling along it");
    WallExpect(fabs(pl.origin[2] - zStart) < 40, "dash along the wall stays near level");

    WallClingSetup(pl);
    WallCmd(pl, '0 0 0', 0, vectoangles(-g_wallNorm));
    WallCmd(pl, '0 0 0', INPUT_HERO_TOOL, vectoangles(-g_wallNorm));
    WallClingWait(pl, vectoangles(-g_wallNorm + '0 0 0.4'));
    WallCmd(pl, '0 0 0', 0, vectoangles(-g_wallNorm + '0 0 0.4'));
    WallExpect(pl.velocity * g_wallNorm > -1 && pl.velocity[2] > 300, "dash aimed into the wall slides up it instead");
    for (i = 0; i < 20; i++) WallCmd(pl, '0 0 0', 0, alongAng);
    WallExpect(pl.m_stilettoClingDashTime == 0, "dash ends");

    pl.Destroy();
    input_timelength = savedStep;
    print(sprintf("WALL_MOVES_PASS: %i native assertions\n", wallChecks));
    localcmd("quit\n");
}
int wallRan;
__wrap void StartFrame(void) {
    prior();
    if (!wallRan && time > 2) { wallRan = 1; WallTests(); }
}
