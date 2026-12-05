/* Real-client integration through production Archstiletto RuleC. */
#includelist
../../src/rules.src
../../base/src/rules/shared.qc
../../base/src/rules/arena.qc
../../base/src/rules/arena_session.qc
../../base/src/rules/arena_bots.qc
#endlist
#define CodeCallback_FrameStart Arch_ProductionFrame
#define CodeCallback_StartGameType Arch_ProductionStart
#includelist
../../base/src/rules/archstiletto.qc
../../base/src/rules/arena_heroes.qc
#endlist
#undef CodeCallback_FrameStart
#undef CodeCallback_StartGameType
void CodeCallback_StartGameType(void) { Arch_ProductionStart(); serverinfo.SetString("mode", "archstiletto"); }
string CodeCallback_Title(void) { return "archstiletto"; }
int archStage;
int archChecks;
float archDeadline;
entity archPlayers[5];
entity archBoss;
void ArchCheck(bool ok, string label) {
    print(sprintf("ARCH_CHECK %s %s\n", ok ? "PASS" : "FAIL", label)); archChecks++;
}
void ArchNext(int stage, float delay) { archStage = stage; archDeadline = time + delay; }
void ArchKill(entity pl) { ents.Input(pl, "Kill", "", pl); }
void ArchKillChallengers(void) {
    for (int i = 1; i < ARENA_MAXSLOTS; i++) {
        entity pl = Arena_CompetitorAt(0, i); if (pl) ArchKill(pl);
    }
}
void CodeCallback_FrameStart(void) {
    Arch_ProductionFrame();
    if (time < archDeadline) return;
    if (archStage == 0 && time > 5) {
        int count = 0;
        for (entity pl = world; (pl = next.Player(pl));)
            if (substring(pl.netname, 0, 6) == "ArchPl" && pl.netname != "ArchPl4" && count < 4) archPlayers[count++] = pl;
        if (count != 4) return;
        for (int i = 0; i < 4; i++) {
            CodeCallback_ClientCommand(archPlayers[i], "play");
            CodeCallback_ClientCommand(archPlayers[i], "selecthero hero_collier");
        }
        CodeCallback_ClientCommand(archPlayers[0], "ready");
        ArchNext(1, 0.2);
    } else if (archStage == 1) {
        ArchCheck(Arena_GetState(0) == ARENA_WARMUP, "one_ready_waits");
        for (int i = 1; i < 4; i++) CodeCallback_ClientCommand(archPlayers[i], "ready");
        ArchNext(20, 0.1);
    } else if (archStage == 20) {
        archBoss = Arena_CompetitorAt(0, 0);
        ArchCheck(Arena_GetState(0) == ARENA_COUNTDOWN && archBoss == archPlayers[0]
            && archBoss.classname == "hero_archstiletto_boss" && archBoss.health == 100,
            "boss_role_visible_before_countdown_finishes");
        ArchCheck(fabs(archBoss.origin[0] - 16) < 2 && fabs(archBoss.origin[1] - 48) < 2
            && archBoss.origin[2] >= -332 && archBoss.origin[2] <= -328,
            "countdown_boss_on_top_platform");
        ArchCheck(userinfo.GetInteger(archBoss, "*arena_turn") == 0,
            "countdown_does_not_consume_boss_turn_before_live");
        ArchCheck(serverinfo.GetInteger("arch_health") == 100
            && serverinfo.GetInteger("arch_remaining") == ceil(autocvar_arch_captureUnlock), "hud_ready_before_countdown");
        ArchNext(2, 0.9);
    } else if (archStage == 2) {
        /* The fifth client connects after this round has gone live. */
        if (!archPlayers[4]) {
            for (entity late = world; (late = next.Player(late));)
                if (late.netname == "ArchPl4") archPlayers[4] = late;
            if (!archPlayers[4]) return;
        }
        archBoss = Arena_CompetitorAt(0, 0);
        ArchCheck(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorCount(0) == 4, "one_vs_three_starts");
        ArchCheck(archBoss == archPlayers[0] && archBoss.classname == "hero_archstiletto_boss" && archBoss.health == 100 && archBoss.max_health == 100, "first_ready_elevated_to_boss");
        ArchCheck(fabs(archBoss.scale - 1.2) < 0.0001 && archPlayers[1].scale == 1, "only_boss_is_enlarged");
        ArchCheck(archBoss.team == 1 && archPlayers[1].team == 2 && archPlayers[2].team == 2 && archPlayers[3].team == 2, "asymmetric_teams");
        ArchCheck(archPlayers[1].health == 4 && archPlayers[2].health == 4, "challengers_keep_hero_hp");
        ArchCheck(serverinfo.GetString("arena_name2") == "CHALLENGERS", "hud_names_challenger_side");
        ArchCheck(!CodeCallback_PlayerRequestRespawn(archBoss), "boss_cannot_manual_respawn");
        CodeCallback_ClientCommand(archBoss, "changehero hero_juliet");
        ArchCheck(archBoss.classname == "hero_archstiletto_boss" && archBoss.health == 100, "hero_swap_cannot_escape_boss_role");
        entity late = archPlayers[4];
        ArchCheck(late.health <= 0 && late.solid == SOLID_NOT && late.team == 2,
            "late_connection_waits_on_challenger_side");
        CodeCallback_ClientCommand(late, "play");
        CodeCallback_ClientCommand(late, "selecthero hero_collier");
        ArchCheck(late.health <= 0 && late.solid == SOLID_NOT && late.team == 2
            && userinfo.GetString(late, "*hero") == "hero_collier",
            "late_hero_pick_does_not_spawn_mid_round");
        CodeCallback_ClientCommand(late, "ready");
        ArchCheck(Arena_ReadyCount(0) == 1 && !Arena_IsCompetitor(0, late), "late_ready_waits_next_match");
        ArchCheck(late.health <= 0 && late.solid == SOLID_NOT && late.team == 2
            && !CodeCallback_PlayerCanAttack(late) && !CodeCallback_PlayerRequestRespawn(late),
            "late_ready_player_stays_noncombatant");
        CodeCallback_ClientCommand(late, "choosehero");
        CodeCallback_ClientCommand(late, "selecthero hero_vagrant");
        ArchCheck(late.health <= 0 && late.solid == SOLID_NOT && late.team == 2
            && userinfo.GetString(late, "*hero") == "hero_vagrant",
            "queued_hero_change_does_not_spawn_mid_round");
        CodeCallback_ClientCommand(late, "changehero hero_collier");
        ArchCheck(late.health <= 0 && late.solid == SOLID_NOT && late.team == 2,
            "console_hero_change_does_not_spawn_mid_round");
        CodeCallback_CallRequestTeam(late, 1);
        ArchCheck(late.team == 2 && late.health <= 0 && late.solid == SOLID_NOT,
            "late_team_request_cannot_join_boss_team");
        CodeCallback_ClientCommand(late, "selecthero hero_collier");
        CodeCallback_ClientCommand(late, "ready");
        CodeCallback_ClientCommand(late, "ready");
        ArchCheck(Arena_ReadyCount(0) == 1 && Arena_CompetitorCount(0) == 4
            && late.health <= 0 && late.solid == SOLID_NOT && late.team == 2,
            "repeated_ready_preserves_live_roster");
        ArchCheck(fabs(archBoss.origin[0] - 16) < 2 && fabs(archBoss.origin[1] - 48) < 2 && archBoss.origin[2] >= -332 && archBoss.origin[2] <= -328, "boss_spawns_in_alley_center");
        ArchCheck(archPlayers[1].origin[1] < -800 && archPlayers[2].origin[1] > 800 && archPlayers[3].origin[1] < -800, "challengers_alternate_red_blue_sides");
        bool separated = true;
        for (int a = 0; a < 4; a++) for (int b = a+1; b < 4; b++)
            if (vlen(archPlayers[a].origin - archPlayers[b].origin) < 32) separated = false;
        ArchCheck(separated, "spawned_players_do_not_overlap");
        stuffcmd(archBoss, "in 0.5 screenshot arch_boss_center.png\n");
        stuffcmd(archPlayers[2], "in 0.5 screenshot arch_challenger_side.png\n");
        setorigin(archPlayers[2], archBoss.origin + '192 0 0');
        stuffcmd(archPlayers[2], "set cg_guardFX 0\nset pm_thirdPerson 0\nsetang \"5 180 0\"\nin 1.5 screenshot arch_boss_outline_remote.png\n");
        ArchNext(19, 3);
    } else if (archStage == 19) {
        ArchKill(archPlayers[1]);
        ArchCheck(Arch_RoundWinTest(0) == 0 && !CodeCallback_PlayerRequestRespawn(archPlayers[1]), "one_dead_challenger_does_not_end_round_or_respawn");
        archBoss.health = 76;
        Arch_PublishHud();
        ArchCheck(serverinfo.GetInteger("arch_health") == 76 && serverinfo.GetInteger("arch_health_max") == 100,
            "hud_publishes_current_boss_health");
        ArchCheck(serverinfo.GetInteger("arch_alive") == 2, "hud_counts_living_competitors_only");
        ArchCheck(serverinfo.GetInteger("arch_remaining") == max(0, ceil(g_archDeadline - time)),
            "hud_clock_uses_round_time_remaining");
        ArchKillChallengers();
        ArchNext(3, 0.15);
    } else if (archStage == 3) {
        ArchCheck(g_arena[0].RoundResult == ARENARESULT_WIN && g_arena[0].Points[0] == 1 && g_arena[0].Points[1] == 0, "boss_scores_for_team_wipe");
        ArchCheck(serverinfo.GetInteger("arch_alive") == 0, "hud_wipe_shows_zero_challengers");
        ArchNext(4, 0.6);
    } else if (archStage == 4) {
        ArchCheck(Arena_GetState(0) == ARENA_MATCH_END && Arena_GetResult(0) == ARENARESULT_WIN
            && Arena_GetWinnerSlot(0) == 1 && g_arena[0].Round == 1, "boss_win_ends_turn_after_one_round");
        ArchNext(6, 1.1);
    } else if (archStage == 6) {
        ArchCheck(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorCount(0) == 5, "next_match_expands_for_late_joiner");
        ArchCheck(Arena_CompetitorAt(0, 0) == archPlayers[4] && archPlayers[4].health == 100, "new_boss_comes_from_oldest_turn_in_queue");
        ArchCheck(archPlayers[0].classname == "hero_juliet" && archPlayers[0].max_health == 4, "old_boss_restored_to_selected_hero");
        ArchCheck(archPlayers[0].scale == 1 && archPlayers[0].mins == '-16 -16 -36'
            && archPlayers[0].maxs == '16 16 36', "former_boss_restores_normal_hull");
        ArchCheck(archPlayers[4].mins == '-16 -16 -36' && archPlayers[4].maxs == '16 16 36',
            "boss_visual_scale_does_not_enlarge_collision_hull");
        ArchCheck(fabs(archPlayers[4].origin[1] - 48) < 2 && archPlayers[4].origin[2] >= -332 && fabs(archPlayers[0].origin[1]) > 800, "rotated_boss_moves_to_center_old_boss_to_side");
        ArchKill(Arena_CompetitorAt(0, 0));
        ArchNext(7, 0.15);
    } else if (archStage == 7) {
        bool shared = g_arena[0].Points[0] == 0;
        for (int i = 1; i < 5; i++) if (g_arena[0].Points[i] != 1) shared = false;
        ArchCheck(shared, "boss_death_awards_all_challengers");
        ArchCheck(serverinfo.GetInteger("arch_health") == 0 && serverinfo.GetInteger("arch_alive") == 4,
            "hud_boss_death_shows_empty_bar");
        ArchNext(8, 1.5);
    } else if (archStage == 8) {
        archBoss = Arena_CompetitorAt(0, 0);
        ArchCheck(archBoss == archPlayers[1] && archBoss.health == 100, "rotation_reaches_previous_challenger");
        ArchCheck(archPlayers[4].classname == "hero_collier" && archPlayers[4].max_health == 4, "second_boss_loses_elevation");
        g_archDeadline = time - 1;
        setorigin(archBoss, g_archCaptureOrigin + '400 0 36');
        entity capturer = Arena_CompetitorAt(0, 1);
        setorigin(capturer, g_archCaptureOrigin + '0 0 36');
        capturer.velocity = '0 0 0';
        capturer.flags |= FL_ONGROUND;
        g_archCaptureSide = 2;
        g_archCaptureProgress = autocvar_arch_captureTime - 0.05;
        ArchNext(9, 0.15);
    } else if (archStage == 9) {
        ArchCheck(g_arena[0].RoundResult == ARENARESULT_WIN && g_arena[0].RoundWinnerSlot == 2 && is.Alive(archBoss), "challengers_capture_unlocked_point");
        ArchCheck(serverinfo.GetInteger("arch_remaining") == 0, "hud_unlocked_clock_stays_at_zero");
        ArchNext(10, 1.5);
    } else if (archStage == 10) {
        archBoss = Arena_CompetitorAt(0, 0);
        ArchCheck(archBoss == archPlayers[2], "rotation_advances_regardless_of_result");
        CodeCallback_ClientCommand(archBoss, "spectate");
        ArchCheck(Arena_GetResult(0) == ARENARESULT_VOID && !Arena_IsCompetitor(0, archBoss), "boss_departure_voids_match");
        ArchNext(11, 1.4);
    } else if (archStage == 11) {
        ArchCheck(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorCount(0) == 4, "void_recovery_shrinks_roster");
        for (int i = 0; i < 4; i++) ArchKill(Arena_CompetitorAt(0, i));
        ArchNext(12, 0.15);
    } else if (archStage == 12) {
        ArchCheck(g_arena[0].RoundResult == ARENARESULT_DRAW, "simultaneous_wipe_draws");
        archBoss = Arena_CompetitorAt(0, 0);
        ArchNext(13, 0.6);
    } else if (archStage == 13) {
        ArchCheck(Arena_GetState(0) == ARENA_MATCH_END && Arena_GetResult(0) == ARENARESULT_DRAW,
            "draw_ends_boss_turn_without_tiebreaker");
        ArchNext(14, 1.1);
    } else if (archStage == 14) {
        ArchCheck(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorAt(0, 0) != archBoss
            && g_arena[0].Round == 1, "draw_rotates_to_new_boss");
        ArchNext(15, 0.1);
    } else if (archStage == 15) {
        entity leaving = Arena_CompetitorAt(0, 1);
        CodeCallback_ClientCommand(leaving, "spectate");
        ArchCheck(Arena_GetResult(0) == ARENARESULT_VOID, "challenger_departure_voids_match");
        ArchNext(16, 1.4);
    } else if (archStage == 16) {
        ArchCheck(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorCount(0) == 3, "one_vs_two_recovery");
        CodeCallback_ClientCommand(Arena_CompetitorAt(0, 1), "spectate");
        ArchNext(17, 1.4);
    } else if (archStage == 17) {
        ArchCheck(Arena_GetState(0) == ARENA_LIVE && Arena_CompetitorCount(0) == 2, "one_vs_one_minimum_supported");
        CodeCallback_ClientCommand(Arena_CompetitorAt(0, 1), "spectate");
        ArchNext(18, 1.4);
    } else if (archStage == 18) {
        ArchCheck(Arena_GetState(0) == ARENA_WARMUP && Arena_CompetitorCount(0) == 0, "one_remaining_returns_to_warmup");
        print(sprintf("ARCH_PROBE_DONE %i assertions\n", archChecks));
        for (int i = 0; i < 5; i++) stuffcmd(archPlayers[i], "echo ARCH_CLIENT_DONE\nin 1 quit\n");
        localcmd("in 2 quit\n"); ArchNext(99, 100);
    }
}
