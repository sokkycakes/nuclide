"""Exercise MHP3 attacks in an isolated native FTE server VM."""
from pathlib import Path
import argparse
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/mhp3_attacks'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--client', action='store_true', help='Check first-person motion in the native client VM')
    parser.add_argument('--preview', action='store_true', help='Also capture a first-person pose sheet (implies --client)')
    parser.add_argument('--pose-preview', action='store_true', help='Capture third-person transition poses (implies --client)')
    options = parser.parse_args()
    client = options.client or options.preview or options.pose_preview
    test = 'mhp3_viewmodel' if client else 'mhp3_attacks'
    marker = 'MHP3_VIEWMODEL' if client else 'MHP3_ATTACKS'
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / ('base/src/client' if client else 'base/src/server')
    source = (source_dir / 'progs.src').read_text()
    source = source.replace('#endlist', '../../../Tools/tests/' + test + '.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='mhp3_test_',
                                     dir=source_dir, delete=False) as handle:
        handle.write(source)
        source_path = Path(handle.name)
    try:
        compiled = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source_path.name,
                                   '-o', str(ROOT / ('base/maps/' + test + '_test.dat'))],
                                  cwd=source_dir, capture_output=True, text=True)
        (BUILD / (test + '_compile.log')).write_text(compiled.stdout + compiled.stderr)
        if compiled.returncode or 'error ' in (compiled.stdout + compiled.stderr).lower():
            print(compiled.stdout[-5000:] + compiled.stderr)
            return 1
    finally:
        source_path.unlink()

    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    args = [str(ROOT / ('fteqw64.exe' if client else 'fteqw-world-server.exe')), '-basedir', str(ROOT),
            '-manifest', str(ROOT / 'base.fmf'), '-nohome', '-nojoy', '-nosound',
            '-ip', '127.0.0.1', '-port', '0']
    settings = {'cfg_save_auto': '0', 'sv_public': '0', 'net_enable': '0',
                'webcore_hud': '0', 'webcore_menu_enabled': '0', 'vfx_zoo_enabled': '0',
                'sv_progs': 'progs.dat' if client else 'maps/mhp3_attacks_test.dat', 'g_gametype': 'singleplayer',
                'maxclients': '8', 'log_name': test + '_test', 'log_enable': '1'}
    if client:
        args += ['-window', '-width', '1280' if options.preview or options.pose_preview else '640', '-height', '800' if options.pose_preview else '640' if options.preview else '360']
        settings['sv_csqc_progname'] = 'maps/mhp3_viewmodel_test.dat'
        settings['mhp3_viewmodel_preview'] = '1' if options.preview else '0'
        settings['mhp3_pose_preview'] = '1' if options.pose_preview else '0'
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'envtest']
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
        if any(word in line for word in (marker, 'NULL function', 'uncleanly', 'Exception', 'SV_Error')):
            print(line)
    passed = (marker + '_PASS:' in output and process.returncode == 0
              and not any(word in output for word in (marker + '_FAIL:', 'NULL function', 'uncleanly removed', 'QC Exception')))
    print('PASS' if passed else 'FAIL', '- native ' + test + ' regression, exit:', process.returncode)
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
