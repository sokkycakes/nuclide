"""Live server + real client: Juliet charges, banks it with the ability, then Quick Reloads."""
from pathlib import Path
import os
import re
import socket
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'worldsrc/build/juliet-tool-live'
OUT.mkdir(parents=True, exist_ok=True)
directory = ROOT / 'base/src/server'
source = (directory / 'progs.src').read_text().replace(
    '#endlist', '../../../Tools/tests/juliet_tool_live_server.qc\n#endlist')
with tempfile.NamedTemporaryFile(mode='w', suffix='.src', dir=directory, delete=False) as f:
    f.write(source)
    path = Path(f.name)
try:
    p = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', path.name, '-o',
                        str(ROOT / 'base/maps/jt_live_server.dat')], cwd=directory, capture_output=True, text=True)
    (OUT / 'server-compile.log').write_text(p.stdout + p.stderr)
    if p.returncode:
        raise RuntimeError((p.stdout + p.stderr)[-2500:])
finally:
    path.unlink()
with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
    s.bind(('127.0.0.1', 0))
    port = s.getsockname()[1]
env = dict(os.environ, PATH='C:/msys64/mingw64/bin;' + os.environ['PATH'])
processes = []
streams = []
names = ['toolServer', 'toolOwner']
try:
    for i, name in enumerate(names):
        cfg = ['cfg_save_auto 0', 'set ruleset_allow_in 1', 'set webcore_menumap ""',
               'set webcore_hud 0', 'set webcore_menu_enabled 0', 'set cl_webcore_arena_ui 0',
               'set vfx_zoo_enabled 0', 'cl_maxfps 60', 'cl_idlefps 60', 'name ' + name,
               'con_notifytime 0', 'in 30 quit']
        if i == 0:
            cfg += ['maxplayers 4', 'deathmatch 0', 'sv_public 0', 'sv_progs maps/jt_live_server.dat',
                    'set g_gametype singleplayer', 'set g_parallelPlay 0', 'sv_bigcoords 1', 'map duel_alley.ftew']
        else:
            cfg += ['spectator 0', 'in 1 connect 127.0.0.1:' + str(port)]
        (ROOT / 'base' / (name + '.cfg')).write_text('\n'.join(cfg) + '\n')
        (ROOT / 'base' / (name + '.log')).unlink(missing_ok=True)
        args = [str(ROOT / ('fteqw-world-server.exe' if i == 0 else 'fteqw64.exe')),
                '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'), '-nohome', '-noupdates',
                '-nojoy', '-nosound', '+set', 'cfg_save_auto', '0', '+set', 'log_enable', '1', '+set', 'log_name', name]
        args += ['-ip', '127.0.0.1', '-port', str(port)] if i == 0 else ['-window', '-width', '640', '-height', '480']
        args += ['+exec', name + '.cfg']
        stream = (OUT / (name + '.stdout')).open('w')
        streams.append(stream)
        processes.append(subprocess.Popen(args, cwd=ROOT, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                          creationflags=subprocess.CREATE_NO_WINDOW))
        time.sleep(2)
    processes[0].wait(timeout=40)
    log = (ROOT / 'base/toolServer.log').read_text(errors='replace')
    (OUT / 'server.log').write_text(log)
    for line in log.splitlines():
        if 'JT_' in line or 'Error' in line or 'Exception' in line:
            print(line)
    def state(label):
        m = re.search(r'JT_STATE ' + label + r' .*charging=(\d+) level=(\S+) stored=(\S+)', log)
        return (int(m.group(1)), float(m.group(2)), float(m.group(3))) if m else None
    charged, banked, reloaded = state('charged'), state('banked'), state('reloaded')
    ok = bool(charged and banked and reloaded and charged[0] == 1 and charged[1] >= 0.25
              and banked == (0, 0.0, banked[2]) and abs(banked[2] - charged[1]) < 0.05
              and reloaded[0] == 1 and reloaded[1] >= banked[2] and reloaded[2] == 0)
    print('PASS' if ok else 'FAIL', '- live Juliet bank + Quick Reload through the real client input path')
    raise SystemExit(0 if ok else 1)
finally:
    for proc in processes:
        if proc.poll() is None:
            proc.kill()
            proc.wait()
    for stream in streams:
        stream.close()
