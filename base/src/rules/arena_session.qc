/* Session allocation policy. The original map is freeplay (context zero);
 * extra contexts are acquired lazily and reused for subsequent matches. */
int ArenaSession_Reserve(entity pl)
{
    int oldMatch = Arena_PlayerMatch(pl);
    if (!g_parallelPlay || Arena_IsCompetitor(oldMatch, pl) || Arena_InQueue(oldMatch, pl)) return oldMatch;
    int chosen = -1;
    /* Fill a waiting opponent before allocating an empty arena. */
    for (int pass = 0; pass < 2; pass++) {
        for (int arenaIndex = 1; arenaIndex < g_arenaMatchCount; arenaIndex++) {
            int occupied = Arena_ReadyCount(arenaIndex) + Arena_CompetitorCount(arenaIndex);
            /* A departure can leave one opponent in the match-end delay.
             * Queue their replacement here instead of stranding two solo arenas. */
            if (g_arena[arenaIndex].State != ARENA_WARMUP &&
                !(g_arena[arenaIndex].State == ARENA_MATCH_END && occupied == 1)) continue;
            if ((pass == 0 && occupied == 1) || (pass == 1 && occupied == 0)) {
                if (parallel.Acquire(arenaIndex)) { chosen = arenaIndex; break; }
            }
        }
        if (chosen >= 0) break;
    }
    if (chosen < 0) {
        return 0;
    }
    parallel.Assign(pl, chosen);
    return chosen;
}

int ArenaSession_EnterFreeplay(entity pl)
{
    int match = Arena_PlayerMatch(pl);
    if (!g_parallelPlay || Arena_IsCompetitor(match, pl) || Arena_InQueue(match, pl)) return match;
    parallel.Assign(pl, 0);
    Arena_BroadcastState(0);
    return 0;
}

void ArenaSession_Frame(void)
{
    parallel.Frame();
    if (g_parallelPlay) {
        /* Capacity overflow waits in context zero; it never starts a shared duel. */
        int waiting = g_arena[0].QueueCount;
        for (int n = 0; n < waiting; n++) {
            entity pl = Arena_QueuePopFront(0);
            if (!pl) break;
            int assigned = ArenaSession_Reserve(pl);
            Arena_QueueAppend(assigned, pl);
            if (assigned) Arena_SpawnFreeplay(assigned, pl);
        }
        Arena_BroadcastThrottled(0);
    }
    for (int match = g_parallelPlay ? 1 : 0; match < g_arenaMatchCount; match++) Arena_FrameStart(match);
}
