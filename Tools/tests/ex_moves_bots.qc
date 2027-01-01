/* Live bot duel smoke test for the per-hero EX moves: every 2.5 s each
 * living hero gets a full EX bar and uses its EX, in real server frames
 * with the bot brain running. Insert before #endlist in
 * base/src/server/progs.src, run a duel with bot_minClients 2, set
 * ex_moves_debug 1 and count "[ex_moves] ... ok=1" lines. */
float exBotNext;
__wrap void StartFrame(void)
{
	prior();
	if (time < exBotNext || time < 5) return;
	exBotNext = time + 2.5;
	for (entity e = world; (e = next.Player(e));) {
		ncPlayer pl = (ncPlayer)e;
		if (pl.health <= 0 || substring(pl.declclass, 0, 5) != "hero_") continue;
		pl.m_ex = pl.m_exMax;
		pl.m_heroActionNextTime = 0;
		HeroActions_RequestSlot(pl, 0, "groove");
	}
}
