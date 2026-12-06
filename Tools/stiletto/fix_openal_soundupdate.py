"""Preserve the OpenAL stream write cursor on volume-only sound updates."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE_ROOT = ROOT.parent / 'workspace/fteqw'
OLD = b'\tint\t\tabsstartpos = updateonly?sc->GetChannelPos?sc->GetChannelPos(sc, target_chan)<<PITCHSHIFT:target_chan->pos:0;'
NEW = b'''\tssamplepos_t absstartpos = updateonly ? target_chan->pos : 0;
\t/* OpenAL streams keep pos at the end of their queued audio. A volume
\t * update must preserve that write cursor, not replace it with the
\t * audible playback position (which would queue the same samples again).
\t * Explicit seeks still resolve relative to the current playback point. */
\tif (updateonly && timeoffset != 0.0 && sc->GetChannelPos)
\t\tabsstartpos = sc->GetChannelPos(sc, target_chan) << PITCHSHIFT;'''

for tree in [ENGINE_ROOT, ENGINE_ROOT / '_worktrees/webcore-cpu-renderer']:
    path = tree / 'engine/client/snd_dma.c'
    data = path.read_bytes()
    newline = b'\r\n' if b'\r\n' in data else b'\n'
    replacement = NEW.replace(b'\n', newline)
    if replacement in data:
        print(f'Already fixed: {path}')
        continue
    if data.count(OLD) != 1:
        raise RuntimeError(f'Expected one unchanged sound-update cursor in {path}')
    path.write_bytes(data.replace(OLD, replacement, 1))
    print(f'Fixed: {path}')
