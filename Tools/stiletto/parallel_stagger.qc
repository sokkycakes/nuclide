/* Test wrapper: all participation changes arrive through normal client commands. */
#includelist
../../src/rules.src
../../base/src/rules/shared.qc
../../base/src/rules/arena.qc
../../base/src/rules/arena_session.qc
#endlist
#define CodeCallback_FrameStart Stagger_DuelFrame
#define CodeCallback_ClientCommand Stagger_DuelCommand
#define CodeCallback_StartGameType Stagger_DuelStart
#includelist
../../base/src/rules/duel.qc
#endlist
#undef CodeCallback_FrameStart
#undef CodeCallback_ClientCommand
#undef CodeCallback_StartGameType

void CodeCallback_StartGameType(void)
{
    Stagger_DuelStart();
    serverinfo.SetString("mode", "duel");
}

var float staggerNext;
var float staggerStart;
var int staggerRound;
void CodeCallback_FrameStart(void)
{
    Stagger_DuelFrame();
    if (!staggerStart) {
        int count = 0;
        for (entity p = world; (p = next.Player(p));) count++;
        if (count < 4 || time < 10) return;
        staggerStart = time;
        for (entity p = world; (p = next.Player(p));) {
            if (p.netname == "stagger0")
                stuffcmd(p, "in 1 cmd joinTeam 1\nin 2 cmd selecthero hero_collier\nin 15 cmd spectate\nin 20 cmd play\nin 21 cmd selecthero hero_collier\nin 22 cmd ready\n");
            else if (p.netname == "stagger1")
                stuffcmd(p, "in 1 cmd joinTeam 1\nin 2 cmd selecthero hero_vagrant\nin 4 cmd ready\nin 17 cmd spectate\nin 19 cmd joinTeam 1\nin 20 webcore_arena_snapshot\nin 21 cmd selecthero hero_vagrant\nin 22 cmd ready\n");
            else if (p.netname == "stagger2")
                stuffcmd(p, "in 1 cmd joinTeam 1\nin 2 cmd selecthero hero_juliet\nin 5 cmd ready\n");
            else
                stuffcmd(p, "in 11 webcore_arena_snapshot\nin 12 cmd joinTeam 1\nin 13 webcore_arena_snapshot\nin 13 screenshot stagger-join.png\nin 14 cmd selecthero hero_vagrant\nin 16 cmd ready\n");
            stuffcmd(p, sprintf("in 32 webcore_arena_snapshot\nin 33 screenshot %s.png\nin 35 echo STAGGER_RESPONSIVE\n", p.netname));
        }
    }
    if (staggerRound < 4 && time > staggerStart + 34 + staggerRound * 7) {
        bool alive = Arena_GetState(1) == ARENA_LIVE && Arena_GetState(2) == ARENA_LIVE;
        for (int match = 1; match <= 2; match++) {
            for (int slot = 0; slot < 2; slot++)
                if (!g_arena[match].Competitor[slot] || g_arena[match].Competitor[slot].health <= 0) alive = false;
        }
        print(sprintf("STAGGER_ROUND %s cycle=%i\n", alive ? "PASS" : "FAIL", staggerRound));
        if (staggerRound++ < 3) {
            for (int match = 1; match <= 2; match++)
                ents.Input(g_arena[match].Competitor[0], "Damage", "10000", world);
        } else print("STAGGER_ROUNDS_DONE\n");
    }
    if (time < staggerNext) return;
    staggerNext = time + 1;
    for (entity pl = world; (pl = next.Player(pl));) {
        int match = Arena_PlayerMatch(pl);
        print(sprintf("STAGGER t=%g name=%s arena=%i phase=%s state=%i hero=%s\n",
            floor(time - staggerStart), pl.netname, match, userinfo.GetString(pl, "*pp_arena_state"),
            Arena_GetPlayerState(match, pl), userinfo.GetString(pl, "*hero")));
        print(sprintf("STAGGER_POSITION %s hp=%g origin=%v\n", pl.netname, pl.health, pl.origin));
    }
}
bool CodeCallback_ClientCommand(entity pl, string command)
{
    if (strlen(command) < 60 && substring(command, 0, 7) != "setinfo")
        print(sprintf("STAGGER_CMD %s %s\n", pl.netname, command));
    return Stagger_DuelCommand(pl, command);
}
