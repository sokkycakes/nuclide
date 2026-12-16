"""Build the positional charge loop and full-charge chime."""
from pathlib import Path
import io
import math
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

# A rising fifth signals full charge over the sustained cannon loop.
rate = 44100
frames = array('h')
for i in range(int(rate * 0.42)):
    t = i / rate
    sample = 0.0
    for start, frequency in ((0, 880), (0.075, 1320)):
        age = t - start
        if age < 0:
            continue
        phase = math.tau * frequency * age
        envelope = min(1, age / 0.004) * math.exp(-age * 12)
        sample += envelope * (math.sin(phase) + 0.2 * math.sin(2 * phase))
    frames.append(round(15500 * sample * min(1, (0.42 - t) / 0.03)))
if sys.byteorder != 'little':
    frames.byteswap()
with wave.open(str(SOURCE.with_name('juliet_charge_max.wav')), 'wb') as chime:
    chime.setparams((1, 2, rate, 0, 'NONE', 'not compressed'))
    chime.writeframes(frames.tobytes())
