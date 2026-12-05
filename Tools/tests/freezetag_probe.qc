/* Integration RuleC, real connected clients and production player damage. */
#includelist
../../src/rules.src
../../base/src/rules/shared.qc
../../base/src/rules/arena.qc
../../base/src/rules/arena_session.qc
#endlist
#define CodeCallback_FrameStart FT_ProductionFrame
#define CodeCallback_StartGameType FT_ProductionStart
#includelist
../../base/src/rules/freezetag.qc
../../base/src/rules/arena_heroes.qc
#endlist
#undef CodeCallback_FrameStart
#undef CodeCallback_StartGameType
void CodeCallback_StartGameType(void) { FT_ProductionStart(); serverinfo.SetString("mode", "freezetag"); }
string CodeCallback_Title(void) { return "freezetag"; }

int ft_testStage;
int ft_checks;
float ft_deadline;
entity ft_players[5];
vector ft_origin;
var bool autocvar_ft_test_alley = false;

void FT_Expect(bool condition, string label)
{
    print(sprintf("FT_CHECK %s %s\n", condition ? "PASS" : "FAIL", label));
    ft_checks++;
}
void FT_Next(int stage, float delay)
{
    ft_testStage = stage;
    ft_deadline = time + delay;
}
void FT_Kill(entity pl) { ents.Input(pl, "Kill", "", pl); }

bool FT_OnAlleySide(entity pl)
{
    return pl.team == 1 ? pl.origin[1] > 800 : pl.team == 2 && pl.origin[1] < -800;
}

void FT_CheckTeamSpawns(string phase)
{
    if (!autocvar_ft_test_alley) return;
    bool sides = true;
    bool separated = true;
    for (int i = 0; i < 4; i++) {
        entity pl = Arena_CompetitorAt(0, i);
        print(sprintf("FT_SPAWN %s slot=%i team=%g origin=%v\n", phase, i, pl.team, pl.origin));
        if (!pl || !FT_OnAlleySide(pl)) sides = false;
        for (int j = i + 1; j < 4; j++) {
            vector delta = pl.origin - Arena_CompetitorAt(0, j).origin;
            delta[2] = 0;
            if (vlen(delta) < 32) separated = false;
        }
    }
    FT_Expect(sides, strcat(phase, "_teams_on_matching_color_sides"));
    FT_Expect(separated, strcat(phase, "_players_not_stacked"));
}

void CodeCallback_FrameStart(void)
{
    FT_ProductionFrame();
    if (time < ft_deadline) return;
    if (ft_testStage == 0 && time > 5) {
        int count = 0;
        for (entity pl = world; (pl = next.Player(pl));) {
            if (substring(pl.netname, 0, 6) == "Freeze" && count < 5) ft_players[count++] = pl;
        }
        if (count != 5) return;
        serverinfo.SetString("mode", "freezetag");
        for (int i = 0; i < 5; i++) {
            CodeCallback_ClientCommand(ft_players[i], "play");
            CodeCallback_ClientCommand(ft_players[i], "selecthero hero_collier");
        }
        for (int i = 0; i < 3; i++) CodeCallback_ClientCommand(ft_players[i], "ready");
        FT_Next(1, 0.3);
    } else if (ft_testStage == 1) {
        FT_Expect(Arena_GetState(0) == ARENA_WARMUP, "three_ready_wait_for_four");
        CodeCallback_ClientCommand(ft_players[3], "ready");
        CodeCallback_ClientCommand(ft_players[4], "ready");
        FT_Next(2, 1);
    } else if (ft_testStage == 2) {
        FT_Expect(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorCount(0) == 4, "four_competitors_live");
        FT_Expect(Arena_ReadyCount(0) == 1, "fifth_player_queued");
        FT_Expect(ft_players[0].team == 1 && ft_players[1].team == 1 && ft_players[2].team == 2 && ft_players[3].team == 2, "two_teams_of_two");
        FT_Expect(serverinfo.GetString("arena_name2") == "RED TEAM", "hud_uses_opposing_team");
        FT_CheckTeamSpawns("initial_round");
        FT_Expect(serverinfo.GetFloat("ft_thawRadius") == 96, "rescue_ring_uses_server_radius");
        localcmd("set freezetag_thawRadius 128\n");
        stuffcmd(ft_players[1], "set pm_thirdPerson 1\nset cg_guardFX 0\nsetang \"40 180 0\"\n");
        /* Keep bodies at a real spawn, leaving room for the rescue fixture. */
        ft_origin = find(world, ::classname, "info_player_start").origin;
        setorigin(ft_players[0], ft_origin);
        setorigin(ft_players[1], ft_origin + '256 0 0');
        if (autocvar_ft_test_alley) {
            /* Red now correctly starts at this rescue fixture's platform.
             * Clear the other bodies out of the deliberately tested sightline. */
            setorigin(ft_players[2], '16 1136 -588');
            setorigin(ft_players[3], '-80 1136 -588');
        }
        FT_Kill(ft_players[0]);
        FT_Expect(FT_Frozen(ft_players[0]) && ft_players[0].health == 0 && ft_players[0].modelindex > 0, "lethal_damage_preserves_body");
        FT_Expect(ft_players[0].max_health == 4, "freeze_preserves_hero_max_health");
        FT_Expect(!CodeCallback_PlayerRequestRespawn(ft_players[0]), "respawn_cannot_escape_freeze");
        FT_Kill(ft_players[0]);
        FT_Expect(FT_Frozen(ft_players[0]) && ft_players[0].modelindex > 0, "repeated_kill_cannot_destroy_frozen_body");
        CodeCallback_ClientCommand(ft_players[0], "changehero hero_juliet");
        FT_Expect(FT_Frozen(ft_players[0]) && ft_players[0].classname == "hero_collier", "hero_change_queued_while_frozen");
        FT_Expect(Arena_IsCompetitor(0, ft_players[0]) && Arena_GetState(0) == ARENA_LIVE, "freeze_keeps_slot_and_round_live");
        stuffcmd(ft_players[0], "+forward\n+attack\n+jump\n");
        FT_Next(3, 1);
    } else if (ft_testStage == 3) {
        FT_Expect(serverinfo.GetFloat("ft_thawRadius") == 128, "rescue_ring_tracks_live_radius_change");
        localcmd("set freezetag_thawRadius 96\n");
        FT_Expect(vlen(ft_players[0].origin - ft_origin) < 0.1, "real_client_input_cannot_move_frozen_body");
        stuffcmd(ft_players[0], "-forward\n-attack\n-jump\nscreenshot ft_frozen.png\n");
        FT_Expect(!g_ftThawSince[0], "no_teammate_no_thaw");
        vector enemyOrigin = ft_players[2].origin;
        setorigin(ft_players[2], ft_origin + '48 0 0');
        FT_Tick(0);
        FT_Expect(!g_ftThawSince[0], "enemy_proximity_cannot_thaw");
        setorigin(ft_players[2], enemyOrigin);
        setorigin(ft_players[1], ft_origin + '48 0 0');
        bool ft_can = FT_CanThaw(ft_players[1], ft_players[0]);
        FT_Expect(ft_can, "nearby_teammate_has_clear_sight");
        entity blocker = spawn();
        blocker.solid = SOLID_BBOX;
        setsize(blocker, '-4 -64 -64', '4 64 64');
        setorigin(blocker, ft_origin + '24 0 0');
        FT_Expect(!FT_CanThaw(ft_players[1], ft_players[0]), "solid_obstacle_blocks_rescue");
        remove(blocker);
        FT_Next(4, 0.25);
    } else if (ft_testStage == 4) {
        FT_Expect(serverinfo.GetFloat("ft_thawRadius") == 96, "rescue_ring_restores_default_radius");
        stuffcmd(ft_players[1], "screenshot ft_rescue_ring.png\n");
        FT_Expect(userinfo.GetInteger(ft_players[0], "*ft_thaw") > 0 && FT_Frozen(ft_players[0]), "partial_thaw_is_replicated");
        setorigin(ft_players[1], ft_origin + '256 0 0');
        FT_Next(5, 0.2);
    } else if (ft_testStage == 5) {
        FT_Expect(g_ftThawSince[0] == 0 && userinfo.GetInteger(ft_players[0], "*ft_thaw") == 0, "leaving_radius_resets_progress");
        setorigin(ft_players[1], ft_origin + '48 0 0');
        FT_Next(6, 1.1);
    } else if (ft_testStage == 6) {
        stuffcmd(ft_players[1], "screenshot ft_rescue_thawed.png\n");
        FT_Expect(!FT_Frozen(ft_players[0]) && ft_players[0].health == 4, "teammate_thaw_restores_hero_health");
        vector rescueDelta = ft_players[0].origin - ft_origin;
        rescueDelta[2] = 0; /* Gravity resumes after thawing an airborne body. */
        FT_Expect(ft_players[0].classname == "hero_collier" && vlen(rescueDelta) < 2, "rescue_preserves_current_hero_and_position");
        FT_Expect(userinfo.GetString(ft_players[0], "*ft_frozen") == "", "rescue_clears_network_status");
        FT_Kill(ft_players[0]);
        g_ftFrozenAt[0] = time - autocvar_freezetag_autoThawTime - 1;
        FT_Tick(0);
        FT_Expect(!FT_Frozen(ft_players[0]) && is.Alive(ft_players[0]), "auto_thaw_recovers_stranded_body");
        if (autocvar_ft_test_alley) {
            FT_Expect(FT_OnAlleySide(ft_players[0]), "blue_auto_thaw_returns_to_blue_side");
            FT_Kill(ft_players[2]);
            g_ftFrozenAt[2] = time - autocvar_freezetag_autoThawTime - 1;
            FT_Tick(0);
            FT_Expect(!FT_Frozen(ft_players[2]) && FT_OnAlleySide(ft_players[2]), "red_auto_thaw_returns_to_red_side");
        }
        FT_Kill(ft_players[2]); FT_Kill(ft_players[3]);
        FT_Next(7, 0.15);
    } else if (ft_testStage == 7) {
        FT_Expect(Arena_GetState(0) == ARENA_ROUND_END, "team_wipe_ends_round");
        FT_Expect(g_arena[0].Points[0] == 1 && g_arena[0].Points[1] == 1 && g_arena[0].Points[2] == 0, "both_winners_receive_point");
        FT_Next(8, 2.2);
    } else if (ft_testStage == 8) {
        FT_Expect(Arena_GetState(0) == ARENA_LIVE && g_arena[0].Round == 2, "next_round_resets_in_place");
        FT_Expect(ft_players[0].classname == "hero_juliet", "queued_hero_applies_next_round");
        FT_Expect(!FT_Frozen(ft_players[2]) && is.Alive(ft_players[2]), "next_round_clears_frozen_bodies");
        FT_CheckTeamSpawns("next_round");
        FT_Kill(ft_players[2]); FT_Kill(ft_players[3]);
        FT_Next(9, 0.8);
    } else if (ft_testStage == 9) {
        FT_Expect(Arena_GetState(0) == ARENA_MATCH_END && Arena_GetResult(0) == ARENARESULT_WIN, "team_match_resolves");
        FT_Next(10, 1.2);
    } else if (ft_testStage == 10) {
        FT_Expect(Arena_IsCompetitor(0, ft_players[0]) && Arena_IsCompetitor(0, ft_players[1]), "winning_pair_stays_together");
        FT_Expect(ft_players[0].team == ft_players[1].team && Arena_IsCompetitor(0, ft_players[4]), "queued_challenger_promoted_against_pair");
        FT_CheckTeamSpawns("rotated_match");
        /* Freeze then leave: the director must void the match, not credit a win. */
        FT_Kill(ft_players[0]);
        CodeCallback_ClientCommand(ft_players[0], "spectate");
        FT_Expect(Arena_GetResult(0) == ARENARESULT_VOID && !FT_Frozen(ft_players[0]), "frozen_departure_voids_and_cleans_body");
        FT_Next(11, 1.3);
    } else if (ft_testStage == 11) {
        FT_Expect(Arena_GetState(0) == ARENA_LIVE, "queued_replacement_starts_fresh_match");
        FT_CheckTeamSpawns("replacement_match");
        /* The next timeout enters no-rescue sudden death. */
        g_arena[0].RoundDeadline = time - 1;
        FT_Next(12, 0.2);
    } else if (ft_testStage == 12) {
        FT_Expect(Arena_GetState(0) == ARENA_SUDDEN_DEATH, "round_timeout_enters_sudden_death");
        FT_Expect(serverinfo.GetFloat("ft_thawRadius") == 0, "sudden_death_hides_rescue_ring");
        entity body = Arena_CompetitorAt(0, 0);
        FT_Kill(body);
        entity mate = Arena_CompetitorAt(0, 1);
        setorigin(mate, body.origin + '48 0 0');
        FT_Next(13, 1);
    } else if (ft_testStage == 13) {
        FT_Expect(FT_Frozen(Arena_CompetitorAt(0, 0)) && !g_ftThawSince[0], "sudden_death_disables_rescues");
        /* Simultaneous last freezes are a draw, not a win for whichever loop ran first. */
        for (int i = 0; i < 4; i++) FT_Kill(Arena_CompetitorAt(0, i));
        FT_Next(14, 0.15);
    } else if (ft_testStage == 14) {
        FT_Expect(g_arena[0].RoundResult == ARENARESULT_DRAW, "simultaneous_wipe_is_draw");
        print(sprintf("FT_PROBE_DONE %i assertions\n", ft_checks));
        for (int i = 0; i < 5; i++) stuffcmd(ft_players[i], "echo FT_CLIENT_DONE\nin 1 quit\n");
        localcmd("in 2 quit\n");
        FT_Next(99, 100);
    }
}
