/* Native mixer regression: actual Duel startup, then controlled match states. */
var float matchMusicTestStart;
var bool matchMusicTestFinished;
var bool matchMusicTestLooped;
var float matchMusicTestPreviousPosition;
var int matchMusicTestChecks;
var float matchMusicTestNextLog;

static void
MatchMusicExpect(bool ok, string label)
{
	if (!ok) error(strcat("MATCH_MUSIC_FAIL: ", label));
	matchMusicTestChecks++;
}

/* Distance between two positions in the four second fixture loop. */
static float
MatchMusicLoopError(float position, float expected)
{
	float error = fabs(position - expected) % 4;
	return (error > 2) ? 4 - error : error;
}

__wrap void
Music_MatchUpdate(string mode, string arenaState, int serial)
{
	if (matchMusicTestFinished) return;
	if (matchMusicTestStart == 0) {
		if (mode != "duel" || arenaState != "WARMUP") return;
		matchMusicTestStart = cltime;
		g_matchMusicFolder = "music/_match_music_test";
		print("MATCH_MUSIC: actual Duel warmup received\n");
	}
	float elapsed = cltime - matchMusicTestStart;
	string testMode = "duel";
	string testState = "WARMUP";
	int testSerial = 3i;
	if (elapsed >= 1 && elapsed < 2) testState = "COUNTDOWN";
	else if (elapsed >= 2 && elapsed < 8) testState = "LIVE";
	else if (elapsed >= 8 && elapsed < 8.5) testState = "ROUND END";
	else if (elapsed >= 8.5 && elapsed < 9.5) testState = "COUNTDOWN";
	else if (elapsed >= 9.5 && elapsed < 11) testState = "LIVE";
	else if (elapsed >= 11 && elapsed < 12) testState = "SUDDEN DEATH";
	else if (elapsed >= 12 && elapsed < 14.5) testState = "MATCH END";
	else if (elapsed >= 14.5 && elapsed < 15.5) testState = "COUNTDOWN";
	else if (elapsed >= 15.5 && elapsed < 18) testState = "LIVE";
	else if (elapsed >= 18 && elapsed < 21) testState = "WARMUP";
	else if (elapsed >= 21 && elapsed < 22) testState = "COUNTDOWN";
	else if (elapsed >= 22) testState = "LIVE";
	if (elapsed >= 14.5) testSerial = 4i;
	if (elapsed >= 21) testSerial = 5i;
	if (elapsed >= 25) testMode = "deathmatch";
	prior(testMode, testState, testSerial);

	float position = -1;
	if (g_matchMusicEmitter) {
		position = getsoundtime(g_matchMusicEmitter, CHAN_BODY);
		/* OpenAL queues across the loop point before playback reaches it,
		 * so its query may temporarily be relative to the next loop. */
		if (elapsed > 3 && position < 0) position += 4.0f;
	}

	MatchMusicExpect(cvar("musicvolume") == 0.25f, "music volume preference preserved");
	if (elapsed >= matchMusicTestNextLog) {
		print(sprintf("MATCH_MUSIC: elapsed=%g state=%s track=%s gain=%g position=%g\n", elapsed, testState,
			g_matchMusicEmitter ? g_matchMusicTrack : "-", g_matchMusicGain, position));
		matchMusicTestNextLog = elapsed + 0.5;
	}

	if (elapsed < 1.9) {
		MatchMusicExpect(g_matchMusicEmitter == __NULL__, "warmup and the first countdown are silent");
	} else if (elapsed >= 2.1 && elapsed < 18) {
		MatchMusicExpect(g_matchMusicCount == 2i, "folder scan finds both tracks and nothing else");
		MatchMusicExpect(g_matchMusicEmitter != __NULL__ && g_matchMusicTrack == "music/_match_music_test/b.ogg",
			"live starts the track the serial names and keeps it into the rematch");
		if (elapsed >= 2.8)
			MatchMusicExpect(g_matchMusicGain == 1.0f,
				"full volume through round end, countdowns, sudden death, match end and the rematch");
		if (elapsed >= 3 && elapsed < 5)
			MatchMusicExpect(fabs(position - (elapsed - 2)) < 0.5f,
				"playback advances at normal speed from the top");
		if (elapsed >= 7)
			MatchMusicExpect(MatchMusicLoopError(position, elapsed - 2) < 0.5f,
				"loop continues on time instead of restarting or drifting");
		if (matchMusicTestPreviousPosition > 3 && position >= 0 && position < 1)
			matchMusicTestLooped = true;
		matchMusicTestPreviousPosition = position;
	} else if (elapsed >= 18.2 && elapsed < 19.8) {
		MatchMusicExpect(matchMusicTestLooped, "track wrapped to its start");
		MatchMusicExpect(g_matchMusicEmitter != __NULL__ && g_matchMusicGain > 0 && g_matchMusicGain < 1,
			"warmup fades without stopping early");
	} else if (elapsed >= 20.3 && elapsed < 21.9) {
		MatchMusicExpect(g_matchMusicEmitter == __NULL__, "fade completed; the countdown out of warmup stays silent");
	} else if (elapsed >= 22.1 && elapsed < 25) {
		/* Serial 5 names the track that just played, so the other one starts. */
		MatchMusicExpect(g_matchMusicEmitter != __NULL__ && g_matchMusicTrack == "music/_match_music_test/a.ogg",
			"the fight out of warmup starts a different track");
		/* Stay clear of this shorter track's loop point. */
		if (elapsed >= 22.6 && elapsed < 23.8)
			MatchMusicExpect(fabs(position - (elapsed - 22)) < 0.5f, "the new track starts from the top");
	} else if (elapsed >= 27.3) {
		MatchMusicExpect(g_matchMusicEmitter == __NULL__, "leaving the arena modes releases music");
		prior("duel", "LIVE", 3i);
		Music_MatchStop();
		MatchMusicExpect(g_matchMusicEmitter == __NULL__, "shutdown cleanup releases channel");
		matchMusicTestFinished = true;
		print(sprintf("MATCH_MUSIC_PASS: %i native assertions; folder, start, loop, rematch, warmup, new track, cleanup\n", matchMusicTestChecks));
		localcmd("quit\n");
	}
}
