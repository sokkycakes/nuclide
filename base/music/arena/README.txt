In-match music playlist (Duel, Freeze Tag), shared by every map.

Drop .ogg (or .wav) files here with any file names. A random track starts when
the first fight out of warmup goes live and loops through every round, match
end and rematch. Warmup fades it out, and the next fight out of warmup starts a
different random track from the top. Everyone in a match hears the same one.

Archstiletto does not use the random playlist. Instead it plays two fixed
tracks from this folder by name (see src/client/music.qc):

    dmc3battle01.ogg   heard only by the boss, on their own client
    nanorisk.ogg       heard by challengers and by spectators

The boss theme starts during the spawn hold and reveal, before the five-second
countdown, and continues into the fight. Challenger and spectator music starts
at FIGHT. Rotating into the boss role replaces the previous challenger theme
at reveal start, so its fade cannot delay the boss intro. Leaving the boss role
fades the old theme out before the challenger theme starts at FIGHT.

dmc3battle01.ogg receives a 1.24x playback gain (about +1.9 dB) to match
nanorisk's measured loudness more closely. This also applies when Duel or
Freeze Tag picks it from the playlist; the Music slider still controls volume.

Whole-file loops are seamless when the file is cut as a loop. For an intro that
plays once followed by a looping section, tag the .ogg with loop points counted
in samples of the file's own sample rate:

    LOOPSTART=<first sample of the loop>
    LOOPLENGTH=<samples in the loop>      (or LOOPEND=<sample after the loop>)

    ffmpeg -i song.wav -c:a libvorbis -q:a 6 -metadata LOOPSTART=441000 -metadata LOOPLENGTH=5292000 song.ogg

Avoid .mp3: it pads the ends, so it cannot loop cleanly.

While a menu is open the music is muffled (low-pass). Tune it in the console
with snd_lowpass_cutoff (Hz, default 700) and snd_lowpass_time (seconds).
Volume follows the Music slider. Tracks are found when a map loads.
