"""Exercise projectile collision bounds in the native server VM without touching a live game."""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/projectile_collision'


def main():
    test = 'projectile_collision'
    marker = 'PROJECTILE_COLLISION'
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / 'base/src/server'
    source = (source_dir / 'progs.src').read_text()
    source = source.replace('#endlist', '../../../Tools/tests/' + test + '.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='arch_combat_',
                                     dir=source_dir, delete=False) as handle:
        handle.write(source)
        source_path = Path(handle.name)
    try:
        compiled = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source_path.name,
                                   '-o', str(ROOT / ('base/maps/' + test + '_test.dat'))],
                                  cwd=source_dir, capture_output=True, text=True)
        (BUILD / (test + '_compile.log')).write_text(compiled.stdout + compiled.stderr)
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
                'sv_progs': 'maps/projectile_collision_test.dat', 'g_gametype': 'singleplayer',
                'maxclients': '8', 'log_name': test + '_test', 'log_enable': '1'}
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'arch_alley.ftew']
    log = ROOT / ('base/' + test + '_test.log')
    log.unlink(missing_ok=True)
    with (BUILD / (test + '_stdout.log')).open('w') as stream:
        process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream,
                                   stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            process.wait(timeout=25)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    output = log.read_text(errors='replace') if log.exists() else ''
    (BUILD / (test + '_runtime.log')).write_text(output)
    for line in output.splitlines():
        if any(word in line for word in ('PROJECTILE_COLLISION', 'NULL function', 'uncleanly', 'Exception', 'SV_Error')):
            print(line)
    passed = ('PROJECTILE_COLLISION_PASS:' in output and process.returncode == 0
              and not any(word in output for word in (marker + '_FAIL:', 'NULL function', 'uncleanly removed', 'QC Exception')))
    print('PASS' if passed else 'FAIL', '- native ' + test + ' regression, exit:', process.returncode)
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())

