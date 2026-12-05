"""Read loop points from Ogg Vorbis comments so tagged music loops a section."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE_ROOT = ROOT.parent / 'workspace/fteqw'
MARKER = b'quintptr_t loopend;'
EDITS = [
    (b'''\tquintptr_t pcmtotal;
\tfloat timetotal;
''', b'''\tquintptr_t pcmtotal;
\tquintptr_t loopend;\t//source frames, 0 for the natural end
\tfloat timetotal;
'''),
    (b'''\tint bytesread;

\tint outspeed = snd_speed;
''', b'''\tint bytesread;
\tint endbytes = 0;

\tint outspeed = snd_speed;
'''),
    (b'''\tstart *= 2*dec->srcchannels;
\tlength *= 2*dec->srcchannels;
''', b'''\tstart *= 2*dec->srcchannels;
\tlength *= 2*dec->srcchannels;

\tif (dec->loopend)
\t{\t/*a tagged loop ends early, and the mixer resumes from sfx->loopstart*/
\t\tendbytes = (int)(dec->loopend * (double)outspeed / dec->srcspeed) * 2*dec->srcchannels;
\t\tif (start >= endbytes)
\t\t\treturn NULL;
\t\tif (length && start+length > endbytes)
\t\t\tlength = endbytes - start;
\t}
'''),
    (b'''\t\tbuf->length = dec->decodedbytecount / (2 * dec->srcchannels);
''', b'''\t\tbuf->length = dec->decodedbytecount / (2 * dec->srcchannels);
\t\tif (endbytes && dec->decodedbytestart + dec->decodedbytecount > endbytes)
\t\t\tbuf->length = max(0, endbytes - dec->decodedbytestart) / (2 * dec->srcchannels);\t//resampled reads can overshoot
'''),
    (b'''\tbuffer->timetotal = buffer->pcmtotal / (float)buffer->srcspeed;
''', b'''\tbuffer->timetotal = buffer->pcmtotal / (float)buffer->srcspeed;

\t{\t/*loop points are source frames: LOOPSTART with LOOPLENGTH or LOOPEND, underscores optional*/
\t\textern int snd_speed;
\t\tvorbis_comment *c = p_ov_comment(&buffer->vf, -1);
\t\tdouble loopstart = -1, looplength = 0, loopend = 0;
\t\tint i;
\t\tfor (i = 0; c && i < c->comments; i++)
\t\t{
\t\t\tconst char *tag = c->user_comments[i];
\t\t\tif (!Q_strncasecmp(tag, "LOOPSTART=", 10))
\t\t\t\tloopstart = atof(tag+10);
\t\t\telse if (!Q_strncasecmp(tag, "LOOP_START=", 11))
\t\t\t\tloopstart = atof(tag+11);
\t\t\telse if (!Q_strncasecmp(tag, "LOOPLENGTH=", 11))
\t\t\t\tlooplength = atof(tag+11);
\t\t\telse if (!Q_strncasecmp(tag, "LOOP_LENGTH=", 12))
\t\t\t\tlooplength = atof(tag+12);
\t\t\telse if (!Q_strncasecmp(tag, "LOOPEND=", 8))
\t\t\t\tloopend = atof(tag+8);
\t\t\telse if (!Q_strncasecmp(tag, "LOOP_END=", 9))
\t\t\t\tloopend = atof(tag+9);
\t\t}
\t\tif (looplength > 0)
\t\t\tloopend = loopstart + looplength;
\t\tif (loopstart >= 0 && loopstart < buffer->pcmtotal)
\t\t{
\t\t\tbuffer->s->loopstart = loopstart * (double)snd_speed / buffer->srcspeed;
\t\t\tif (loopend > loopstart && loopend < buffer->pcmtotal)
\t\t\t\tbuffer->loopend = loopend;
\t\t}
\t}
'''),
]

for tree in [ENGINE_ROOT, ENGINE_ROOT / '_worktrees/webcore-cpu-renderer']:
    path = tree / 'engine/client/snd_ov.c'
    data = path.read_bytes()
    if MARKER in data:
        print(f'Already fixed: {path}')
        continue
    newline = b'\r\n' if b'\r\n' in data else b'\n'
    for old, new in EDITS:
        old = old.replace(b'\n', newline)
        if data.count(old) != 1:
            raise RuntimeError(f'Expected one unchanged Ogg decoder anchor in {path}: {old[:40]!r}')
        data = data.replace(old, new.replace(b'\n', newline), 1)
    path.write_bytes(data)
    print(f'Fixed: {path}')
