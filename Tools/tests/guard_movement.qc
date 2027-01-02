/* Guard is blocked, and drops, during movement abilities (sokky, 2026-12-23).
 * Append to base/src/server/progs.src; prints GUARD_MOVE_PASS. */
int guardMoveChecks;
void GuardMoveExpect(bool result, string label) {
    if (!result) error(strcat("GUARD_MOVE_FAIL: ", label));
    guardMoveChecks++;
}
void GuardMoveReset(ncPlayer pl) {
    HeroActions_ClearGuard(pl);
    Stiletto_Lunge_Clear(pl);
    pl.m_heroWarpTime = pl.m_heroWarpRecovery = 0;
    pl.m_nuclideFlags &= ~(VFL_FROZEN | VFL_WARP_CLING);
    pl.m_stilettoClingWindup = pl.m_stilettoClingDashTime = 0;
    pl.m_pmoveHookVelocity = g_vec_null;
    if (((ncActor)pl).m_hook) { remove(((ncActor)pl).m_hook); ((ncActor)pl).m_hook = __NULL__; }
    pl.m_julietDashRecovery = 0;
    pl.m_julietCharging = 0;
}
/* step 0 sets the move, 1 clears it. */
void GuardMoveSet(ncPlayer pl, int which, bool on) {
    switch (which) {
    case 0: pl.m_stilettoLungeLaunch = on ? STILETTO_LUNGE_LAUNCH_QUICK : 0; break;
    case 1: pl.m_stilettoLungeFlight = on ? 1 : 0; break;
    case 2: pl.m_heroWarpTime = on ? 1.0 : 0; break;
    case 3: pl.m_heroWarpRecovery = on ? 0.5 : 0; break;
    case 4: if (on) pl.m_nuclideFlags |= VFL_FROZEN; else pl.m_nuclideFlags &= ~VFL_FROZEN; break;
    case 5: if (on) pl.m_nuclideFlags |= VFL_WARP_CLING; else pl.m_nuclideFlags &= ~VFL_WARP_CLING; break;
    case 6: pl.m_stilettoClingWindup = on ? 0.3 : 0; break;
    case 7: pl.m_stilettoClingDashTime = on ? 0.1 : 0; break;
    case 8:
        if (on) ((ncActor)pl).m_hook = spawn();
        else if (((ncActor)pl).m_hook) { remove(((ncActor)pl).m_hook); ((ncActor)pl).m_hook = __NULL__; }
        break;
    case 9: pl.m_pmoveHookVelocity = on ? '0 0 100' : g_vec_null; break;
    case 10: pl.m_julietDashRecovery = on ? 0.2 : 0; break;
    }
}
string GuardMoveName(int which) {
    switch (which) {
    case 0: return "lunge launch";
    case 1: return "lunge flight";
    case 2: return "warp travel";
    case 3: return "warp recovery";
    case 4: return "warp stun";
    case 5: return "warp wall cling";
    case 6: return "cling windup";
    case 7: return "cling dash";
    case 8: return "grapple hook out";
    case 9: return "grapple latched";
    case 10: return "juliet dodge";
    }
    return "?";
}
void GuardMoveTests(void) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = pl.declclass = "hero_archstiletto";
    pl.health = 8;
    pl.m_exLaserCastEnd = 0;

    GuardMoveReset(pl);
    HeroActions_SetGuardHeld(pl, true);
    GuardMoveExpect(pl.m_heroGuardState == HERO_GUARD_HELD, "guard raises with no movement ability");
    GuardMoveReset(pl);

    for (int w = 0; w < 11; w++) {
        string n = GuardMoveName(w);
        /* Press during the move: nothing. */
        GuardMoveSet(pl, w, true);
        GuardMoveExpect(HeroActions_InMovementAbility(pl), strcat(n, " counts as a movement ability"));
        HeroActions_SetGuardHeld(pl, true);
        GuardMoveExpect(pl.m_heroGuardState == HERO_GUARD_OFF, strcat("guard press ignored during ", n));
        GuardMoveExpect(!HeroActions_IsGuardActive(pl), strcat("guard inactive during ", n));
        GuardMoveSet(pl, w, false);
        /* Guard already up: the move drops it with no linger. */
        HeroActions_SetGuardHeld(pl, true);
        GuardMoveExpect(pl.m_heroGuardState == HERO_GUARD_HELD, strcat("guard raises after ", n));
        GuardMoveSet(pl, w, true);
        HeroActions_UpdateGuard(pl);
        GuardMoveExpect(pl.m_heroGuardState == HERO_GUARD_OFF && !pl.m_heroGuardHeld,
            strcat(n, " drops a raised guard"));
        GuardMoveReset(pl);
    }

    /* Lunge crouch charge alone is not the lunge. */
    pl.m_stilettoLungeCharging = 1;
    GuardMoveExpect(!HeroActions_InMovementAbility(pl), "crouch charge does not block guard");
    pl.m_stilettoLungeCharging = 0;
    /* Juliet charging: guard still goes up and stores the charge. */
    pl.m_julietCharging = 1;
    pl.m_julietChargeLevel = 0.5;
    HeroActions_SetGuardHeld(pl, true);
    GuardMoveExpect(pl.m_heroGuardState == HERO_GUARD_HELD && !pl.m_julietCharging
        && pl.m_julietChargeLevel == 0.5, "guard while charging stores the charge");
    GuardMoveReset(pl);

    pl.Destroy();
    print(sprintf("GUARD_MOVE_PASS: %i native assertions\n", guardMoveChecks));
    localcmd("quit\n");
}
int guardMoveRan;
__wrap void StartFrame(void) {
    prior();
    if (!guardMoveRan && time > 2) { guardMoveRan = 1; GuardMoveTests(); }
}
