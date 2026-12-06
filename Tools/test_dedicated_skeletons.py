"""Native regression for dedicated skeleton cleanup and safe pool exhaustion."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/arch-crash'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--engine', type=Path, default=ROOT / 'fteqw-world-server.exe')
    parser.add_argument('--label', default='fixed')
    args = parser.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / 'base/src/server'
    source = (source_dir / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/dedicated_skeletons.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='skeleton_test_',
                                     dir=source_dir, delete=False) as stream:
        stream.write(source)
        source_path = Path(stream.name)
    try:
        compiled = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source_path.name,
            '-o', str(ROOT / 'base/maps/dedicated_skeletons_test.dat')],
            cwd=source_dir, capture_output=True, text=True)
        (BUILD / 'skeleton-compile.log').write_text(compiled.stdout + compiled.stderr)
        if compiled.returncode:
            print(compiled.stdout[-4000:] + compiled.stderr)
            return 1
    finally:
        source_path.unlink()
    passed = True
    for capacity in (0, 1):
        name = 'skeleton_{}_{}'.format(args.label, capacity)
        log = ROOT / ('base/' + name + '.log')
        log.unlink(missing_ok=True)
        command = [str(args.engine.resolve()), '-basedir', str(ROOT), '-manifest',
                   str(ROOT / 'base.fmf'), '-nohome', '-ip', '127.0.0.1', '-port', '0']
        settings = {'cfg_save_auto': 0, 'sv_public': 0, 'net_enable': 0, 'bot_enable': 0,
                    'sv_progs': 'maps/dedicated_skeletons_test.dat',
                    'g_gametype': 'singleplayer', 'skeleton_test_capacity': capacity,
                    'log_enable': 1, 'log_name': name}
        for key, value in settings.items():
            command += ['+set', key, str(value)]
        command += ['+map', 'arch_alley.ftew']
        env = os.environ.copy()
        env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
        with (BUILD / (name + '-stdout.log')).open('w') as stream:
            process = subprocess.Popen(command, cwd=ROOT, env=env, stdout=stream,
                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
            try:
                process.wait(timeout=30)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()
        output = log.read_text(errors='replace') if log.exists() else ''
        (BUILD / (name + '.log')).write_text(output)
        ok = process.returncode == 0 and 'DEDICATED_SKELETONS_PASS:' in output
        ok = ok and 'DEDICATED_SKELETONS_FAIL:' not in output
        for line in output.splitlines():
            if 'DEDICATED_SKELETONS_' in line:
                print(line)
        print('{} capacity={} exit={}'.format('PASS' if ok else 'FAIL', capacity, process.returncode))
        passed &= ok
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
