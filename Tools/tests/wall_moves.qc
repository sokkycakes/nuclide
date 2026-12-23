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

void WallTests(void) {
    vector alongAng;
    vector v;
    float zStart;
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

    /* 1. moving along the wall, airborne, holding forward: run starts */
    WallReset(pl, g_wallAlong * 380 - g_wallNorm * 20);
    zStart = pl.origin[2];
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallExpect(pl.HasVFlags(VFL_WALLRUN), "airborne along-wall movement starts a wall run");
    WallExpect(pl.m_stilettoAirDodgeCharges == 1, "starting a run keeps the air dash");
    for (i = 0; i < 30; i++) WallCmd(pl, '400 0 0', 0, alongAng);
    v = pl.velocity; v[2] = 0;
    WallExpect(pl.HasVFlags(VFL_WALLRUN) && vlen(v) > 380, "run holds speed along the wall for 0.45s");
    WallExpect(fabs(pl.origin[2] - zStart) < 48, "run keeps height early on");
    pl.m_stilettoWallRunTime = 1.49;
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLRUN), "run times out after 1.5s");
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLRUN), "the same wall cannot be re-run straight away");

    /* 2. head-on into the wall: no run */
    WallReset(pl, -g_wallNorm * 400);
    WallCmd(pl, '400 0 0', 0, vectoangles(-g_wallNorm));
    WallExpect(!pl.HasVFlags(VFL_WALLRUN), "running straight into the wall does not start a run");

    /* 3. too slow: no run */
    WallReset(pl, g_wallAlong * 120);
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLRUN), "slow movement does not start a run");

    /* 4. no move input: no run */
    WallReset(pl, g_wallAlong * 380);
    WallCmd(pl, '0 0 0', 0, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLRUN), "no move input does not start a run");

    /* 5. jump kicks off */
    WallReset(pl, g_wallAlong * 380);
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallCmd(pl, '400 0 0', INPUT_JUMP, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLRUN) && pl.velocity * g_wallNorm > 150 && pl.velocity[2] > 150,
        "jump kicks off the wall run");
    WallExpect(pl.m_stilettoAirDodgeCharges == 1, "the kick does not spend the air dash");

    /* 6. crouch held: slide down */
    WallReset(pl, g_wallAlong * 380);
    WallCmd(pl, '400 0 0', 0, alongAng);
    WallCmd(pl, '400 0 0', INPUT_CROUCH, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WALLRUN), "holding crouch ends the run");
    for (i = 0; i < 40; i++) WallCmd(pl, '400 0 0', INPUT_CROUCH, alongAng);
    WallExpect(pl.HasVFlags(VFL_STILETTO_WALL) && pl.velocity[2] < 0 && pl.velocity[2] >= -141,
        "crouch slides down the wall at the slow cap");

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

    /* 8. warpknife cling: pinned, free look, jump = boosted kick */
    WallReset(pl, '0 0 0');
    pl.m_stilettoAirStallTime = 1.5;
    pl.AddVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING);
    pl.m_stilettoWallNorm = g_wallNorm;
    WallCmd(pl, '400 0 0', 0, vectoangles(-g_wallNorm));
    WallExpect(vlen(pl.velocity) == 0 && pl.HasVFlags(VFL_WARP_CLING), "cling stays pinned with movement held");
    WallCmd(pl, '0 0 0', INPUT_JUMP, alongAng);
    v = pl.velocity; v[2] = 0;
    WallExpect(!pl.HasVFlags(VFL_WARP_CLING) && vlen(v) > 330 && pl.velocity[2] > 280
        && v * g_wallNorm > 50 && v * g_wallAlong > 150, "cling jump is a boosted kick toward the look direction");
    WallExpect(pl.m_stilettoAirDodgeCharges == 1 && pl.m_stilettoDashAddVel == g_vec_null, "cling kick is not also an air dash");
    WallReset(pl, '0 0 0');
    pl.m_stilettoAirStallTime = 1.5;
    pl.AddVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING);
    pl.m_stilettoWallNorm = g_wallNorm;
    WallCmd(pl, '0 0 0', INPUT_JUMP, vectoangles(-g_wallNorm));
    WallExpect(pl.velocity * g_wallNorm > 300, "looking into the wall still kicks out of it");

    /* 9. frozen after a long warp: cling actions wait */
    WallReset(pl, '0 0 0');
    pl.m_stilettoAirStallTime = 1.3;
    pl.AddVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING | VFL_FROZEN);
    pl.m_stilettoWallNorm = g_wallNorm;
    WallCmd(pl, '0 0 0', INPUT_JUMP, alongAng);
    WallExpect(pl.HasVFlags(VFL_WARP_CLING) && vlen(pl.velocity) == 0, "frozen cling ignores jump");

    /* 10. cling dash: linear, then a wall run at speed */
    WallReset(pl, '0 0 0');
    pl.m_stilettoAirStallTime = 1.5;
    pl.AddVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING);
    pl.m_stilettoWallNorm = g_wallNorm;
    WallCmd(pl, '0 0 0', 0, alongAng);
    zStart = pl.origin[2];
    WallCmd(pl, '0 0 0', INPUT_HERO_TOOL, alongAng);
    WallExpect(!pl.HasVFlags(VFL_WARP_CLING) && pl.m_stilettoClingDashTime > 0, "tool on the cling starts the dash");
    HeroActions_WarpknifePress(pl);
    WallExpect(!pl.m_heroWarpKnife, "the dash press does not throw a warpknife");
    WallCmd(pl, '400 0 0', INPUT_HERO_TOOL, alongAng);
    v = pl.velocity;
    WallExpect(pl.HasVFlags(VFL_WALLRUN) || fabs(vlen(v) - 900) < 1, "dash is linear at 900u/s");
    for (i = 0; i < 20; i++) WallCmd(pl, '400 0 0', 0, alongAng);
    v = pl.velocity; v[2] = 0;
    WallExpect(pl.HasVFlags(VFL_WALLRUN) && vlen(v) > 450, "dash along the wall carries into a fast wall run");
    WallExpect(fabs(pl.origin[2] - zStart) < 32, "dash along the wall stays level");

    WallReset(pl, '0 0 0');
    pl.m_stilettoAirStallTime = 1.5;
    pl.AddVFlags(VFL_STILETTO_WALL | VFL_WARP_CLING);
    pl.m_stilettoWallNorm = g_wallNorm;
    WallCmd(pl, '0 0 0', 0, vectoangles(-g_wallNorm));
    WallCmd(pl, '0 0 0', INPUT_HERO_TOOL, vectoangles(-g_wallNorm + '0 0 0.4'));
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
