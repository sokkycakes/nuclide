/* 2v2 Freeze Tag. Arena owns participation, rounds, scoring and rotation.
 * A lethal hit preserves the player body/inventory; a living teammate can
 * rescue it with sustained proximity and line of sight. */
var int autocvar_freezetag_roundLimit = 3;
var float autocvar_freezetag_thawTime = 3.0f;
var float autocvar_freezetag_thawRadius = 96.0f;
var float autocvar_freezetag_autoThawTime = 30.0f;
var float autocvar_freezetag_reaperTime = 5.0f;
var float autocvar_freezetag_reaperSpeed = 100.0f;
var entity g_ftBody[ARENA_MAXSLOTS];
var float g_ftFrozenAt[ARENA_MAXSLOTS];
var float g_ftThawSince[ARENA_MAXSLOTS];
var float g_ftReaperSince[ARENA_MAXSLOTS];
var bool g_ftSuddenHit[ARENA_MAXSLOTS];

bool FT_Frozen(entity pl)
{
    return pl && (pl.m_nuclideFlags & VFL_INCAPACITATED);
}

bool FT_Active(int match)
{
    return Arena_GetState(match) == ARENA_LIVE || Arena_GetState(match) == ARENA_SUDDEN_DEATH;
}

void FT_ClearSlot(int slot)
{
    g_ftBody[slot] = __NULL__;
    g_ftFrozenAt[slot] = 0;
    g_ftThawSince[slot] = 0;
    g_ftReaperSince[slot] = 0;
    g_ftSuddenHit[slot] = false;
}

void FT_RoundStart(int match)
{
    for (int i = 0; i < ARENA_MAXSLOTS; i++) FT_ClearSlot(i);
}

void FT_Freeze(int match, entity victim)
{
    int slot = Arena_SlotForPlayer(match, victim);
    if (slot < 0 || !FT_Active(match) || FT_Frozen(victim)) return;
    ents.Input(victim, "Incapacitate", "", world);
    g_ftBody[slot] = victim;
    g_ftFrozenAt[slot] = time;
    g_ftThawSince[slot] = 0;
    g_ftSuddenHit[slot] = false;
    centerprint(victim, "FROZEN\nA teammate can thaw you by standing nearby.");
}

/* Check elimination before any thaw, so a simultaneous team wipe is a draw
 * and a timer expiring this frame cannot rescue an already eliminated side. */
int FT_RoundWinTest(int match)
{
    int blue = 0;
    int red = 0;
    for (int i = 0; i < 4; i++) {
        entity pl = Arena_CompetitorAt(match, i);
        if (pl && is.Alive(pl) && !FT_Frozen(pl)) {
            if (Arena_TeamForSlot(match, i) == 1) blue++;
            else red++;
        }
    }
    if (!blue && !red) return -1;
    if (!red) return 1;
    if (!blue) return 3;
    return 0;
}

float FT_ThawRadius(void)
{
    return max(32, autocvar_freezetag_thawRadius);
}

bool FT_CanThaw(entity rescuer, entity body)
{
    if (!rescuer || rescuer == body || !is.Alive(rescuer) || FT_Frozen(rescuer)) return false;
    if (vlen(rescuer.origin - body.origin) > FT_ThawRadius()) return false;
    return exists.LineOfSight(rescuer, body);
}

void FT_Thaw(int match, int slot, bool atSpawn)
{
    entity body = g_ftBody[slot];
    ents.Input(body, "Revive", "", world);
    /* Auto-thaw recovers bodies stranded in voids/lava or inaccessible places. */
    if (atSpawn) game.TeleportToSpawn(body);
    centerprint(body, "THAWED!");
    FT_ClearSlot(slot);
}

void FT_Tick(int match)
{
    if (!FT_Active(match) || FT_RoundWinTest(match) != 0) return;
    for (int i = 0; i < 4; i++) {
        entity body = Arena_CompetitorAt(match, i);
        if (!body || body != g_ftBody[i] || !FT_Frozen(body)) {
            if (g_ftBody[i]) FT_ClearSlot(i);
            continue;
        }
        if (Arena_GetState(match) == ARENA_SUDDEN_DEATH) {
            g_ftThawSince[i] = 0;
            userinfo.SetInteger(body, "*ft_thaw", 0);
            continue;
        }
        bool rescuing = false;
        for (int j = 0; j < 4; j++) {
            if (Arena_SlotsShareScore(match, i, j) && FT_CanThaw(Arena_CompetitorAt(match, j), body))
                rescuing = true;
        }
        if (rescuing) {
            if (!g_ftThawSince[i]) g_ftThawSince[i] = time;
            float progress = bound(0, (time - g_ftThawSince[i]) / max(0.1f, autocvar_freezetag_thawTime), 1);
            userinfo.SetInteger(body, "*ft_thaw", (int)(progress * 100));
            if (progress >= 1) { FT_Thaw(match, i, false); continue; }
        } else {
            g_ftThawSince[i] = 0;
            userinfo.SetInteger(body, "*ft_thaw", 0);
        }
        if (autocvar_freezetag_autoThawTime > 0 && time - g_ftFrozenAt[i] >= autocvar_freezetag_autoThawTime)
            FT_Thaw(match, i, true);
    }
}

void FT_SuddenDeath(int match)
{
    for (int i = 0; i < ARENA_MAXSLOTS; i++) {
        g_ftReaperSince[i] = 0;
        g_ftSuddenHit[i] = false;
        g_ftThawSince[i] = 0;
    }
}

void FT_SuddenTick(int match)
{
    for (int i = 0; i < 4; i++) {
        entity pl = Arena_CompetitorAt(match, i);
        if (!pl || !is.Alive(pl) || FT_Frozen(pl)) continue;
        if (g_ftSuddenHit[i]) { FT_Freeze(match, pl); continue; }
        /* held in ArchStiletto's grab: neither player can move */
        if (userinfo.GetString(pl, "*archhold") == "1") { g_ftReaperSince[i] = 0; continue; }
        if (vlen(pl.velocity) < max(1, autocvar_freezetag_reaperSpeed)) {
            if (!g_ftReaperSince[i]) g_ftReaperSince[i] = time;
            else if (time - g_ftReaperSince[i] >= max(0.1f, autocvar_freezetag_reaperTime)) FT_Freeze(match, pl);
        } else g_ftReaperSince[i] = 0;
    }
}

void CodeCallback_Precaches(void) { Util_SharedPrecaches(); }

void CodeCallback_StartGameType(void)
{
    motd.LoadDefault();
    game.SetSpawnPoint("info_intermission");
    teams.SetUp(1, "Blue Team", [155, 205, 255], false);
    teams.SetUp(2, "Red Team", [255, 64, 64], false);
    /* Map entityDefs call team1 red and team2 blue; arena slots use the
     * opposite numbering. Bind by color, with DM starts for unteamed maps.
     * StartGameType runs after map entities have spawned. */
    teams.SetSpawnPoint(1, find(world, ::classname, "info_player_team2") ? "info_player_team2" : "info_player_deathmatch");
    teams.SetSpawnPoint(2, find(world, ::classname, "info_player_team1") ? "info_player_team1" : "info_player_deathmatch");
    Hero_RegisterRoster(1);
    Hero_RegisterRoster(2);
    Hero_SetPolicy(HEROSWAP_BETWEENROUNDS, HEROCOMP_DUPLICATES);
    Util_RemoveAllMonsters();
    Util_SetItemRespawnTimers();
    g_parallelPlay = false;
    g_arenaMatchCount = 1;
    serverinfo.SetString("arena_mode", "FREEZE TAG");
    serverinfo.SetInteger("parallel_play", 0);
    Arena_Configure(0, ARENASHAPE_2V2, ARENAPROMO_WINNERSTAYS, autocvar_freezetag_roundLimit);
    Arena_SetRoundCountdown(0, 3, 0.5f);
    Arena_SetHooks(0, FT_RoundStart, __NULL__, FT_RoundWinTest, __NULL__, FT_SuddenDeath, FT_SuddenTick, __NULL__);
    serverinfo.SetFloat("ft_thawRadius", 0);
}

bool CodeCallback_PlayerCanAttack(entity pl)
{
    /* This callback gates incoming damage in the framework. Protect waiting
     * players and the round/countdown pauses as well as frozen bodies. */
    if (FT_Frozen(pl)) return false;
    if (Arena_GetState(0) == ARENA_WARMUP) return true;
    return FT_Active(0) && Arena_IsCompetitor(0, pl);
}

void CodeCallback_PlayerKilled(entity victim, entity inflictor, entity attacker, string weapon)
{
    if (Arena_IsCompetitor(0, victim) && FT_Active(0)) {
        FT_Freeze(0, victim);
        return;
    }
    victim.deaths++;
    combat.Obituary(victim.netname, attacker.netname, weapon, "");
    Arena_OnPlayerKilled(0, victim, attacker);
}

void CodeCallback_PlayerDamage(entity victim, entity attacker, entity damageDecl)
{
    int slot = Arena_SlotForPlayer(0, victim);
    if (slot >= 0 && Arena_GetState(0) == ARENA_SUDDEN_DEATH && is.Alive(victim)) g_ftSuddenHit[slot] = true;
}

void CodeCallback_FrameStart(void)
{
    FT_Tick(0);
    Arena_FrameStart(0);
    ArenaBots_Frame();
    /* Keep every client's range marker tied to the authoritative setting,
     * including live edits. Do not advertise a rescue zone outside live play. */
    float radius = Arena_GetState(0) == ARENA_LIVE ? FT_ThawRadius() : 0;
    if (serverinfo.GetFloat("ft_thawRadius") != radius)
        serverinfo.SetFloat("ft_thawRadius", radius);
}
