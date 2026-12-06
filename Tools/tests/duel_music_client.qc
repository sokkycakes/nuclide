/* Native mixer regression: actual Duel startup, then controlled state changes. */
var float duelMusicTestStart;
var float duelMusicTestPreviousPosition;
var bool duelMusicTestLooped;
var bool duelMusicTestAudible;
var bool duelMusicTestFinished;
var int duelMusicTestChecks;
var float duelMusicTestNextLog;

static void
DuelMusicExpect(bool ok, string label)
{
	if (!ok) error(strcat("DUEL_MUSIC_FAIL: ", label));
	duelMusicTestChecks++;
}

__wrap void
Music_DuelWarmupUpdate(string mode, string arenaState)
{
	if (duelMusicTestFinished) return;
	if (duelMusicTestStart == 0) {
		if (mode != "duel" || arenaState != "WARMUP") return;
		duelMusicTestStart = cltime;
		print("DUEL_MUSIC: actual Duel warmup received\n");
	}
	float elapsed = cltime - duelMusicTestStart;
	string testMode = "duel";
	string testState = "WARMUP";
	if (elapsed >= 10 && elapsed < 12) testState = "COUNTDOWN";
	else if (elapsed >= 12 && elapsed < 13) testState = "LIVE";
	else if (elapsed >= 14 && elapsed < 14.5) testState = "COUNTDOWN";
	else if (elapsed >= 16) testMode = "deathmatch";
	prior(testMode, testState);

	DuelMusicExpect(cvar("musicvolume") == 0.25f, "music volume preference preserved");
	if (elapsed < 10) {
		DuelMusicExpect(g_duelMusicEmitter != __NULL__, "warmup owns an emitter");
		float position = getsoundtime(g_duelMusicEmitter, CHAN_BODY);
		/* The stream write cursor wraps before OpenAL drains queued audio,
		 * so its playback query may temporarily be relative to the next loop. */
		if (elapsed > 2 && position < 0) position += 5.8295f;
		/* Catch queue-position rewinds even when a tiny repeated fragment
		 * still has nonzero decoded samples and occasionally wraps. */
		if (elapsed >= 2 && elapsed < 5) {
			DuelMusicExpect(fabs(position - elapsed) < 0.5f,
				"playback advances at normal speed instead of repeating queued fragments");
		}
		float level = 0;
		/* OpenAL queues decoded blocks ahead of playback. Its level query
		 * calls the streaming decoder at an earlier offset; do not disturb
		 * that decoder while checking the actual OpenAL playback clock. */
		if (cvar("duel_music_test_levels"))
			level = getchannellevel(g_duelMusicEmitter, CHAN_BODY);
		if (elapsed >= duelMusicTestNextLog) {
			print(sprintf("DUEL_MUSIC: elapsed=%g position=%g level=%g\n", elapsed, position, level));
			duelMusicTestNextLog = elapsed + 1;
		}
		if (position > 1 && level > 0)
			duelMusicTestAudible = true;
		if (duelMusicTestPreviousPosition > 5 && position >= 0 && position < 1)
			duelMusicTestLooped = true;
		duelMusicTestPreviousPosition = position;
	} else if (elapsed < 11.15) {
		DuelMusicExpect(g_duelMusicEmitter != __NULL__ && g_duelMusicFadeEnd > cltime,
			"countdown fades without stopping early");
	} else if (elapsed >= 11.3 && elapsed < 13) {
		DuelMusicExpect(g_duelMusicEmitter == __NULL__, "fade completed and live stays silent");
	} else if (elapsed >= 13 && elapsed < 14) {
		DuelMusicExpect(g_duelMusicEmitter != __NULL__ && g_duelMusicFadeEnd == 0,
			"return to warmup restarts music");
	} else if (elapsed >= 14.6 && elapsed < 16) {
		DuelMusicExpect(g_duelMusicEmitter != __NULL__ && g_duelMusicFadeEnd == 0,
			"cancelled countdown restores loop");
	} else if (elapsed >= 16) {
		DuelMusicExpect(g_duelMusicEmitter == __NULL__, "leaving Duel releases music");
		if (cvar("duel_music_test_levels"))
			DuelMusicExpect(duelMusicTestAudible, "native mixer decoded audible stereo track");
		DuelMusicExpect(duelMusicTestLooped, "track wrapped without restarting each frame");
		prior("duel", "WARMUP");
		Music_DuelWarmupStop();
		DuelMusicExpect(g_duelMusicEmitter == __NULL__, "shutdown cleanup releases channel");
		duelMusicTestFinished = true;
		print(sprintf("DUEL_MUSIC_PASS: %i native assertions; loop, fade, cancellation, cleanup\n", duelMusicTestChecks));
		localcmd("quit\n");
	}
}
