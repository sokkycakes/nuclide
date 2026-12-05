"""Add a per-channel low-pass (CF_CLI_LOWPASS) that glides in and out, for muffling music under menus."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE_ROOT = ROOT.parent / 'workspace/fteqw'
MARKER = b'CF_CLI_LOWPASS'
FILES = {
    'engine/client/sound.h': [
        (b'''#define CF_CLI_STATIC		8192	//started via ambientsound/svc_spawnstaticsound
''', b'''#define CF_CLI_STATIC		8192	//started via ambientsound/svc_spawnstaticsound
#define CF_CLI_LOWPASS		16384	//muffles the channel. toggling it on a playing channel glides over snd_lowpass_time.
'''),
        (b'''	int		master_vol;		// 0-255 master volume
''', b'''	int		master_vol;		// 0-255 master volume
	float	lowpass;		// 0=open, 1=fully muffled. glides towards CF_CLI_LOWPASS.
	float	lowpassstate[MAXSOUNDCHANNELS][2];	// software mixer filter memory
'''),
    ],
    'engine/client/snd_dma.c': [
        (b'''cvar_t snd_device				= CVARAFD(	"s_device", "",
''', b'''cvar_t snd_lowpass_cutoff		= CVARD(	"snd_lowpass_cutoff", "700", "Cutoff in Hz for channels muffled by gamecode, like music under a menu.");
cvar_t snd_lowpass_time			= CVARD(	"snd_lowpass_time", "0.35", "Seconds a channel takes to become muffled or clear again.");
cvar_t snd_device				= CVARAFD(	"s_device", "",
'''),
        (b'''	Cvar_Register(&snd_device,		"Sound controls");
''', b'''	Cvar_Register(&snd_lowpass_cutoff,	"Sound controls");
	Cvar_Register(&snd_lowpass_time,	"Sound controls");
	Cvar_Register(&snd_device,		"Sound controls");
'''),
        (b'''	memset (target_chan, 0, sizeof(*target_chan));
''', b'''	{	/*updates rebuild the channel, but a glide and its filter memory belong to the sound. new sounds start as flagged.*/
		float lowpass = updateonly ? target_chan->lowpass : ((flags & CF_CLI_LOWPASS) ? 1 : 0);
		float lowpassstate[MAXSOUNDCHANNELS][2];
		memcpy(lowpassstate, target_chan->lowpassstate, sizeof(lowpassstate));
		memset (target_chan, 0, sizeof(*target_chan));
		target_chan->lowpass = lowpass;
		if (updateonly)
			memcpy(target_chan->lowpassstate, lowpassstate, sizeof(lowpassstate));
	}
'''),
    ],
    'engine/client/snd_mix.c': [
        (b'''static portable_samplegroup_t paintbuffer[PAINTBUFFER_SIZE];	//FIXME: we really ought to be using SSE and floats or something.
''', b'''static portable_samplegroup_t paintbuffer[PAINTBUFFER_SIZE];	//FIXME: we really ought to be using SSE and floats or something.
static portable_samplegroup_t lowpassdry[PAINTBUFFER_SIZE];	//the rest of the mix, while a muffled channel is painted on its own

//a muffled channel is painted into a cleared region, filtered, then rejoined with what was there.
static void SND_LowPassBegin(int start, int count)
{
	memcpy(lowpassdry, paintbuffer+start, count*sizeof(*paintbuffer));
	memset(paintbuffer+start, 0, count*sizeof(*paintbuffer));
}
static void SND_LowPassEnd(soundcardinfo_t *sc, channel_t *ch, int start, int count)
{
	extern cvar_t snd_lowpass_cutoff, snd_lowpass_time;
	float target = (ch->flags & CF_CLI_LOWPASS)?1:0;
	float step = (snd_lowpass_time.value > 0)?count / (sc->sn.speed * snd_lowpass_time.value):1;
	double open = min(18000, sc->sn.speed*0.45), cutoff = bound(40, snd_lowpass_cutoff.value, open);
	double w, cosw, alpha, a0, a1, a2, b0, b1, b2, x, y, z1, z2;
	int c, i, numc = bound(1, sc->sn.numchannels, MAXSOUNDCHANNELS);

	if (ch->lowpass < target)
		ch->lowpass = min(target, ch->lowpass + step);
	else
		ch->lowpass = max(target, ch->lowpass - step);

	if (ch->lowpass <= 0)
	{	//fully open again. forget the filter so the next glide starts clean.
		memset(ch->lowpassstate, 0, sizeof(ch->lowpassstate));
		for (i = 0; i < count; i++)
			for (c = 0; c < numc; c++)
				paintbuffer[start+i].s[c] += lowpassdry[i].s[c];
		return;
	}

	//two-pole butterworth, its cutoff sweeping on a log scale so the glide sounds even.
	w = 2*M_PI * open*pow(cutoff/open, ch->lowpass) / sc->sn.speed;
	cosw = cos(w);
	alpha = sin(w) / (2*0.70710678);
	a0 = 1 + alpha;
	b1 = (1 - cosw) / a0;
	b0 = b2 = b1/2;
	a1 = -2*cosw / a0;
	a2 = (1 - alpha) / a0;
	for (c = 0; c < numc; c++)
	{
		z1 = ch->lowpassstate[c][0];
		z2 = ch->lowpassstate[c][1];
		for (i = 0; i < count; i++)
		{
			x = paintbuffer[start+i].s[c];
			y = b0*x + z1;
			z1 = b1*x - a1*y + z2;
			z2 = b2*x - a2*y;
			paintbuffer[start+i].s[c] = lowpassdry[i].s[c] + y;
		}
		ch->lowpassstate[c][0] = z1;
		ch->lowpassstate[c][1] = z2;
	}
}
'''),
        (b'''	int rate;

	while (sc->paintedtime < endtime)
''', b'''	int rate;
	int lowpassstart;

	while (sc->paintedtime < endtime)
'''),
        (b'''					switch(scache->format)
					{
					case QAF_S8:
''', b'''					lowpassstart = -1;
					if ((ch->flags & CF_CLI_LOWPASS) || ch->lowpass > 0)
					{	//mono sounds on surround devices paint from the start of the buffer
						lowpassstart = (scache->numchannels==2 || sc->sn.numchannels <= 2)?ltime-sc->paintedtime:0;
						SND_LowPassBegin(lowpassstart, count);
					}
					switch(scache->format)
					{
					case QAF_S8:
'''),
        (b'''					}
					ltime += count;
					ch->pos += rate * count;
''', b'''					}
					if (lowpassstart >= 0)
						SND_LowPassEnd(sc, ch, lowpassstart, count);
					ltime += count;
					ch->pos += rate * count;
'''),
    ],
    'engine/client/snd_al.c': [
        (b'''#define AL_FILTER_NULL                           0x0000
''', b'''#define AL_FILTER_NULL                           0x0000
#define AL_DIRECT_FILTER                         0x20005
#define AL_FILTER_TYPE                           0x8001
#define AL_FILTER_LOWPASS                        0x0001
#define AL_LOWPASS_GAIN                          0x0001
#define AL_LOWPASS_GAINHF                        0x0002
'''),
        (b'''		#define	palEffectfv						alEffectfv
	#else
''', b'''		#define	palEffectfv						alEffectfv
		#define	palGenFilters					alGenFilters
		#define	palDeleteFilters				alDeleteFilters
		#define	palFilteri						alFilteri
		#define	palFilterf						alFilterf
	#else
		static ALvoid (AL_APIENTRY *palGenFilters)(ALsizei n, ALuint *filters);
		static ALvoid (AL_APIENTRY *palDeleteFilters)(ALsizei n, const ALuint *filters);
		static ALvoid (AL_APIENTRY *palFilteri)(ALuint filter, ALenum param, ALint iValue);
		static ALvoid (AL_APIENTRY *palFilterf)(ALuint filter, ALenum param, ALfloat flValue);
'''),
        (b'''		qbyte queuesize;
		ALuint		 queue_b[3];
		usamplepos_t queue_f[3];
	} *source;
''', b'''		qbyte queuesize;
		ALuint		 queue_b[3];
		usamplepos_t queue_f[3];
		qbyte lowpassed;		//this source has our direct filter attached
		double lowpasstime;		//when its glide last moved
	} *source;
'''),
        (b'''	int cureffect;
	ALuint effectslot;			//the global reverb slot
''', b'''	ALuint lowpassfilter;		//scratch filter. sources copy its settings when it is attached.
	qboolean lowpassfailed;
	int cureffect;
	ALuint effectslot;			//the global reverb slot
'''),
        (b'''	palSourcef(src, AL_GAIN, min(cvolume, 1));	//openal only supports a max volume of 1. anything above is an error and will be clamped.
''', b'''	palSourcef(src, AL_GAIN, min(cvolume, 1));	//openal only supports a max volume of 1. anything above is an error and will be clamped.
#ifdef USEEFX
	if ((chan->flags & CF_CLI_LOWPASS) || chan->lowpass > 0)
	{
		extern cvar_t snd_lowpass_cutoff, snd_lowpass_time;
		double now = Sys_DoubleTime();
		float target = (chan->flags & CF_CLI_LOWPASS)?1:0;
		float step = (snd_lowpass_time.value > 0)?bound(0, now - oali->source[chnum].lowpasstime, 0.1) / snd_lowpass_time.value:1;
		if (chan->lowpass < target)
			chan->lowpass = min(target, chan->lowpass + step);
		else
			chan->lowpass = max(target, chan->lowpass - step);
		oali->source[chnum].lowpasstime = now;

		if (palGenFilters && palFilteri && palFilterf && !oali->lowpassfailed)
		{
			palGetError();
			if (!oali->lowpassfilter)
			{
				palGenFilters(1, &oali->lowpassfilter);
				palFilteri(oali->lowpassfilter, AL_FILTER_TYPE, AL_FILTER_LOWPASS);
			}
			//efx only offers a shelf around 5khz. match what a two-pole filter at our cutoff passes there.
			palFilterf(oali->lowpassfilter, AL_LOWPASS_GAIN, 1);
			palFilterf(oali->lowpassfilter, AL_LOWPASS_GAINHF, pow(bound(0.001, pow(snd_lowpass_cutoff.value/5000, 2), 1), chan->lowpass));
			palSourcei(src, AL_DIRECT_FILTER, (chan->lowpass > 0)?oali->lowpassfilter:AL_FILTER_NULL);
			oali->source[chnum].lowpassed = chan->lowpass > 0;
			if (palGetError())
			{
				Con_Printf(SDRVNAME ": low-pass filters are not available on this device\\n");
				oali->lowpassfailed = true;
			}
		}
	}
	else if (oali->source[chnum].lowpassed)
	{	//sources get reused by other sounds
		palSourcei(src, AL_DIRECT_FILTER, AL_FILTER_NULL);
		oali->source[chnum].lowpassed = false;
	}
#endif
'''),
        (b'''		palEffectfv = palGetProcAddress("alEffectfv");
''', b'''		palEffectfv = palGetProcAddress("alEffectfv");
		palGenFilters = palGetProcAddress("alGenFilters");
		palDeleteFilters = palGetProcAddress("alDeleteFilters");
		palFilteri = palGetProcAddress("alFilteri");
		palFilterf = palGetProcAddress("alFilterf");
'''),
        (b'''#ifdef USEEFX
	if (palDeleteAuxiliaryEffectSlots)
	{
''', b'''#ifdef USEEFX
	if (palDeleteFilters && oali->lowpassfilter)
		palDeleteFilters(1, &oali->lowpassfilter);
	if (palDeleteAuxiliaryEffectSlots)
	{
'''),
    ],
}

for tree in [ENGINE_ROOT, ENGINE_ROOT / '_worktrees/webcore-cpu-renderer']:
    pending = {}
    for name, edits in FILES.items():
        path = tree / name
        data = path.read_bytes()
        if MARKER in data:
            print(f'Already fixed: {path}')
            continue
        newline = b'\r\n' if b'\r\n' in data else b'\n'
        for old, new in edits:
            old = old.replace(b'\n', newline)
            if data.count(old) != 1:
                raise RuntimeError(f'Expected one unchanged anchor in {path}: {old[:50]!r}')
            data = data.replace(old, new.replace(b'\n', newline), 1)
        pending[path] = data
    # Nothing is written unless every file in the tree matched.
    for path, data in pending.items():
        backup = path.with_name(path.name + '.before-lowpass-20260929')
        if not backup.exists():
            backup.write_bytes(path.read_bytes())
        path.write_bytes(data)
        print(f'Fixed: {path}')
