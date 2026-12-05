"""Real wheel input, replicated targets and arena geometry on six FTE clients."""
from pathlib import Path
import json
import os
import re
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'worldsrc/build/parallel-spectator'


def compile_probe(kind):
    source_dir = ROOT / ('base/src/' + kind)
    source = (source_dir / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/parallel_spectator_' + kind + '.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='cycle_', dir=source_dir, delete=False) as handle:
        handle.write(source)
        path = Path(handle.name)
    try:
        compile_source(path, ROOT / ('base/maps/cycle_' + kind + '.dat'))
    finally:
        path.unlink()


def compile_source(source, output):
    result = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source.name, '-o', str(output)],
                            cwd=source.parent, capture_output=True, text=True)
    (OUT / (output.stem + '-compile.log')).write_text(result.stdout + result.stderr)
    if result.returncode:
        raise RuntimeError(result.stdout[-4000:] + result.stderr)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    compile_probe('server')
    compile_probe('client')
    compile_source(ROOT / 'Tools/stiletto/parallel_spectator.qc', ROOT / 'base/progs/parallel_spectator.dat')
    names = ['cycleServer', 'cycleP0', 'cycleP1', 'cycleP2', 'cycleP3', 'cycleFake', 'cycleReal']
    processes, streams = [], []
    env = dict(os.environ, PATH='C:/msys64/mingw64/bin;' + os.environ['PATH'])
    try:
        for n, name in enumerate(names):
            config = ['wait', 'cfg_save_auto 0', 'log_enable 1', 'set ruleset_allow_in 1',
                      'set webcore_menumap ""', 'set webcore_hud 1', 'set webcore_menu_enabled 1',
                      'set cl_webcore_arena_ui 1', 'cl_maxfps 30', 'set cycle_step 0', 'name ' + name]
            if n == 0:
                config.remove('wait')
                config += ['developer 1', 'in 4 g_gametype', 'in 4 sv_progs']
                config += ['maxplayers 8', 'maxspectators 4', 'deathmatch 1', 'sv_public 0',
                           'sv_progs maps/cycle_server.dat', 'sv_csqc_progname maps/cycle_client.dat',
                           'set g_gametype parallel_spectator', 'set g_parallelPlay 1',
                           'set duel_roundLimit 50', 'sv_bigcoords 1', 'map duel_parallel_lab.ftew']
            else:
                config += ['spectator ' + ('1' if name == 'cycleReal' else '0'),
                           'in 1 connect 127.0.0.1:29039']
            config += ['in 85 quit']
            (ROOT / 'base' / (name + '.cfg')).write_text('\n'.join(config) + '\n')
            (ROOT / 'base' / (name + '.log')).unlink(missing_ok=True)
            (ROOT / 'base' / (name + '.png')).unlink(missing_ok=True)
            exe = 'fteqw-world-server.exe' if n == 0 else 'fteqw-world.exe'
            command = [str(ROOT / exe), '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'),
                       '-nohome', '-noupdates', '-nojoy', '-nosound', '+set', 'cfg_save_auto', '0',
                       '+set', 'log_name', name]
            command += ['-port', '29039', '-ip', '127.0.0.1'] if n == 0 else [
                '-window', '-width', '480', '-height', '360', '+set', 'vid_renderer', 'gl']
            command += ['+exec', name + '.cfg']
            stream = (OUT / (name + '.stdout')).open('w')
            streams.append(stream)
            processes.append(subprocess.Popen(command, cwd=ROOT, env=env, stdout=stream,
                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW))
            if n == 0:
                time.sleep(2)
            else:
                time.sleep(1)
        deadline = time.monotonic() + 95
        while any(p.poll() is None for p in processes) and time.monotonic() < deadline:
            time.sleep(.2)
        logs = {}
        for name in names:
            logs[name] = (ROOT / 'base' / (name + '.log')).read_text(errors='replace')
            (OUT / (name + '.log')).write_text(logs[name])
            capture = ROOT / 'base' / (name + '.png')
            if capture.exists():
                (OUT / capture.name).write_bytes(capture.read_bytes())
        checks = {'clean_exit': all(p.returncode == 0 for p in processes),
                  'no_runtime_errors': not any(marker in log for log in logs.values() for marker in
                      ['QC Exception', 'NULL function', 'CSQC_Abort', 'Host_Error', 'CYCLE_SERVER FAIL', 'CYCLE_CLIENT FAIL', 'CYCLE_WHEEL FAIL'])}
        for name in ['cycleFake', 'cycleReal']:
            server = re.findall(r'CYCLE_SERVER PASS name=' + name + r' source=(\w+) target=(\w+) arena=(\d+)', logs['cycleServer'])
            targets = [target for source, target, arena in server if source == 'next']
            reverse = [target for source, target, arena in server if source == 'prev']
            checks[name + '_forward_wrap'] = len(targets) == 5 and len(set(targets[:4])) == 4 and targets[0] == targets[4]
            checks[name + '_reverse_wrap'] = len(reverse) == 5 and reverse[:4] == list(reversed(targets[:4])) and reverse[0] == reverse[4]
            checks[name + '_both_arenas'] = {arena for _, _, arena in server} == {'1', '2'}
            checks[name + '_list'] = any(source == 'list' for source, _, _ in server)
            checks[name + '_replication'] = len(re.findall('CYCLE_CLIENT PASS', logs[name])) == 11 and 'CYCLE_DONE' in logs[name]
        result = dict(ok=all(checks.values()), checks=checks)
        (OUT / 'result.json').write_text(json.dumps(result, indent=2))
        print(json.dumps(result, indent=2))
        return 0 if result['ok'] else 1
    finally:
        for process in processes:
            if process.poll() is None:
                process.kill()
                process.wait()
        for stream in streams:
            stream.close()


if __name__ == '__main__':
    raise SystemExit(main())
