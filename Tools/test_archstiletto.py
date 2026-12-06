"""Run production Archstiletto rules with five real local FTE clients."""
from pathlib import Path
import os
import subprocess
import sys
import time
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/archstiletto/ftew-alley'


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    compiled = subprocess.run(
        [str(ROOT / 'fteqcc.exe'), '-srcfile', 'archstiletto_probe.qc',
         '-o', str(ROOT / 'base/progs/archstiletto_probe.dat')],
        cwd=ROOT / 'Tools/tests', capture_output=True, text=True)
    (BUILD / 'compile.log').write_text(compiled.stdout + compiled.stderr)
    if compiled.returncode:
        print(compiled.stdout + compiled.stderr)
        return 1
    hull_checks = '--check-hulls' in sys.argv
    client_program = 'csprogs.dat'
    if hull_checks:
        source_dir = ROOT / 'base/src/client'
        source = (source_dir / 'progs.src').read_text().replace('#endlist', '../../../Tools/tests/archstiletto_hull_client.qc\n#endlist')
        with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='arch_hull_', dir=source_dir, delete=False) as f:
            f.write(source)
            path = Path(f.name)
        client_program = 'maps/arch_hull_client.dat'
        try:
            result = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', path.name,
                                     '-o', str(ROOT / 'base' / client_program)],
                                    cwd=source_dir, capture_output=True, text=True)
            (BUILD / 'hull_client_compile.log').write_text(result.stdout + result.stderr)
            if result.returncode:
                print(result.stdout[-5000:] + result.stderr)
                return 1
        finally:
            path.unlink()
    common = ('cfg_save_auto 0\nlog_enable 1\nsv_public 0\n'
              'set webcore_menu_enabled 0\nset webcore_menumap ""\n'
              'set cl_webcore_arena_ui 1\nset ruleset_allow_in 1\n')
    configs = [common + (
        'developer 1\nmaxplayers 8\ndeathmatch 1\n'
        f'set sv_progs maps/ftew_framework.dat\nset sv_csqc_progname {client_program}\n'
        'set g_gametype archstiletto_probe\nset g_parallelPlay 0\n'
        'set arena_countdownTime 0.3\nset arena_roundTime 120\n'
        'set arena_roundEndTime 0.3\nset arena_matchEndTime 0.8\n'
        'set sv_friendlyFire 0\n'
        'sv_bigcoords 1\nmap arch_alley.ftew\nin 90 quit\n')]
    for i in range(5):
        configs.append('wait\n' + common + (
            'set webcore_hud 1\nset native_hud 0\nname ArchPl%d\nspectator 0\n'
            'in %d connect 127.0.0.1:28996\nin 88 quit\n' % (i, 12 if i == 4 else 1)))
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    processes, streams = [], []
    try:
        for i, config in enumerate(configs):
            name = 'arch_probe_server' if i == 0 else 'arch_probe_client%d' % i
            (ROOT / 'base' / (name + '.cfg')).write_text(config)
            (ROOT / 'base' / (name + '.log')).unlink(missing_ok=True)
            exe = 'fteqw-world-server.exe' if i == 0 else 'fteqw64.exe'
            args = [str(ROOT / exe), '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'),
                    '-nohome', '-nojoy', '-nosound', '-noupdates', '+set', 'cfg_save_auto', '0',
                    '+set', 'log_name', name]
            if i == 0:
                args += ['-port', '28996', '-ip', '127.0.0.1']
            else:
                args += ['-window', '-width', '640', '-height', '480', '+set', 'vid_renderer', 'gl']
            args += ['+exec', name + '.cfg']
            stream = (BUILD / (name + '.stdout')).open('w')
            streams.append(stream)
            processes.append(subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream,
                                              stderr=subprocess.STDOUT,
                                              creationflags=subprocess.CREATE_NO_WINDOW))
            if i == 0:
                time.sleep(2)
        for process in processes:
            process.wait(timeout=100)
    finally:
        for process in processes:
            if process.poll() is None:
                process.kill()
                process.wait()
        for stream in streams:
            stream.close()
    passed = all(p.returncode == 0 for p in processes)
    fatal = ('ARCH_HULL_FAIL', 'ARCH_CHECK FAIL', 'QC Exception', 'CSQC_Abort', 'NULL function', 'Host_Error', 'Arena invariant')
    for i in range(6):
        name = 'arch_probe_server' if i == 0 else 'arch_probe_client%d' % i
        path = ROOT / 'base' / (name + '.log')
        log = path.read_text(errors='replace') if path.exists() else ''
        (BUILD / (name + '.log')).write_text(log)
        passed = passed and not any(marker in log for marker in fatal)
        if hull_checks and i > 0:
            passed = passed and 'ARCH_HULL_RESTORED:' in log
        expected_checks = 53
        passed = passed and (('ARCH_PROBE_DONE %d assertions' % expected_checks) in log if i == 0 else 'ARCH_CLIENT_DONE' in log)
        for line in log.splitlines():
            if 'ARCH_HULL_' in line or 'ARCH_CHECK' in line or 'ARCH_PROBE_DONE' in line or any(marker in line for marker in fatal):
                print(name + ': ' + line)
    print('PASS' if passed else 'FAIL', [p.returncode for p in processes])
    return 0 if passed else 1


if __name__ == '__main__':
    sys.exit(main())
