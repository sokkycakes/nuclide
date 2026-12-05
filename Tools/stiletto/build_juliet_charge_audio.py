"""Build a positional mono charge loop with an FTE cue at 1.85 seconds."""
from pathlib import Path
import io
import struct
import wave
from array import array
import sys

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'base/sound/weapons/julietcharge.wav'
OUTPUT = SOURCE.with_name('julietcharge_loop.wav')

with wave.open(str(SOURCE), 'rb') as source:
    params = source.getparams()
    data = source.readframes(params.nframes)

# World-space effects must be mono for positional playback on audio backends
# that play stereo buffers without spatialization. Keep sample timing intact.
if params.nchannels == 2:
    assert params.sampwidth == 2, 'Expected signed 16-bit charge PCM'
    samples = array('h', data)
    if sys.byteorder != 'little':
        samples.byteswap()
    mono = array('h', ((int(samples[i]) + int(samples[i + 1])) // 2
                       for i in range(0, len(samples), 2)))
    if sys.byteorder != 'little':
        mono.byteswap()
    data = mono.tobytes()
    params = params._replace(nchannels=1)
assert params.nchannels == 1

assert (params.nframes, params.framerate) == (218069, 32006), 'Update JULIET_CHARGE_LOOP_END'
loop_start = round(1.85 * params.framerate)
# FTE reads the first cue sample offset and loops to the end of PCM data.
cue = struct.pack('<7I', 1, 0, loop_start, int.from_bytes(b'data', 'little'), 0, 0, loop_start)
buffer = io.BytesIO()
with wave.open(buffer, 'wb') as output:
    output.setparams(params)
    output.writeframes(data)
riff = buffer.getvalue()
chunk = b'cue ' + struct.pack('<I', len(cue)) + cue
result = riff[:4] + struct.pack('<I', len(riff) + len(chunk) - 8) + riff[8:] + chunk
OUTPUT.write_bytes(result)

with wave.open(str(OUTPUT), 'rb') as output:
    assert output.getparams() == params
    assert output.readframes(params.nframes) == data
assert struct.unpack_from('<I', result, len(result) - 4)[0] == 59211
print(f'{OUTPUT}: mono forward loop {loop_start / params.framerate:.6f}s to {params.nframes / params.framerate:.6f}s')
