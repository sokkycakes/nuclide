"""Run production Freeze Tag rules with five real local FTE clients."""
from pathlib import Path
import os
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/freezetag' / (('alley' if '--alley' in sys.argv else 'native-world')
        + ('-default-client' if '--default-client' in sys.argv else ''))


def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    compiled = subprocess.run(
        [str(ROOT / 'fteqcc.exe'), '-srcfile', 'freezetag_probe.qc',
         '-o', str(ROOT / 'base/progs/freezetag_probe.dat')],
        cwd=ROOT / 'Tools/tests', capture_output=True, text=True)
    (BUILD / 'compile.log').write_text(compiled.stdout + compiled.stderr)
    if compiled.returncode:
        print(compiled.stdout + compiled.stderr)
        return 1
    common = ('cfg_save_auto 0\nlog_enable 1\nsv_public 0\n'
              'set webcore_menu_enabled 0\nset webcore_menumap ""\n'
              'set cl_webcore_arena_ui 1\nset ruleset_allow_in 1\n')
    configs = [common + (
        'developer 1\nmaxplayers 8\ndeathmatch 1\n'
        'set sv_progs maps/ftew_framework.dat\nset sv_csqc_progname maps/ftew_client.dat\n'
        'set g_gametype freezetag_probe\nset g_parallelPlay 0\n'
        'set arena_countdownTime 0.3\nset arena_roundTime 120\n'
        'set arena_roundEndTime 0.3\nset arena_matchEndTime 0.8\n'
        'set freezetag_roundLimit 2\nset freezetag_thawTime 0.8\n'
        'set freezetag_reaperTime 10\nset sv_friendlyFire 0\n'
        'sv_bigcoords 1\nmap duel_parallel_lab.ftew\nin 55 quit\n')]
    if '--alley' in sys.argv:
        configs[0] = configs[0].replace('sv_bigcoords 1', 'set ft_test_alley 1\nsv_bigcoords 1').replace('duel_parallel_lab.ftew', 'ft_alley')
    if '--default-client' in sys.argv:
        # Normal launches use this filename even when the server uses the
        # ftew framework alias. Exercise it explicitly to catch stale deploys.
        configs[0] = configs[0].replace('sv_csqc_progname maps/ftew_client.dat', 'sv_csqc_progname csprogs.dat')
    for i in range(5):
        configs.append('wait\n' + common + (
            'set webcore_hud 1\nset native_hud 0\nname Freeze%d\nspectator 0\n'
            'in 1 connect 127.0.0.1:28997\nin 53 quit\n' % i))
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    processes, streams = [], []
    try:
        for i, config in enumerate(configs):
            name = 'ft_probe_server' if i == 0 else 'ft_probe_client%d' % i
            (ROOT / 'base' / (name + '.cfg')).write_text(config)
            (ROOT / 'base' / (name + '.log')).unlink(missing_ok=True)
            exe = 'fteqw-world-server.exe' if i == 0 else 'fteqw64.exe'
            args = [str(ROOT / exe), '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'),
                    '-nohome', '-nojoy', '-nosound', '-noupdates', '+set', 'cfg_save_auto', '0',
                    '+set', 'log_name', name]
            if i == 0:
                args += ['-port', '28997', '-ip', '127.0.0.1']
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
            process.wait(timeout=65)
    finally:
        for process in processes:
            if process.poll() is None:
                process.kill()
                process.wait()
        for stream in streams:
            stream.close()
    passed = all(p.returncode == 0 for p in processes)
    fatal = ('FT_CHECK FAIL', 'QC Exception', 'CSQC_Abort', 'NULL function', 'Host_Error', 'Arena invariant')
    for i in range(6):
        name = 'ft_probe_server' if i == 0 else 'ft_probe_client%d' % i
        path = ROOT / 'base' / (name + '.log')
        log = path.read_text(errors='replace') if path.exists() else ''
        (BUILD / (name + '.log')).write_text(log)
        passed = passed and not any(marker in log for marker in fatal)
        expected_checks = 49 if '--alley' in sys.argv else 39
        passed = passed and (('FT_PROBE_DONE %d assertions' % expected_checks) in log if i == 0 else 'FT_CLIENT_DONE' in log)
        for line in log.splitlines():
            if 'FT_CHECK' in line or 'FT_PROBE_DONE' in line or any(marker in line for marker in fatal):
                print(name + ': ' + line)
    print('PASS' if passed else 'FAIL', [p.returncode for p in processes])
    return 0 if passed else 1


if __name__ == '__main__':
    sys.exit(main())
