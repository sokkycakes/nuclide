/*
 * Copyright (c) 2016-2022 Vera Visions LLC.
 *
 * Permission to use, copy, modify, and distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF MIND, USE, DATA OR PROFITS, WHETHER
 * IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING
 * OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
*/

/* We'll let the menu handle the music, as it may want to do special stuff with
 * track orders and whatnot. We also cannot predict the paths that easily
 * without making wrong assumptions. */

/*
====================
Music_ParseTrack

Handles EV_MUSICTRACK, a type of music track that only plays once.
====================
*/
void
Music_ParseTrack(void)
{
	int track;
	track = readbyte();
	localcmd(sprintf("menu_musictrack %i\n", track));
}

/*
====================
Music_ParseLoop

Handles EV_MUSICLOOP, a type of music track that loops continously.
====================
*/
void
Music_ParseLoop(void)
{
	int track;
	track = readbyte();
	localcmd(sprintf("menu_musicloop %i\n", track));
}

void
Music_ReadLoop(void)
{
	float trackID = readfloat();
	string musicTrack = substring(modelnameforindex(trackID), 3, -1);
	localcmd(strcat("music ", musicTrack, " 1\n"));
}

void
Music_ReadOnce(void)
{
	float trackID = readfloat();
	string musicTrack = substring(modelnameforindex(trackID), 3, -1);
	localcmd(strcat("music ", musicTrack, " 0\n"));
}

void
Music_Stop(void)
{
	localcmd("stopmusic\n");
}

/* Engine channel flag: muffles the channel behind a low-pass filter. The
 * engine glides it in and out, so it only has to follow the menu state. */
#define SOUNDFLAG_LOWPASS 16384

/* Any engine menu counts: pause, settings, the arena selector. The console
 * does not. */
bool
Music_MenuOpen(void)
{
	return (g_focus == false);
}

/* A private engine sound channel gives Duel an exact fade without changing
 * the user's music volume or the title menu's playlist. FTE also resolves
 * sounds from the gamedir, so the track can stay in music/. */
#define DUEL_WARMUP_TRACK "music/mgpo_warmuploop.ogg"
#define DUEL_WARMUP_FADE 1.2f

var entity g_duelMusicEmitter;
var float g_duelMusicFadeEnd;

void
Music_DuelWarmupStop(void)
{
	if (g_duelMusicEmitter) {
		soundupdate(g_duelMusicEmitter, CHAN_BODY, "", -1.0f, ATTN_NONE, 100, 0, 0);
		remove(g_duelMusicEmitter);
		g_duelMusicEmitter = __NULL__;
	}
	g_duelMusicFadeEnd = 0.0f;
}

/* Run once per display frame, including spectators and menu overlays.
 * cltime keeps the fade independent of server pause and network timing. */
void
Music_DuelWarmupUpdate(string mode, string arenaState)
{
	float gain = 1.0f;
	float flags = SOUNDFLAG_FORCELOOP | SOUNDFLAG_NOSPACIALISE
		| SOUNDFLAG_NOREVERB | SOUNDFLAG_ABSVOLUME;

	if (Music_MenuOpen()) {
		flags |= SOUNDFLAG_LOWPASS;
	}

	if (mode != "duel") {
		Music_DuelWarmupStop();
		return;
	}

	if (arenaState == "WARMUP") {
		/* Cancelling the initial countdown restores the existing loop. */
		g_duelMusicFadeEnd = 0.0f;
		if (!g_duelMusicEmitter) {
			precache_sound(DUEL_WARMUP_TRACK);
			g_duelMusicEmitter = spawn();
		}
	} else if (g_duelMusicEmitter && STRING_SET(arenaState)) {
		if (g_duelMusicFadeEnd == 0.0f) {
			g_duelMusicFadeEnd = cltime + DUEL_WARMUP_FADE;
		}
	}

	if (!g_duelMusicEmitter) {
		return;
	}
	if (g_duelMusicFadeEnd > 0.0f) {
		gain = bound(0.0f, (g_duelMusicFadeEnd - cltime) / DUEL_WARMUP_FADE, 1.0f);
		if (gain <= 0.0f) {
			Music_DuelWarmupStop();
			return;
		}
	}

	/* Match engine music mixing: musicvolume plus mastervolume, independent
	 * of effects volume. A named update also starts a missing channel. Do not
	 * use getsoundtime < 0 to decide whether to restart: OpenAL can report a
	 * negative offset while queued audio crosses the end of a looping stream. */
	gain *= bound(0.0f, cvar("musicvolume"), 1.0f);
	soundupdate(g_duelMusicEmitter, CHAN_BODY, DUEL_WARMUP_TRACK, gain, ATTN_NONE, 100, flags, 0);
}

/* Match music is one playlist for every map: every .ogg and .wav in the
 * folder below, whatever it is called. A random track loops from the first
 * fight through every round, match end and rematch. Only warmup ends it,
 * and the next fight out of warmup starts another. It owns a second private
 * channel, so it shares the warmup loop's volume rules. */
#define MATCH_MUSIC_TRACKS 64
#define MATCH_MUSIC_FADE_IN 0.5f
#define MATCH_MUSIC_FADE_OUT 2.0f

/* Archstiletto does not use the random playlist. The boss hears their own
 * theme; challengers and spectators hear the challengers' theme. The server
 * publishes the boss's entity number as arch_boss. */
#define ARCH_BOSS_TRACK "music/arena/dmc3battle01.ogg"
#define ARCH_CHALLENGER_TRACK "music/arena/nanorisk.ogg"
/* DMC3 measures 1.8 dB quieter than nanorisk. Apply the correction to the
 * track whenever it plays, including the random Duel/Freeze Tag playlist. */
#define ARCH_BOSS_TRACK_GAIN 1.24f

var string g_matchMusicFolder = "music/arena";
var string g_matchMusicTracks[MATCH_MUSIC_TRACKS];
var entity g_matchMusicEmitter;
var string g_matchMusicTrack;
var int g_matchMusicIndex;
var int g_matchMusicCount = -1i;
var bool g_matchMusicWanted;
var float g_matchMusicGain;
var float g_matchMusicLastUpdate;

/* Name order puts the server's random serial on the same track for every client. */
static void
Music_MatchFindTracks(void)
{
	searchhandle tracks = search_begin(sprintf("%s/*.ogg:%s/*.wav", g_matchMusicFolder, g_matchMusicFolder),
		SEARCH_NAMESORT | SEARCH_MULTISEARCH | SEARCH_INSENSITIVE, TRUE);

	g_matchMusicCount = 0i;

	if (tracks < 0) {
		return;
	}

	g_matchMusicCount = (int)min(search_getsize(tracks), MATCH_MUSIC_TRACKS);

	for (int i = 0i; i < g_matchMusicCount; i++) {
		g_matchMusicTracks[i] = strzone(search_getfilename(tracks, i));
	}

	search_end(tracks);
}

void
Music_MatchStop(void)
{
	if (g_matchMusicEmitter) {
		soundupdate(g_matchMusicEmitter, CHAN_BODY, "", -1.0f, ATTN_NONE, 100, 0, 0);
		remove(g_matchMusicEmitter);
		g_matchMusicEmitter = __NULL__;
	}
	g_matchMusicGain = 0.0f;
}

/* Run once per display frame, like the warmup loop. The serial is the
 * server's random pick; it only matters when starting from silence.
 * archBoss is the Archstiletto boss's entity number (0 when none). */
void
Music_MatchUpdate(string mode, string arenaState, int serial, int archBoss)
{
	float frameTime = bound(0.0f, cltime - g_matchMusicLastUpdate, 0.1f);
	float flags = SOUNDFLAG_FORCELOOP | SOUNDFLAG_NOSPACIALISE
		| SOUNDFLAG_NOREVERB | SOUNDFLAG_ABSVOLUME;
	string fixedTrack = "";

	g_matchMusicLastUpdate = cltime;

	if (Music_MenuOpen()) {
		flags |= SOUNDFLAG_LOWPASS;
	}

	if (mode != "duel" && mode != "freezetag" && mode != "archstiletto") {
		arenaState = "";
	}

	/* Only the boss's own client hears the boss theme. Spectators watching
	 * the boss are not the boss, so they hear the challengers' theme. */
	if (mode == "archstiletto") {
		if (archBoss > 0i && archBoss == player_localnum + 1i) {
			fixedTrack = ARCH_BOSS_TRACK;
		} else {
			fixedTrack = ARCH_CHALLENGER_TRACK;
		}
	}

	switch (arenaState) {
	case "LIVE":
	case "SUDDEN DEATH":
	case "ROUND END":
	case "MATCH END":
		g_matchMusicWanted = true;
		break;
	case "COUNTDOWN":
		/* Archstiletto resets and holds the roster for the boss reveal
		 * before showing 5..1. Start the boss theme during that hold. */
		if (fixedTrack == ARCH_BOSS_TRACK) {
			g_matchMusicWanted = true;
		}
		/* Between rounds and into a rematch the track carries on. Other
		 * themes start out of warmup when the fight goes live. */
		break;
	default:
		g_matchMusicWanted = false;
	}

	/* Starting the boss reveal must not wait for the challenger's two-second
	 * fade: that would consume most of the reveal before the boss intro plays. */
	if (g_matchMusicEmitter && STRING_SET(fixedTrack) && g_matchMusicTrack != fixedTrack) {
		if (fixedTrack == ARCH_BOSS_TRACK && arenaState == "COUNTDOWN") {
			Music_MatchStop();
		} else {
			g_matchMusicWanted = false;
		}
	}

	if (g_matchMusicWanted && !g_matchMusicEmitter) {
		if (STRING_SET(fixedTrack)) {
			g_matchMusicTrack = fixedTrack;
			precache_sound(g_matchMusicTrack);
			g_matchMusicEmitter = spawn();
		} else if (g_matchMusicCount < 0i) {
			Music_MatchFindTracks();
		}
		if (!g_matchMusicEmitter && g_matchMusicCount > 0i) {
			int pick = (int)fabs(serial) % g_matchMusicCount;

			/* Never the track that just played. */
			if (STRING_SET(g_matchMusicTrack) && pick == g_matchMusicIndex) {
				pick = (pick + 1i) % g_matchMusicCount;
			}

			g_matchMusicIndex = pick;
			g_matchMusicTrack = g_matchMusicTracks[pick];
			precache_sound(g_matchMusicTrack);
			g_matchMusicEmitter = spawn();
		}
	}

	if (!g_matchMusicEmitter) {
		return;
	}

	if (g_matchMusicWanted) {
		g_matchMusicGain = min(1.0f, g_matchMusicGain + frameTime / MATCH_MUSIC_FADE_IN);
	} else {
		g_matchMusicGain -= frameTime / MATCH_MUSIC_FADE_OUT;
		if (g_matchMusicGain <= 0.0f) {
			Music_MatchStop();
			return;
		}
	}

	float trackGain = (g_matchMusicTrack == ARCH_BOSS_TRACK) ? ARCH_BOSS_TRACK_GAIN : 1.0f;
	soundupdate(g_matchMusicEmitter, CHAN_BODY, g_matchMusicTrack,
		g_matchMusicGain * bound(0.0f, cvar("musicvolume"), 1.0f) * trackGain,
		ATTN_NONE, 100, flags, 0);
}
