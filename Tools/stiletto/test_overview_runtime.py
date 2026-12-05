"""Exercise the exported Alley camera in native Duel, including rendered pose."""
from pathlib import Path
import json
import math
import os
import re
import subprocess
import tempfile
import time
from test_alley_scene_roundtrip import read_world

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT/'worldsrc/build/overview-camera'


def compile_client():
    result = subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile','overview_probe.qc','-o',str(ROOT/'base/progs/overview_probe.dat')],cwd=ROOT/'Tools/stiletto',capture_output=True,text=True)
    (BUILD/'rule-compile.log').write_text(result.stdout+result.stderr)
    assert result.returncode == 0, result.stdout[-3000:]
    source_dir = ROOT/'base/src/client'
    source = (source_dir/'progs.src').read_text().replace('#endlist', '../../../Tools/tests/overview_client.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix='overview_',dir=source_dir,delete=False) as handle:
        handle.write(source)
        path = Path(handle.name)
    try:
        result = subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',path.name,'-o',str(ROOT/'base/maps/overview_client.dat')],cwd=source_dir,capture_output=True,text=True)
        (BUILD/'client-compile.log').write_text(result.stdout+result.stderr)
        assert result.returncode == 0, result.stdout[-3000:]
    finally:
        path.unlink()


def run(parallel):
    processes, streams = [], []
    common = 'cfg_save_auto 0\nlog_enable 1\nsv_public 0\nset webcore_menumap ""\nset webcore_menu_enabled 1\nset webcore_hud 1\nset ruleset_allow_in 1\n'
    configs = [common + 'developer 1\nmaxplayers 4\ndeathmatch 1\nset sv_progs maps/parallel_framework.dat\nset sv_csqc_progname maps/overview_client.dat\nset g_gametype overview_probe\nset g_parallelPlay %d\nsv_bigcoords 1\nmap duel_alley.ftew\nin 40 quit\n' % parallel,
               'wait\n' + common + 'cl_webcore_arena_ui 1\nname OverviewProbe\nspectator 0\nin 1 connect 127.0.0.1:28994\nin 38 quit\n']
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH','')
    try:
        for index, config in enumerate(configs):
            name = 'overview_%d_%s' % (parallel,'server' if index == 0 else 'client')
            (ROOT/'base'/(name+'.cfg')).write_text(config)
            (ROOT/'base'/(name+'.log')).unlink(missing_ok=True)
            args = [str(ROOT/('fteqw-world-server.exe' if index == 0 else 'fteqw-world.exe')),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-nojoy','-nosound','-noupdates','+set','cfg_save_auto','0','+set','log_name',name]
            args += ['-port','28994','-ip','127.0.0.1'] if index == 0 else ['-window','-width','960','-height','640','+set','vid_renderer','gl']
            args += ['+exec',name+'.cfg']
            stream = (BUILD/(name+'.stdout')).open('w');streams.append(stream)
            processes.append(subprocess.Popen(args,cwd=ROOT,env=env,stdout=stream,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW))
            if index == 0: time.sleep(2)
        for process in processes: process.wait(timeout=48)
    finally:
        for process in processes:
            if process.poll() is None: process.kill()
        for stream in streams: stream.close()
    server = (ROOT/'base'/('overview_%d_server.log'%parallel)).read_text(errors='replace')
    client = (ROOT/'base'/('overview_%d_client.log'%parallel)).read_text(errors='replace')
    for label, log in [('server',server),('client',client)]:
        (BUILD/('%s-%d.log'%(label,parallel))).write_text(log)
        for line in log.splitlines():
            if 'OVERVIEW_' in line: print(line)
        assert not any(x in log for x in ['QC Exception','CSQC_Abort','NULL function','Host_Error','Host_EndGame: csqc error']), label+' runtime failure'
    assert 'OVERVIEW_DONE' in server and 'OVERVIEW_CHECK FAIL' not in server, 'server checks failed'
    assert all(p.returncode == 0 for p in processes), 'engine process failed'
    camera = next(e for e in read_world(ROOT/'base/maps/duel_alley.ftew')['entities'] if e['classname']=='info_intermission')
    origin = list(map(float,camera['origin'].split()))
    angles = list(map(float,camera['angles'].split()))
    for phase in ['entry','rejoin']:
        matches = re.findall(r'OVERVIEW_RENDER '+phase+r" origin=([^\r\n]+) angles=([^\r\n]+)",client)
        assert matches, 'missing rendered '+phase
        actual_origin = list(map(float,matches[-1][0].split()))
        actual_angles = list(map(float,matches[-1][1].split()))
        assert math.sqrt(sum((a-b)**2 for a,b in zip(origin,actual_origin))) < .1, (phase,origin,actual_origin)
        assert all(abs((a-b+180)%360-180)<.05 for a,b in zip(angles,actual_angles)), (phase,angles,actual_angles)
    capture = ROOT/'base/overview-entry.png'
    assert capture.exists(), 'missing entry screenshot'
    (BUILD/('entry-%d.png'%parallel)).write_bytes(capture.read_bytes())
    return {'parallel':parallel,'ok':True}


if __name__ == '__main__':
    BUILD.mkdir(parents=True,exist_ok=True)
    compile_client()
    print(json.dumps([run(0),run(1)]))
