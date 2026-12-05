/* Native mixer regression: a tagged track plays its intro once, then repeats
 * only its loop section. Fixture: intro 0-1s, loop 1-3s, unplayed tail 3-4s. */
var float matchLoopTestStart;
var bool matchLoopTestFinished;
var int matchLoopTestChecks;
var int matchLoopTestWraps;
var float matchLoopTestPrevious;
var float matchLoopTestNextLog;

static void
MatchLoopExpect(bool ok, string label)
{
	if (!ok) error(strcat("MATCH_MUSIC_FAIL: ", label));
	matchLoopTestChecks++;
}

__wrap void
Music_MatchUpdate(string mode, string arenaState, int serial)
{
	if (matchLoopTestFinished) return;
	if (matchLoopTestStart == 0) {
		if (mode != "duel" || arenaState != "WARMUP") return;
		matchLoopTestStart = cltime;
		g_matchMusicFolder = "music/_match_music_test";
		print("MATCH_MUSIC: actual Duel warmup received\n");
	}
	float elapsed = cltime - matchLoopTestStart;
	prior("duel", (elapsed < 1) ? "WARMUP" : "LIVE", 0i);

	if (elapsed < 1.2) return;
	MatchLoopExpect(g_matchMusicEmitter != __NULL__ && g_matchMusicTrack == "music/_match_music_test/loop.ogg",
		"tagged track is playing");

	float played = elapsed - 1;
	float position = getsoundtime(g_matchMusicEmitter, CHAN_BODY);
	float expected = played;
	float error = 0;

	if (elapsed >= matchLoopTestNextLog) {
		print(sprintf("MATCH_MUSIC: played=%g position=%g wraps=%i\n", played, position, matchLoopTestWraps));
		matchLoopTestNextLog = elapsed + 0.25;
	}

	if (played > 0.5)
		MatchLoopExpect(position < 3.05f, "tail after the loop end never plays");
	if (position > 0 && position < matchLoopTestPrevious - 1)
		matchLoopTestWraps++;
	matchLoopTestPrevious = position;

	/* OpenAL queues across the loop point before playback reaches it, so
	 * its query can already be one pass ahead of what is audible. Compare
	 * within the loop length; a replayed intro or a gap still drifts. */
	if (played > 0.5) {
		if (played >= 3)
			expected = 1 + ((played - 1) % 2);
		error = fabs(position - expected) % 2;
		if (error > 1) error = 2 - error;
		MatchLoopExpect(error < 0.4f, "intro plays once, then the loop section repeats on time without gaps");
	}

	if (played >= 13.5) {
		MatchLoopExpect(matchLoopTestWraps >= 5i, "loop section wrapped every pass");
		Music_MatchStop();
		matchLoopTestFinished = true;
		print(sprintf("MATCH_MUSIC_PASS: %i native assertions; intro, loop points, %i wraps\n",
			matchLoopTestChecks, matchLoopTestWraps));
		localcmd("quit\n");
	}
}
