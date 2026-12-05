"""Check Duel warmup music using the native client VM and audio mixer."""
from pathlib import Path
import os
import subprocess
import tempfile
import argparse

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/duel_music'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', default='', help='Audio device override; default uses normal engine output')
    parser.add_argument('--engine', default='fteqw64.exe')
    options = parser.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / 'base/src/client'
    source = (source_dir / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/duel_music_client.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='duel_music_',
                                     dir=source_dir, delete=False) as handle:
        handle.write(source)
        source_path = Path(handle.name)
    try:
        compiled = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source_path.name,
                                   '-o', str(ROOT / 'base/maps/duel_music_test.dat')],
                                  cwd=source_dir, capture_output=True, text=True)
        (BUILD / 'compile.log').write_text(compiled.stdout + compiled.stderr)
        if compiled.returncode:
            print(compiled.stdout[-5000:] + compiled.stderr)
            return 1
    finally:
        source_path.unlink()

    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    args = [str(ROOT / options.engine), '-basedir', str(ROOT), '-manifest',
            str(ROOT / 'base.fmf'), '-nohome', '-nojoy', '-nomouse',
            '-ip', '127.0.0.1', '-port', '0', '-window', '-width', '640', '-height', '360']
    settings = {'cfg_save_auto': '0', 'sv_public': '0', 'net_enable': '0',
                'webcore_hud': '0', 'webcore_menu_enabled': '0', 'vfx_zoo_enabled': '0',
                'sv_progs': 'progs.dat', 'sv_csqc_progname': 'maps/duel_music_test.dat',
                'g_gametype': 'duel', 'maxclients': '8', 'log_name': 'duel_music_test',
                'log_enable': '1', 'musicvolume': '0.25', 'mastervolume': '0.02',
                'snd_inactive': '0', 'cl_maxfps': '60', 's_device': options.device,
                'duel_music_test_levels': '1' if options.device.lower() == 'waveout' else '0'}
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'envtest']
    log = ROOT / 'base/duel_music_test.log'
    log.unlink(missing_ok=True)
    with (BUILD / 'stdout.log').open('w') as stream:
        process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream,
                                   stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            process.wait(timeout=45)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    output = log.read_text(errors='replace') if log.exists() else ''
    (BUILD / 'runtime.log').write_text(output)
    for line in output.splitlines():
        if any(word in line for word in ('DUEL_MUSIC', 'Exception', 'SV_Error', 'Couldn\'t load')):
            print(line)
    passed = ('DUEL_MUSIC_PASS:' in output and process.returncode == 0
              and not any(word in output for word in (
                  'DUEL_MUSIC_FAIL:', 'QC Exception', 'SFX sample "music/mgpo_warmuploop.ogg" does not exist')))
    print('PASS' if passed else 'FAIL', '- native Duel music regression, exit:', process.returncode)
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
