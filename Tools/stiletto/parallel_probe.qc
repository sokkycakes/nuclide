/* Integration-only RuleC: exercises the production Duel/session implementation. */
#includelist
../../src/rules.src
../../base/src/rules/shared.qc
../../base/src/rules/arena.qc
../../base/src/rules/arena_session.qc
#endlist
#define CodeCallback_FrameStart Parallel_DuelFrame
#includelist
../../base/src/rules/duel.qc
#endlist
#undef CodeCallback_FrameStart

var int pp_testStage;
var float pp_testDeadline;
var entity pp_testPlayers[4];
var bool autocvar_parallel_probe_off = false;
var int pp_respawnRound;

void PP_Check(bool passed, string name)
{
    print(sprintf("PARALLEL_CHECK %s %s\n", passed ? "PASS" : "FAIL", name));
}

void CodeCallback_FrameStart(void)
{
    Parallel_DuelFrame();
    if (pp_testStage == 0 && time > 8) {
        int count = 0;
        for (entity pl = world; (pl = next.Player(pl));) {
            if (substring(pl.netname, 0, 8) != "Parallel") continue;
            if (count < 4) pp_testPlayers[count++] = pl;
        }
        if (count < 4) return;
        PP_Check(g_parallelPlay != autocvar_parallel_probe_off, "toggle_applied");
        for (int n = 0; n < 4; n++) {
            entity pl = pp_testPlayers[n];
            userinfo.SetString(pl, "*hero", n < 2 ? "hero_vagrant" : "hero_juliet");
            ents.Input(pl, "SetTeam", "1", pl);
            Arena_SetReady(Arena_PlayerMatch(pl), pl);
        }
        pp_testStage = 1;
        pp_testDeadline = time + 8;
    } else if (pp_testStage == 1 && time > pp_testDeadline) {
        if (autocvar_parallel_probe_off) {
            PP_Check(!g_parallelPlay && g_arenaMatchCount == 1, "off_single_context");
            PP_Check(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorCount(0) == 2 && g_arena[0].QueueCount == 2, "off_shared_duel_and_queue");
            PP_Check(serverinfo.GetString("arena_state") == "LIVE", "off_original_hud");
            print("PARALLEL_PROBE_DONE\n");
            pp_testStage = 9;
            return;
        }
        for (int n = 0; n < 4; n++) {
            entity pl = pp_testPlayers[n];
            print(sprintf("PARALLEL_PLAYER %s arena=%i health=%g origin=%v phase=%i\n", pl.netname, Arena_PlayerMatch(pl), pl.health, pl.origin, Arena_GetState(Arena_PlayerMatch(pl))));
            PP_Check(pl.health > 0 && (pl.flags & FL_ONGROUND), sprintf("grounded_%i", n));
        }
        PP_Check(Arena_PlayerMatch(pp_testPlayers[0]) == 1 && Arena_PlayerMatch(pp_testPlayers[1]) == 1 && Arena_PlayerMatch(pp_testPlayers[2]) == 2 && Arena_PlayerMatch(pp_testPlayers[3]) == 2, "two_pairs");
        PP_Check(Arena_GetState(1) == ARENA_LIVE && Arena_GetState(2) == ARENA_LIVE, "simultaneous_live");
        float previous = pp_testPlayers[2].health;
        combat.RadiusDamage(pp_testPlayers[2].origin, 80, 1, 1, pp_testPlayers[0], "");
        PP_Check(pp_testPlayers[2].health == previous, "cross_arena_damage_blocked");
        combat.RadiusDamage(pp_testPlayers[2].origin, 80, 1, 1, pp_testPlayers[3], "");
        PP_Check(pp_testPlayers[2].health < previous, "same_arena_damage_allowed");
        ents.Input(pp_testPlayers[0], "Damage", "10000", pp_testPlayers[0]);
        pp_testStage = 2;
        pp_testDeadline = time + 1;
    } else if (pp_testStage == 2 && time > pp_testDeadline) {
        PP_Check(g_arena[1].Points[1] == 1 && g_arena[2].Points[0] == 0 && g_arena[2].Points[1] == 0, "independent_scores");
        PP_Check(Arena_GetState(2) == ARENA_LIVE, "other_match_stays_live");
        PP_Check(userinfo.GetString(pp_testPlayers[2], "*pp_arena_state") == "LIVE", "independent_hud");
        pp_testStage = 3;
        pp_testDeadline = time + 5;
    } else if (pp_testStage == 3 && time > pp_testDeadline) {
        PP_Check(Arena_GetState(1) == ARENA_LIVE && Arena_GetState(2) == ARENA_LIVE, "round_reset_isolated");
        for (int n = 0; n < 4; n++) PP_Check(pp_testPlayers[n].health > 0 && (pp_testPlayers[n].flags & FL_ONGROUND), sprintf("grounded_after_reset_%i", n));
        setorigin(pp_testPlayers[0], pp_testPlayers[0].origin - [0,0,2048]);
        pp_testDeadline = time + 1;
        pp_testStage = 4;
    } else if (pp_testStage == 4 && time > pp_testDeadline) {
        PP_Check(g_arena[1].Points[1] == 2, "void_fall_scores_locally");
        PP_Check(Arena_GetState(2) == ARENA_LIVE, "void_fall_other_match_live");
        Arena_SetSpectator(2, pp_testPlayers[2]);
        PP_Check(!Arena_IsCompetitor(2, pp_testPlayers[2]) && Arena_GetPlayerState(2, pp_testPlayers[2]) == ARENASTATE_SPECTATOR, "leave_queue_releases_slot");
        Arena_SetReady(2, pp_testPlayers[2]);
        pp_testDeadline = time + 11;
        pp_testStage = 5;
    } else if (pp_testStage == 5 && time > pp_testDeadline) {
        print(sprintf("PARALLEL_REJOIN arena=%i phase=%i queued=%i competing=%i\n", Arena_PlayerMatch(pp_testPlayers[2]), Arena_GetState(2), g_arena[2].QueueCount, Arena_CompetitorCount(2)));
        PP_Check(Arena_PlayerMatch(pp_testPlayers[2]) == 2 && Arena_GetState(2) == ARENA_LIVE, "rejoin_waiting_opponent");
        PP_Check(Arena_GetState(1) == ARENA_LIVE, "rejoin_other_match_live");
        pp_testStage = 6;
        pp_testDeadline = time + 1;
    } else if (pp_testStage == 6 && time > pp_testDeadline) {
        for (int n = 0; n < 4; n++)
            PP_Check(pp_testPlayers[n].health > 0, sprintf("respawn_%i_player_%i", pp_respawnRound, n));
        PP_Check(Arena_GetState(1) == ARENA_LIVE && Arena_GetState(2) == ARENA_LIVE, "respawn_both_live");
        if (pp_respawnRound++ < 6) {
            int victim = pp_respawnRound & 1;
            ents.Input(pp_testPlayers[victim], "Damage", "10000", pp_testPlayers[victim]);
            ents.Input(pp_testPlayers[2 + victim], "Damage", "10000", pp_testPlayers[2 + victim]);
            pp_testDeadline = time + 6;
            return;
        }
        print("PARALLEL_PROBE_DONE\n");
        pp_testStage = 9;
    }
}
