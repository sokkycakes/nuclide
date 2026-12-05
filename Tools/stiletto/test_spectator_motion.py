"""Isolated real/fake chase spectator movement and snapshot diagnostics."""
from pathlib import Path
import os
import sys
import json
import re
import socket
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
LISTEN = '--listen' in sys.argv
OUT = ROOT / ('worldsrc/build/spectator-motion-listen' if LISTEN else 'worldsrc/build/spectator-motion')


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for kind in ('server', 'client'):
        source_dir = ROOT / ('base/src/' + kind)
        source = (source_dir / 'progs.src').read_text().replace(
            '#endlist', '../../../Tools/tests/spectator_motion_' + kind + '.qc\n#endlist')
        with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='motion_',
                                         dir=source_dir, delete=False) as handle:
            handle.write(source)
            path = Path(handle.name)
        try:
            result = subprocess.run([str(ROOT/'fteqcc.exe'), '-srcfile', path.name,
                '-o', str(ROOT/('base/maps/motion_' + kind + '.dat'))],
                cwd=source_dir, capture_output=True, text=True)
            (OUT/(kind+'-compile.log')).write_text(result.stdout+result.stderr)
            if result.returncode:
                raise RuntimeError(result.stdout[-3000:]+result.stderr)
        finally:
            path.unlink()
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(('127.0.0.1',0))
        port = sock.getsockname()[1]
    env = dict(os.environ, PATH='C:/msys64/mingw64/bin;'+os.environ['PATH'])
    processes, streams = [], []
    names = ['motionTarget','motionFake','motionReal'] if LISTEN else ['motionServer','motionTarget','motionFake','motionReal']
    try:
        for i,name in enumerate(names):
            cfg = ['cfg_save_auto 0','set ruleset_allow_in 1','set webcore_menumap ""',
                   'set webcore_hud 0','set webcore_menu_enabled 0','set cl_webcore_arena_ui 0',
                   'cl_maxfps 60','cl_idlefps 60','name '+name,'in 55 quit']
            if i == 0:
                cfg += ['maxplayers 4','maxspectators 2','deathmatch 0','sv_public 0',
                        'sv_progs maps/motion_server.dat','sv_csqc_progname maps/motion_client.dat',
                        'set g_gametype singleplayer','set g_parallelPlay 0','sv_bigcoords 1',
                        'map duel_alley.ftew']
            else:
                cfg += ['spectator '+('1' if name=='motionReal' else '0'),
                        'in 1 connect 127.0.0.1:'+str(port)]
            if name == 'motionReal':
                cfg += ['in 16 track motionTarget','in 28 track off','in 34 track motionTarget','in 46 track off']
            if name == 'motionTarget':
                for t in range(14,48,2):
                    cfg += [f'in {t} +moveright', f'in {t+0.35} -moveright',
                            f'in {t+1} +moveleft', f'in {t+1.35} -moveleft',
                            f'in {t} +jump', f'in {t+0.1} -jump']
            (ROOT/'base'/(name+'.cfg')).write_text('\n'.join(cfg)+'\n')
            (ROOT/'base'/(name+'.log')).unlink(missing_ok=True)
            args = [str(ROOT/('fteqw-world-server.exe' if i==0 and not LISTEN else 'fteqw64.exe')),
                    '-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome',
                    '-noupdates','-nojoy','-nosound','+set','cfg_save_auto','0',
                    '+set','log_enable','1','+set','log_name',name]
            args += ['-ip','127.0.0.1','-port',str(port)] if i==0 else [
                '-window','-width','480','-height','360','+set','vid_renderer','gl']
            if LISTEN and i == 0:
                args += ['-window','-width','480','-height','360','+set','vid_renderer','gl','+set','spectator','0']
            args += ['+exec',name+'.cfg']
            stream = (OUT/(name+'.stdout')).open('w')
            streams.append(stream)
            processes.append(subprocess.Popen(args,cwd=ROOT,env=env,stdout=stream,
                stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW))
            time.sleep(2)
        deadline = time.monotonic()+60
        while any(p.poll() is None for p in processes) and time.monotonic()<deadline:
            time.sleep(.2)
        logs = {}
        for name in names:
            log = (ROOT/'base'/(name+'.log')).read_text(errors='replace')
            (OUT/(name+'.log')).write_text(log)
            logs[name] = log
        server_log = logs[names[0]]
        checks = {
            'clean_exit': all(p.returncode == 0 for p in processes),
            'all_camera_phases': all('MOTION_PHASE '+str(n)+' ' in server_log for n in range(9)),
            'valid_chase_targets': len(re.findall(r'MOTION_OBSERVER .*valid=1', server_log)) == 6,
            'native_tracking_exercised': 'MOTION_ID local=3 viewed=1' in logs['motionReal'],
            'freecam_restored': all('MOTION_OWNER phase=8 mode=3 target=0' in logs[name]
                                    for name in ('motionFake', 'motionReal')),
            'no_remote_prediction': all('MOTION_REMOTE_PREDICTION' not in log for log in logs.values()),
            'no_render_origin_mutation': all('MOTION_REMOTE_RENDER_MUTATION' not in log for log in logs.values()),
            'no_runtime_errors': not any(marker in log for log in logs.values() for marker in
                ['QC Exception', 'NULL function', 'CSQC_Abort', 'Host_Error']),
        }
        for name, phases in [('motionFake', range(1,4)), ('motionReal', range(5,8))]:
            for phase in phases:
                matches = re.findall(r'MOTION_CLIENT phase='+str(phase)+r' t=\S+ org=([^\r\n]+?) vel=', logs[name])
                positions = [tuple(map(float, value.split())) for value in matches]
                checks[name+'_moving_phase_'+str(phase)] = len(positions) >= 4 and any(
                    max(p[axis] for p in positions)-min(p[axis] for p in positions) > 20
                    for axis in range(3))
        result = {'ok': all(checks.values()), 'checks': checks}
        (OUT/'result.json').write_text(json.dumps(result, indent=2))
        print(json.dumps(result, indent=2))
        return 0 if result['ok'] else 1
    finally:
        for p in processes:
            if p.poll() is None:
                p.kill()
                p.wait()
        for stream in streams:
            stream.close()


if __name__ == '__main__':
    raise SystemExit(main())
