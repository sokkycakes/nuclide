"""Exercise weapon selection in the native server VM without touching a live game."""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/weapon_selection'


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / 'base/src/server'
    source = (source_dir / 'progs.src').read_text()
    source = source.replace('#endlist', '../../../Tools/tests/weapon_selection.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='selection_test_',
                                     dir=source_dir, delete=False) as handle:
        handle.write(source)
        source_path = Path(handle.name)
    try:
        compiled = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source_path.name,
                                   '-o', str(ROOT / 'base/maps/weapon_selection_test.dat')],
                                  cwd=source_dir, capture_output=True, text=True)
        (BUILD / 'compile.log').write_text(compiled.stdout + compiled.stderr)
        if compiled.returncode:
            print(compiled.stdout[-5000:] + compiled.stderr)
            return 1
    finally:
        source_path.unlink()

    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    args = [str(ROOT / 'fteqw-world-server.exe'), '-basedir', str(ROOT),
            '-manifest', str(ROOT / 'base.fmf'), '-nohome', '-nojoy', '-nosound',
            '-ip', '127.0.0.1', '-port', '0']
    settings = {'cfg_save_auto': '0', 'sv_public': '0', 'net_enable': '0',
                'webcore_hud': '0', 'webcore_menu_enabled': '0', 'vfx_zoo_enabled': '0',
                'sv_progs': 'maps/weapon_selection_test.dat', 'g_gametype': 'singleplayer',
                'maxclients': '8', 'log_name': 'weapon_selection_test', 'log_enable': '1'}
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'envtest']
    log = ROOT / 'base/weapon_selection_test.log'
    log.unlink(missing_ok=True)
    with (BUILD / 'stdout.log').open('w') as stream:
        process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream,
                                   stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            process.wait(timeout=25)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    output = log.read_text(errors='replace') if log.exists() else ''
    (BUILD / 'runtime.log').write_text(output)
    for line in output.splitlines():
        if any(word in line for word in ('WEAPON_SELECTION', 'NULL function', 'uncleanly', 'Exception', 'SV_Error')):
            print(line)
    passed = ('WEAPON_SELECTION_PASS:' in output and process.returncode == 0
              and not any(word in output for word in ('WEAPON_SELECTION_FAIL:', 'NULL function', 'uncleanly removed', 'QC Exception')))
    print('PASS' if passed else 'FAIL', '- native weapon selection regression, exit:', process.returncode)
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
