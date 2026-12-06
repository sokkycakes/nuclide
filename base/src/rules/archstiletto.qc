/* One Archstiletto boss against the ready challengers. The director owns
 * roster snapshots, fair boss rotation, shared challenger scores and rounds. */
var float g_archDeadline;
var float g_archRemaining;
var float autocvar_arch_captureUnlock = 80;
var float autocvar_arch_captureTime = 5;
var vector g_archCaptureOrigin;
var float g_archCaptureProgress;
var float g_archCaptureLastTick;
var int g_archCaptureSide;
var bool g_archCaptureContested;
var bool g_archCaptureOpen;
var bool g_archCaptureLocated;

/* Feet must be on the platform: players below it or jumping across cannot cap. */
bool Arch_InCapture(entity pl)
{
    vector feet = pl.origin;
    feet[2] += pl.mins_z;
    vector delta = feet - g_archCaptureOrigin;
    return fabs(delta[0]) <= 112 && fabs(delta[1]) <= 112
        && delta[2] >= -4 && delta[2] <= 12 && (pl.flags & FL_ONGROUND);
}

int Arch_CaptureTick(int match)
{
    float elapsed = max(0, time - max(g_archCaptureLastTick, g_archDeadline));
    g_archCaptureLastTick = time;
    if (time < g_archDeadline) return 0;
    if (!g_archCaptureOpen) {
        g_archCaptureOpen = true;
        for (entity viewer = world; (viewer = next.Player(viewer));)
            centerprint(viewer, "CAPTURE POINT UNLOCKED!");
    }
    bool bossInside = false;
    bool challengerInside = false;
    for (int i = 0; i < ARENA_MAXSLOTS; i++) {
        entity pl = Arena_CompetitorAt(match, i);
        if (!pl) continue;
        if (!is.Alive(pl)) continue;
        if (!Arch_InCapture(pl)) continue;
        if (i == 0) bossInside = true;
        else challengerInside = true;
    }
    g_archCaptureContested = false;
    if (bossInside) {
        if (challengerInside) g_archCaptureContested = true;
    }
    if (g_archCaptureContested) return 0;
    int side = 0i;
    if (bossInside) side = 1i;
    else if (challengerInside) side = 2i;
    if (side != g_archCaptureSide || !side) g_archCaptureProgress = 0;
    g_archCaptureSide = side;
    if (!side) return 0;
    g_archCaptureProgress += elapsed;
    if (g_archCaptureProgress >= max(0.1, autocvar_arch_captureTime)) return side;
    return 0i;
}

string Arch_SpawnClass(int match, entity pl, int slot)
{
    return slot == 0 ? "hero_archstiletto_boss" : Hero_ResolveSpawnHero(pl);
}

string Arch_SpawnPoint(int match, int slot)
{
    string point = slot == 0 ? "info_player_start" : (slot & 1) ? "info_player_team1" : "info_player_team2";
    return find(world, ::classname, point) ? point : "info_player_deathmatch";
}

void Arch_MatchReady(int match)
{
    /* The director spawns and holds the whole roster on countdown entry. */
    entity boss = Arena_CompetitorAt(match, 0);
    bprint(PRINT_HIGH, sprintf("%s is ARCHSTILETTO this match.\n", boss.netname));
}

bool Arch_Active(int match)
{
    return Arena_GetState(match) == ARENA_LIVE || Arena_GetState(match) == ARENA_SUDDEN_DEATH;
}

int Arch_RoundWinTest(int match)
{
    entity boss = Arena_CompetitorAt(match, 0);
    bool bossAlive = boss && is.Alive(boss);
    int challengers = 0;
    for (int i = 1; i < ARENA_MAXSLOTS; i++) {
        entity pl = Arena_CompetitorAt(match, i);
        if (pl && is.Alive(pl)) challengers++;
    }
    if (!bossAlive && !challengers) return -1;
    if (!challengers) return 1;
    if (!bossAlive) return 2;
    return Arch_CaptureTick(match);
}

void Arch_RoundStart(int match)
{
    g_archDeadline = time + max(0, autocvar_arch_captureUnlock);
    g_archCaptureLastTick = time;
    g_archCaptureProgress = 0;
    g_archCaptureSide = 0;
    g_archCaptureContested = false;
    g_archCaptureOpen = false;
    /* The capture objective replaces the director's timed sudden death too. */
    g_arena[match].SuddenNoTimer = true;
    g_archRemaining = ceil(g_archDeadline - time);
}

void CodeCallback_Precaches(void)
{
    Util_SharedPrecaches();
    precache.Entity("hero_archstiletto_boss");
}

void CodeCallback_StartGameType(void)
{
    motd.LoadDefault();
    g_archCaptureLocated = false;
    serverinfo.SetString("arch_capture_origin", "");
    game.SetSpawnPoint("info_intermission");
    teams.SetUp(1, "Archstiletto", [255, 64, 64], false);
    teams.SetUp(2, "Challengers", [47, 63, 183], false);
    teams.SetSpawnPoint(1, find(world, ::classname, "info_player_team1") ? "info_player_team1" : "info_player_deathmatch");
    teams.SetSpawnPoint(2, find(world, ::classname, "info_player_team2") ? "info_player_team2" : "info_player_deathmatch");
    Hero_RegisterRoster(1);
    Hero_RegisterRoster(2);
    Hero_SetPolicy(HEROSWAP_BETWEENROUNDS, HEROCOMP_DUPLICATES);
    Util_RemoveAllMonsters();
    Util_SetItemRespawnTimers();
    g_parallelPlay = false;
    g_arenaMatchCount = 1;
    serverinfo.SetString("arena_mode", "ARCHSTILETTO");
    serverinfo.SetInteger("parallel_play", 0);
    Arena_Configure(0, ARENASHAPE_BOSS, ARENAPROMO_ROTATE, 1);
    Arena_SetSingleRound(0, true);
    Arena_SetRoundCountdown(0, 3, 0.5f);
    Arena_SetSpawnClassHook(Arch_SpawnClass);
    Arena_SetSpawnPointHook(Arch_SpawnPoint);
    Arena_SetMatchReadyHook(Arch_MatchReady);
    Arena_SetHooks(0, Arch_RoundStart, __NULL__, Arch_RoundWinTest, __NULL__, __NULL__, __NULL__, __NULL__);
}

bool CodeCallback_PlayerCanAttack(entity pl)
{
    if (Arena_GetState(0) == ARENA_WARMUP) return true;
    return Arch_Active(0) && Arena_IsCompetitor(0, pl);
}

void CodeCallback_PlayerKilled(entity victim, entity inflictor, entity attacker, string weapon)
{
    victim.deaths++;
    combat.Obituary(victim.netname, attacker.netname, weapon, "");
    Arena_OnPlayerKilled(0, victim, attacker);
}

/* Publish independently of the viewer/PVS, including spectators. Only send
 * changed values; health updates on the next server frame after damage. */
void Arch_HudValue(string key, float value)
{
    string text = ftos(value);
    if (serverinfo.GetString(key) != text) serverinfo.SetString(key, text);
}

void Arch_PublishHud(void)
{
    int state = Arena_GetState(0);
    entity boss = Arena_CompetitorAt(0, 0);
    int alive = 0;
    for (int i = 1; i < ARENA_MAXSLOTS; i++) {
        entity challenger = Arena_CompetitorAt(0, i);
        if (challenger && is.Alive(challenger)) alive++;
    }
    if (state == ARENA_WARMUP) g_archRemaining = 0;
    else if (state == ARENA_COUNTDOWN) g_archRemaining = ceil(max(0, autocvar_arch_captureUnlock));
    else if (Arch_Active(0)) g_archRemaining = max(0, ceil(g_archDeadline - time));
    Arch_HudValue("arch_health", boss ? max(0, boss.health) : 0);
    Arch_HudValue("arch_health_max", boss ? max(1, boss.max_health) : 100);
    Arch_HudValue("arch_alive", alive);
    Arch_HudValue("arch_remaining", g_archRemaining);
    Arch_HudValue("arch_capture_open", Arch_Active(0) && g_archCaptureOpen);
    Arch_HudValue("arch_capture_progress", Arch_Active(0) ? floor(100 * min(1, g_archCaptureProgress / max(0.1, autocvar_arch_captureTime))) : 0);
    Arch_HudValue("arch_capture_side", Arch_Active(0) ? g_archCaptureSide : 0);
    Arch_HudValue("arch_capture_contested", Arch_Active(0) && g_archCaptureContested);
    /* Client music: the boss hears their own theme, everyone else the
     * challengers' theme. Rotation changes this between matches. */
    Arch_HudValue("arch_boss", boss ? num_for_edict(boss) : 0);
}

void Arch_LocateCapture(void)
{
    /* Optional map marker specifies floor center. Otherwise the boss start is
     * authored 40 units over the floor (arch_alley: 16 48 -368). Keep floor
     * placement authored: trace result globals were zero in the RuleC VM. */
    entity marker = find(world, ::targetname, "arch_capture_point");
    entity point = find(world, ::classname, "info_player_start");
    if (!point) point = find(world, ::classname, "info_player_deathmatch");
    if (!marker && !point) return;
    g_archCaptureOrigin = marker ? marker.origin : point.origin - [0, 0, 40];
    serverinfo.SetString("arch_capture_origin", vtos(g_archCaptureOrigin));
    g_archCaptureLocated = true;
}

void CodeCallback_FrameStart(void)
{
    if (!g_archCaptureLocated) Arch_LocateCapture();
    /* Capture final time before the director transitions out of LIVE. */
    if (Arch_Active(0)) g_archRemaining = max(0, ceil(g_archDeadline - time));
    Arena_FrameStart(0);
    ArenaBots_Frame();
    Arch_PublishHud();
}
