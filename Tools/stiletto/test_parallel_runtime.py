"""Four real clients, two runtime FTEW instances, production Duel logic."""
from pathlib import Path
import os
import subprocess
import time
import json
import sys
ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'worldsrc/build/parallel'

def main():
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    processes, streams = [], []
    common = 'cfg_save_auto 0\nlog_enable 1\nsv_public 0\nset webcore_hud 0\nset webcore_menu_enabled 0\nset ruleset_allow_in 1\n'
    configs = [common + 'developer 1\nmaxplayers 8\ndeathmatch 1\nset sv_progs maps/parallel_framework.dat\nset sv_csqc_progname maps/parallel_client.dat\nset g_gametype parallel_probe\nset duel_roundLimit 50\nset g_parallelPlay 1\nsv_bigcoords 1\nmap duel_parallel_lab.ftew\nin 3 g_gametype\nin 3 sv_progs\nin 3 sv_csqc_progname\nin 3 status\nin 100 quit\n']
    if "--off" in sys.argv:
        configs[0] = configs[0].replace("set g_parallelPlay 1", "set g_parallelPlay 0\nset parallel_probe_off 1")
    for n in range(4):
        configs.append('wait\n' + common + 'cl_webcore_arena_ui 0\nname Parallel%d\nspectator 0\nin 1 connect 127.0.0.1:28993\nin 88 screenshot parallel_%d.png\nin 90 echo PARALLEL_CLIENT_RESPONSIVE\nin 96 quit\n' % (n,n))
    if '--off' in sys.argv:
        configs = [c.replace('in 100 quit', 'in 35 quit').replace('in 88 screenshot', 'in 27 screenshot')
                   .replace('in 90 echo', 'in 29 echo').replace('in 96 quit', 'in 33 quit') for c in configs]
    configs = [c + 'set webcore_menumap ""\n' for c in configs]
    # The normal HUD is essential: its shader callback exposed a cross-progs
    # corruption that a responsive renderer with the HUD disabled could miss.
    if '--no-ui' not in sys.argv:
        configs = [c.replace('webcore_hud 0', 'webcore_hud 1').replace('webcore_menu_enabled 0', 'webcore_menu_enabled 1')
                   .replace('cl_webcore_arena_ui 0', 'cl_webcore_arena_ui 1') for c in configs]
    if '--weapon-probe' in sys.argv:
        configs[0] = configs[0].replace('maps/parallel_client.dat', 'maps/parallel_weapon_client.dat')
    if '--audio' in sys.argv:
        configs[0] = configs[0].replace('maps/parallel_client.dat', 'maps/countdown_audio_client.dat')
        configs = [configs[0]] + [c + 'volume 1\nmastervolume 0.02\nmusicvolume 0\nbgmvolume 0\nsnd_inactive 1\ns_show 2\ncl_maxfps 30\n' for c in configs[1:]]
    try:
        for n, config in enumerate(configs):
            name = 'parallel_server' if n == 0 else 'parallel_client%d' % n
            (ROOT/'base'/(name+'.cfg')).write_text(config)
            log=ROOT/'base'/(name+'.log')
            if log.exists(): log.unlink()
            exe='fteqw-world-server.exe' if n == 0 else 'fteqw-world.exe'
            command=[str(ROOT/exe),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-nojoy','-nosound','-noupdates','+set','cfg_save_auto','0','+set','log_name',name]
            if n == 0: command+=['-port','28993','-ip','127.0.0.1']
            else:
                if '--audio' in sys.argv:
                    command.remove('-nosound')
                command+=['-window','-width','640','-height','480','+set','vid_renderer','gl']
                (ROOT/'base'/('parallel_%d.png' % (n-1))).unlink(missing_ok=True)
            command+=['+exec',name+'.cfg']
            stream=(BUILD/(name+'.stdout')).open('w');streams.append(stream)
            processes.append(subprocess.Popen(command,cwd=ROOT,env=env,stdout=stream,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW))
            if n == 0: time.sleep(2)
        for process in processes: process.wait(timeout=115)
    finally:
        for process in processes:
            if process.poll() is None: process.kill()
        for stream in streams: stream.close()
    log=(ROOT/'base/parallel_server.log').read_text(errors='replace')
    (BUILD/('server-off.log' if "--off" in sys.argv else 'server-on.log')).write_text(log)
    for line in log.splitlines():
        if any(word in line for word in ['PARALLEL_', 'Parallel Play', 'Arena invariant', 'error', 'Error', 'Host_Error']): print(line)
    passed='PARALLEL_PROBE_DONE' in log and 'PARALLEL_CHECK FAIL' not in log and 'Arena invariant' not in log and all(p.returncode==0 for p in processes)
    fatal = ('QC Exception', 'CSQC_Abort', 'NULL function', 'Host_Error', 'Host_EndGame: csqc error')
    passed = passed and not any(marker in log for marker in fatal)
    for n in range(4):
        clientlog=(ROOT/'base'/('parallel_client%d.log' % (n+1))).read_text(errors='replace')
        (BUILD / ('client-%s-%d.log' % ('off' if '--off' in sys.argv else 'on', n))).write_text(clientlog)
        capture=ROOT/'base'/('parallel_%d.png' % n)
        passed = passed and 'PARALLEL_CLIENT_RESPONSIVE' in clientlog and capture.exists()
        errors = [line for line in clientlog.splitlines() if any(marker in line for marker in fatal)]
        if errors:
            print('CLIENT %d: %d errors; %s' % (n, len(errors), errors[0]))
            passed = False
        if '--audio' in sys.argv:
            import re
            expected = ['countdown.ogg', 'countdown-end.ogg']
            if '--off' not in sys.argv:
                expected += ['countdown-mini.ogg', 'countdown-end-mini.ogg']
            for sample in expected:
                received = 'COUNTDOWN_AUDIO common/' + sample + ' volume=1 ' in clientlog
                mixed = re.search(r'\d+, [1-9]\d*/[1-9]\d*(?:/\d+){4} common/' + re.escape(sample), clientlog) is not None
                print('AUDIO client=%d %s received=%s mixed=%s' % (n, sample, received, mixed))
                passed = passed and received and mixed
            passed = passed and 'COUNTDOWN_AUDIO_FAIL' not in clientlog
        if capture.exists():
            (BUILD/('render-off-%d.png' % n if '--off' in sys.argv else 'render-on-%d.png' % n)).write_bytes(capture.read_bytes())
    print(json.dumps({'ok':passed,'exits':[p.returncode for p in processes]}))
    return 0 if passed else 1
if __name__=='__main__':raise SystemExit(main())
