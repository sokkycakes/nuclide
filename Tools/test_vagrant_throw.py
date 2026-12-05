"""Run Vagrant's real throw/animation callbacks in an isolated native server."""
from pathlib import Path
import os
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/vagrant_nata'


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / 'base/src/server'
    source = (source_dir / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/vagrant_throw.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='nata_throw_',
                                     dir=source_dir, delete=False) as handle:
        handle.write(source)
        path = Path(handle.name)
    try:
        result = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', path.name,
                                 '-o', str(ROOT / 'base/maps/vagrant_throw_test.dat')],
                                cwd=source_dir, capture_output=True, text=True)
        (BUILD / 'throw-compile.log').write_text(result.stdout + result.stderr)
        if result.returncode:
            print(result.stdout[-4000:] + result.stderr)
            return 1
    finally:
        path.unlink()
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    args = [str(ROOT / 'fteqw-world-server.exe'), '-basedir', str(ROOT),
            '-manifest', str(ROOT / 'base.fmf'), '-nohome', '-nojoy', '-nosound',
            '-ip', '127.0.0.1', '-port', '0']
    settings = {'cfg_save_auto': '0', 'sv_public': '0', 'net_enable': '0',
                'sv_progs': 'maps/vagrant_throw_test.dat', 'g_gametype': 'singleplayer',
                'maxclients': '8', 'log_name': 'vagrant_throw_test', 'log_enable': '1'}
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'envtest']
    log = ROOT / 'base/vagrant_throw_test.log'
    log.unlink(missing_ok=True)
    with (BUILD / 'throw-stdout.log').open('w') as stream:
        process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream,
                                   stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            process.wait(timeout=25)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    output = log.read_text(errors='replace') if log.exists() else ''
    (BUILD / 'throw-runtime.log').write_text(output)
    for line in output.splitlines():
        if 'VAGRANT_THROW' in line or 'Exception' in line:
            print(line)
    return 0 if process.returncode == 0 and re.search(r'VAGRANT_THROW_DONE \d+ checks 0 failures', output) else 1


if __name__ == '__main__':
    raise SystemExit(main())
