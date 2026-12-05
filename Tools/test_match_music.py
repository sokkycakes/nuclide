"""Check the in-match music playlist using the native client VM and audio mixer."""
from pathlib import Path
import argparse
import array
import math
import os
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/match_music'
FIXTURES = ROOT / 'base/music/_match_music_test'
PROGRAM = ROOT / 'base/maps/match_music_test.dat'
CAPTURE = ROOT / 'base/match_music_capture'
SCRIPT = ROOT / 'base/match_music_capture.cfg'
LOW, HIGH = 300, 5000


def tone(samples, rate, pitch):
    """Amplitude of one frequency (Goertzel)."""
    coefficient = 2 * math.cos(2 * math.pi * pitch / rate)
    a = b = 0.0
    for sample in samples:
        a, b = sample + coefficient * a - b, a
    return math.sqrt(max(a * a + b * b - coefficient * a * b, 0)) * 2 / len(samples)


def check_muffle():
    """The capture must go clear, muffled, clear, keeping the low tone throughout."""
    recordings = sorted(CAPTURE.rglob('*.raw'))
    if not recordings:
        found = [path.name for path in CAPTURE.rglob('*')] if CAPTURE.exists() else []
        return 'no audio was captured; capture folder holds %d files %s' % (len(found), found[:3])
    layout = re.search(r'audio_(\d+)chan_(\d+)khz_(\d+)b', recordings[0].name)
    channels, rate = int(layout.group(1)), {11: 11025, 22: 22050, 44: 44100}.get(int(layout.group(2)), int(layout.group(2)) * 1000)
    if layout.group(3) != '16':
        return 'expected 16-bit capture'
    pcm = array.array('h')
    pcm.frombytes(recordings[0].read_bytes()[:recordings[0].stat().st_size // 2 * 2])
    left = pcm[0::channels]
    # Short slices keep the measurement wide enough to ignore small pitch
    # errors; each quarter second averages its slices.
    window, piece = rate // 4, rate // 50
    levels = []
    for start in range(0, len(left) - window, window):
        pieces = [left[at:at + piece] for at in range(start, start + window - piece + 1, piece)]
        low = sum(tone(samples, rate, LOW) for samples in pieces) / len(pieces)
        high = sum(tone(samples, rate, HIGH) for samples in pieces) / len(pieces)
        if low >= 20:  # the track has started
            levels.append((start / rate, low, high))
    if not levels:
        return 'the recording is silent'
    clearest = sorted(high / low for _, low, high in levels)[len(levels) // 2]
    if clearest < 0.7:
        return 'the unfiltered high tone is already weak (%.2f of the low tone)' % clearest
    phases = []
    for when, low, high in levels:
        share = high / low / clearest
        state = 'clear' if share > 0.7 else 'muffled' if share < 0.05 else 'gliding'
        if state != 'gliding' and (not phases or phases[-1][0] != state):
            phases.append([state, when, [], []])
        if state != 'gliding':
            phases[-1][2].append(low)
            phases[-1][3].append(share)
    for state, when, lows, shares in phases:
        print('MATCH_MUSIC: %s from %.2fs for %.2fs, low tone %.0f, high tone at %.1f%% of clear' % (
            state, when, len(lows) * window / rate, sum(lows) / len(lows), 100 * sum(shares) / len(shares)))
    if [phase[0] for phase in phases] != ['clear', 'muffled', 'clear']:
        return 'expected clear, muffled, clear; heard ' + ', '.join(phase[0] for phase in phases)
    if any(len(phase[2]) < 8 for phase in phases):
        return 'a phase was shorter than two seconds'
    if min(phases[1][2]) < 0.9 * max(phases[0][2]):
        return 'the low tone lost level while muffled'
    return ''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', default='', help='Audio device override; default uses normal engine output')
    parser.add_argument('--engine', default='fteqw64.exe')
    parser.add_argument('--loop-points', action='store_true',
                        help='Check LOOPSTART/LOOPLENGTH tags; needs an engine with fix_ogg_loop_points.py')
    parser.add_argument('--muffle', action='store_true',
                        help='Record the mixer and measure the menu low-pass; needs an engine with fix_sound_lowpass.py')
    options = parser.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / 'base/src/client'
    test = ('match_music_loop_client' if options.loop_points
            else 'match_music_muffle_client' if options.muffle else 'match_music_client')
    source = (source_dir / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/%s.qc\n#endlist' % test)
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='match_music_',
                                     dir=source_dir, delete=False) as handle:
        handle.write(source)
        source_path = Path(handle.name)
    try:
        compiled = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source_path.name,
                                   '-o', str(PROGRAM)],
                                  cwd=source_dir, capture_output=True, text=True)
        (BUILD / 'compile.log').write_text(compiled.stdout + compiled.stderr)
        if compiled.returncode:
            print(compiled.stdout[-5000:] + compiled.stderr)
            return 1
    finally:
        source_path.unlink()

    log = ROOT / 'base/match_music_test.log'
    log.unlink(missing_ok=True)
    shutil.rmtree(CAPTURE, ignore_errors=True)
    failure = ''
    # Different lengths and pitches; the text file must not join the playlist.
    FIXTURES.mkdir(parents=True, exist_ok=True)
    try:
        ffmpeg = [shutil.which('ffmpeg') or 'ffmpeg', '-y', '-v', 'error', '-f', 'lavfi']
        encode = ['-ac', '2', '-ar', '44100', '-c:a', 'libvorbis']
        if options.loop_points:
            # Intro, loop section and a tail past the loop end, in source frames.
            tones = ';'.join('sine=frequency=%d:sample_rate=44100:duration=%d[%s]' % (pitch, seconds, label)
                             for pitch, seconds, label in ((440, 1, 'i'), (660, 2, 'l'), (880, 1, 't')))
            subprocess.run(ffmpeg + ['-i', tones + ';[i][l][t]concat=n=3:v=0:a=1'] + encode
                           + ['-metadata', 'LOOPSTART=44100', '-metadata', 'LOOPLENGTH=88200',
                              str(FIXTURES / 'loop.ogg')], check=True)
        elif options.muffle:
            # Equal tones either side of the cutoff.
            subprocess.run(ffmpeg + ['-i', 'sine=frequency=%d:sample_rate=44100:duration=20[l];'
                                     'sine=frequency=%d:sample_rate=44100:duration=20[h];'
                                     '[l][h]amix=inputs=2:normalize=0,volume=2' % (LOW, HIGH)] + encode
                           + ['-q:a', '8', str(FIXTURES / 'tones.ogg')], check=True)
        else:
            for name, pitch, seconds in (('a', 440, 3), ('b', 660, 4)):
                subprocess.run(ffmpeg + ['-i', 'sine=frequency=%d:duration=%d' % (pitch, seconds)] + encode
                               + [str(FIXTURES / (name + '.ogg'))], check=True)
        (FIXTURES / 'notes.txt').write_text('not a track\n')

        env = os.environ.copy()
        env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
        args = [str(ROOT / options.engine), '-basedir', str(ROOT), '-manifest',
                str(ROOT / 'base.fmf'), '-nohome', '-nojoy', '-nomouse',
                '-ip', '127.0.0.1', '-port', '0', '-window', '-width', '640', '-height', '360']
        settings = {'cfg_save_auto': '0', 'sv_public': '0', 'net_enable': '0',
                    'webcore_hud': '0', 'webcore_menu_enabled': '0', 'vfx_zoo_enabled': '0',
                    'sv_progs': 'progs.dat', 'sv_csqc_progname': 'maps/match_music_test.dat',
                    'g_gametype': 'duel', 'maxclients': '8', 'log_name': 'match_music_test',
                    'log_enable': '1', 'musicvolume': '0.25', 'mastervolume': '0.02',
                    'snd_inactive': '0', 'cl_maxfps': '60', 's_device': options.device}
        if options.muffle:
            # The recording shares the volume controls, so it needs usable levels
            # and must keep playing while another window has focus.
            settings.update({'musicvolume': '1', 'mastervolume': '0.1', 'capturedriver': 'raw',
                             'snd_inactive': '1',
                             'capturecodec': 'tga', 'capturesound': '1', 'capturesoundchannels': '2',
                             'capturesoundbits': '16', 'capturerate': '10'})
            args[args.index('640')] = '320'
            args[args.index('360')] = '180'
        for key, value in settings.items():
            args += ['+set', key, value]
        args += ['+map', 'envtest']
        if options.muffle:
            # Gamecode may not start a capture, and one begun before the first
            # frames crashes, so a script waits out the map load.
            SCRIPT.write_text('wait\n' * 240 + 'capture match_music_capture/f\n')
            args += ['+exec', SCRIPT.name]
        with (BUILD / 'stdout.log').open('w') as stream:
            process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream,
                                       stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
            try:
                process.wait(timeout=90)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
        if options.muffle:
            failure = check_muffle()
    finally:
        shutil.rmtree(FIXTURES, ignore_errors=True)
        shutil.rmtree(CAPTURE, ignore_errors=True)
        SCRIPT.unlink(missing_ok=True)
        PROGRAM.unlink(missing_ok=True)
        PROGRAM.with_suffix('.lno').unlink(missing_ok=True)
    output = log.read_text(errors='replace') if log.exists() else ''
    (BUILD / 'runtime.log').write_text(output)
    log.unlink(missing_ok=True)
    for line in output.splitlines():
        if any(word in line for word in ('MATCH_MUSIC', 'Exception', 'SV_Error', "Couldn't load", 'low-pass')):
            print(line)
    if failure:
        print('MATCH_MUSIC_FAIL:', failure)
    finished = 'MATCH_MUSIC_CAPTURED' if options.muffle else 'MATCH_MUSIC_PASS:'
    passed = (finished in output and process.returncode == 0 and not failure
              and not any(word in output for word in (
                  'MATCH_MUSIC_FAIL:', 'QC Exception', 'does not exist')))
    print('PASS' if passed else 'FAIL', '- native match music regression, exit:', process.returncode)
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
