"""Check grapple lifecycle and render its real networked hook/continuous rope in native FTE."""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/collier-grapple'


def compile_fixture(side, fixture):
    folder = ROOT / ('base/src/' + side)
    source = (folder / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/' + fixture + '.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='grapple_', dir=folder, delete=False) as f:
        f.write(source)
        path = Path(f.name)
    try:
        compiled = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', path.name,
            '-o', str(ROOT / ('base/maps/' + fixture + '.dat'))], cwd=folder, capture_output=True, text=True)
        (BUILD / (side + '-test-compile.log')).write_text(compiled.stdout + compiled.stderr)
        if compiled.returncode:
            raise RuntimeError(compiled.stdout[-6000:] + compiled.stderr)
    finally:
        path.unlink()


def run(preview):
    name = 'collier_grapple_preview' if preview else 'collier_grapple_test'
    log = ROOT / ('base/' + name + '.log')
    log.unlink(missing_ok=True)
    args = [str(ROOT / ('fteqw64.exe' if preview else 'fteqw-world-server.exe')),
        '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'), '-nohome', '-nojoy',
        '-nomouse', '-nosound', '-ip', '127.0.0.1', '-port', '0']
    settings = {'cfg_save_auto':'0', 'sv_public':'0', 'net_enable':'0', 'webcore_hud':'0',
        'webcore_menu_enabled':'0', 'vfx_zoo_enabled':'0', 'g_gametype':'singleplayer',
        'sv_progs':'maps/collier_grapple.dat', 'sv_csqc_progname':'maps/collier_grapple_preview.dat',
        'log_name':name, 'log_enable':'1', 'con_notifytime':'0', 'show_fps':'0',
        'grapple_visual_preview':'1' if preview else '0', 'grapple_preview_phase':'1', 'sv_playerslots':'8'}
    if preview:
        args += ['-window', '-width', '1280', '-height', '720']
        for filename in ['collier_grapple_preview.png', 'collier_grapple_firstperson.png', 'collier_grapple_flying.png']:
            (ROOT / 'base' / filename).unlink(missing_ok=True)
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'envtest']
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    startup = subprocess.STARTUPINFO()
    startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = 0
    with (BUILD / (name + '-stdout.log')).open('w') as stream:
        process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT,
            creationflags=subprocess.CREATE_NO_WINDOW, startupinfo=startup)
        try:
            process.wait(timeout=45)
        except subprocess.TimeoutExpired:
            process.kill(); process.wait()
            raise
    output = log.read_text(errors='replace') if log.exists() else ''
    (BUILD / (name + '-runtime.log')).write_text(output)
    print('\n'.join(line for line in output.splitlines() if 'GRAPPLE_' in line or 'Exception' in line))
    assert process.returncode == 0 and 'GRAPPLE_DONE' in output and '0 failures' in output, output[-4000:]
    assert 'GRAPPLE_CHECK FAIL' not in output, output[-4000:]
    assert 'QC Exception' not in output and 'CSQC_Abort' not in output, output[-4000:]
    if preview:
        assert 'GRAPPLE_PREVIEW_PASS' in output, output[-4000:]
        for filename in ['collier_grapple_preview.png', 'collier_grapple_firstperson.png', 'collier_grapple_flying.png']:
            assert (ROOT / 'base' / filename).is_file()


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    compile_fixture('server', 'collier_grapple')
    compile_fixture('client', 'collier_grapple_preview')
    run(False)
    run(True)


if __name__ == '__main__':
    main()
