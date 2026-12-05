"""Verify replicated guard visuals from a second native FTE client."""
from pathlib import Path
import json
import os
import socket
import subprocess
import time
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'worldsrc/build/paige_plot_armor'
BUILD.mkdir(parents=True, exist_ok=True)
env = os.environ.copy()
env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
    sock.bind(('127.0.0.1', 0))
    port = sock.getsockname()[1]


def args(name):
    result = [str(ROOT/'fteqw-world.exe'), '-basedir', str(ROOT), '-manifest', str(ROOT/'base.fmf'),
              '-nohome', '-window', '-nojoy', '-nomouse', '-nosound', '-width', '1280', '-height', '720']
    settings = {'cfg_save_auto':'0', 'log_name':'ftew_guard_'+name, 'log_enable':'1',
                'webcore_hud':'0', 'webcore_menu_enabled':'0', 'pm_thirdPerson':'0',
                'r_showViewModels':'1', 'cg_guardFX':'1', 'cg_guardFX_debug':'1', 'cl_idlefps':'60',
                'sv_public':'0', 'sv_cheats':'1', 'maxclients':'4', 'g_gametype':'singleplayer',
                'vfx_zoo_enabled':'0', 'sv_progs':'maps/guard_fx_test_server.dat',
                'sv_csqc_progname':'maps/guard_fx_test_client.dat', 'name':'GuardTest_'+name}
    if name == 'observer':
        settings['spectator'] = '1'
    for key, value in settings.items():
        result += ['+set', key, value]
    return result


host_cfg = ['wait', 'in 10 cmd setpos 0 -448 48', 'in 10 setang "0 90 0"',
            'in 40 +hero_guard', 'in 44 +moveleft', 'in 44.2 -moveleft',
            'in 50 -hero_guard', 'in 62 quit']
(ROOT/'base/ftew_guard_host.cfg').write_text('\n'.join(host_cfg)+'\n')
host_log = ROOT/'base/ftew_guard_host.log'
observer_log = ROOT/'base/ftew_guard_observer.log'
for path in (host_log, observer_log):
    path.unlink(missing_ok=True)
names = ['remote_off', 'remote_on', 'remote_moving', 'remote_released']
for name in names:
    (ROOT/'base'/('ftew_guard_'+name+'.png')).unlink(missing_ok=True)

processes = []
outputs = []
failure = None
started = time.monotonic()
try:
    outputs.append((BUILD/'host_stdout.log').open('w'))
    host = subprocess.Popen(args('host') + ['-ip', '127.0.0.1', '-port', str(port),
                            '+map', 'vfx_zoo.ftew', '+exec', 'ftew_guard_host.cfg'],
                            cwd=ROOT, env=env, stdout=outputs[-1], stderr=subprocess.STDOUT,
                            creationflags=subprocess.CREATE_NO_WINDOW)
    processes.append(host)
    # Wait for an actual playable host before connecting the observer.
    while time.monotonic()-started < 20:
        if host_log.exists() and 'CSQC_WorldLoaded' in host_log.read_text(errors='replace'):
            break
        if host.poll() is not None:
            raise RuntimeError('Host exited before loading')
        time.sleep(0.2)
    else:
        raise RuntimeError('Host did not load')
    elapsed = time.monotonic()-started
    observer_cfg = ['wait', 'con_notifytime 0', 'show_fps 0', 'in 18 cmd setpos 0 -650 48',
                    'in 18 setang "0 90 0"', 'in 18 set pm_thirdPerson 0']
    for when, name in zip((34, 43, 47, 53), names):
        observer_cfg.append('in %.2f screenshot ftew_guard_%s.png' % (when-elapsed, name))
    observer_cfg += ['in %.2f echo GUARD_REMOTE_TEST_DONE' % (54-elapsed),
                     'in %.2f quit' % (55-elapsed)]
    (ROOT/'base/ftew_guard_observer.cfg').write_text('\n'.join(observer_cfg)+'\n')
    outputs.append((BUILD/'observer_stdout.log').open('w'))
    observer = subprocess.Popen(args('observer') + ['+connect', '127.0.0.1:'+str(port),
                                '+exec', 'ftew_guard_observer.cfg'],
                                cwd=ROOT, env=env, stdout=outputs[-1], stderr=subprocess.STDOUT,
                                creationflags=subprocess.CREATE_NO_WINDOW)
    processes.append(observer)
    observer.wait(timeout=65)
    host.wait(timeout=20)
except (RuntimeError, subprocess.TimeoutExpired) as error:
    failure = type(error).__name__
finally:
    for process in processes:
        if process.poll() is None:
            process.kill()
            process.wait()
    for output in outputs:
        output.close()

log = observer_log.read_text(errors='replace') if observer_log.exists() else ''
(BUILD/'remote_runtime.log').write_text(log)
counts = {}
for name in names:
    path = ROOT/'base'/('ftew_guard_'+name+'.png')
    if path.exists():
        with Image.open(path) as im:
            im.save(BUILD/(name+'.png'))
            counts[name] = sum(1 for r,g,b in im.convert('RGB').crop((150,60,1130,650)).getdata()
                               if g>100 and g>r*1.3 and g>b*1.12)
passed = (failure is None and all(p.returncode == 0 for p in processes) and len(counts)==4
          and 'GUARD_REMOTE_TEST_DONE' in log
          and 'GUARD_FX: ent=1 active=1' in log and 'GUARD_FX: ent=1 active=0' in log
          and counts['remote_on'] > counts['remote_off']+100
          and counts['remote_moving'] > counts['remote_off']+100
          and counts['remote_released'] < counts['remote_on']-100)
result = {'ok':passed, 'green_pixels':counts, 'exit_codes':[p.returncode for p in processes], 'failure':failure}
(BUILD/'remote_result.json').write_text(json.dumps(result, indent=2))
print(json.dumps(result))
raise SystemExit(0 if passed else 1)
