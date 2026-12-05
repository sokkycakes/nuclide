/* Native mixer regression: music is muffled while a menu is open. The engine's
 * capture device records what the software mixer produced; the runner measures
 * a low and a high tone in it. Needs an engine with fix_sound_lowpass.py. */
var float matchMuffleTestStart;
var float matchMuffleTestStopped;
var bool matchMuffleTestMenu;
var float matchMuffleTestNextLog;

__wrap bool
Music_MenuOpen(void)
{
	if (matchMuffleTestStart) return matchMuffleTestMenu;
	return prior();
}

/* Keep the warmup loop out of the recording. */
__wrap void
Music_DuelWarmupUpdate(string mode, string arenaState)
{
	prior("", "");
}

__wrap void
Music_MatchUpdate(string mode, string arenaState, int serial)
{
	if (matchMuffleTestStopped) {
		if (cltime > matchMuffleTestStopped + 1) localcmd("quit\n");
		return;
	}
	if (matchMuffleTestStart == 0) {
		if (mode != "duel" || arenaState != "WARMUP") return;
		matchMuffleTestStart = cltime;
		g_matchMusicFolder = "music/_match_music_test";
		print("MATCH_MUSIC: actual Duel warmup received\n");
	}
	float elapsed = cltime - matchMuffleTestStart;
	matchMuffleTestMenu = (elapsed >= 4 && elapsed < 8);
	prior("duel", "LIVE", 0i);

	if (elapsed >= matchMuffleTestNextLog) {
		print(sprintf("MATCH_MUSIC: elapsed=%g menu=%d track=%s gain=%g position=%g\n", elapsed, matchMuffleTestMenu,
			g_matchMusicEmitter ? g_matchMusicTrack : "-", g_matchMusicGain,
			g_matchMusicEmitter ? getsoundtime(g_matchMusicEmitter, CHAN_BODY) : -1));
		matchMuffleTestNextLog = elapsed + 1;
	}
	if (elapsed >= 12) {
		Music_MatchStop();
		localcmd("capturestop\n");
		matchMuffleTestStopped = cltime;
		print("MATCH_MUSIC_CAPTURED\n");
	}
}
