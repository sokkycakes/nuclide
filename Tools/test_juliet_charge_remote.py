"""Real two-client regression for charge replication and live viewmodel rendering."""
from pathlib import Path
import os
import re
import socket
import subprocess
import tempfile
import time
import argparse

parser=argparse.ArgumentParser()
parser.add_argument('--view-scale',type=float)
parser.add_argument('--pitch',type=float,default=-20)
options=parser.parse_args()

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'worldsrc/build/juliet-charge-remote'
OUT.mkdir(parents=True, exist_ok=True)
for kind in ('server','client'):
    directory = ROOT/('base/src/'+kind)
    source = (directory/'progs.src').read_text().replace('#endlist',
        '../../../Tools/tests/juliet_charge_remote_'+kind+'.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w',suffix='.src',dir=directory,delete=False) as f:
        f.write(source); path=Path(f.name)
    try:
        p=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',path.name,'-o',
            str(ROOT/('base/maps/jc_remote_'+kind+'.dat'))],cwd=directory,capture_output=True,text=True)
        (OUT/(kind+'-compile.log')).write_text(p.stdout+p.stderr)
        if p.returncode: raise RuntimeError((p.stdout+p.stderr)[-2500:])
    finally: path.unlink()
with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:
    s.bind(('127.0.0.1',0)); port=s.getsockname()[1]
env=dict(os.environ,PATH='C:/msys64/mingw64/bin;'+os.environ['PATH'])
processes=[]; streams=[]
names=['chargeServer','chargeOwner','chargeObserver']
try:
    for i,name in enumerate(names):
        cfg=['cfg_save_auto 0','set ruleset_allow_in 1','set webcore_menumap ""',
             'set webcore_hud 0','set webcore_menu_enabled 0','set cl_webcore_arena_ui 0',
             'set vfx_zoo_enabled 0','cl_maxfps 60','cl_idlefps 60','name '+name,
             'pm_thirdPerson 0','con_notifytime 0','show_fps 0','in 35 quit']
        cfg+=['set jc_test_pitch '+str(options.pitch)]
        if options.view_scale is not None:
            cfg+=['cg_viewmodelScale '+str(options.view_scale)]
        if i==0:
            cfg+=['maxplayers 4','deathmatch 0','sv_public 0',
                  'sv_progs maps/jc_remote_server.dat','sv_csqc_progname maps/jc_remote_client.dat',
                  'set g_gametype singleplayer','set g_parallelPlay 0','sv_bigcoords 1','map duel_alley.ftew']
        else: cfg+=['spectator 0','in 1 connect 127.0.0.1:'+str(port)]
        (ROOT/'base'/(name+'.cfg')).write_text('\n'.join(cfg)+'\n')
        (ROOT/'base'/(name+'.log')).unlink(missing_ok=True)
        args=[str(ROOT/('fteqw-world-server.exe' if i==0 else 'fteqw64.exe')),
              '-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-noupdates',
              '-nojoy','-nosound','+set','cfg_save_auto','0','+set','log_enable','1','+set','log_name',name]
        args+=['-ip','127.0.0.1','-port',str(port)] if i==0 else ['-window','-width','960','-height','640','+set','vid_renderer','gl']
        args+=['+exec',name+'.cfg']
        stream=(OUT/(name+'.stdout')).open('w'); streams.append(stream)
        processes.append(subprocess.Popen(args,cwd=ROOT,env=env,stdout=stream,stderr=subprocess.STDOUT,
            creationflags=subprocess.CREATE_NO_WINDOW))
        time.sleep(2)
    for p in processes: p.wait(timeout=40)
    log=(ROOT/'base/chargeObserver.log').read_text(errors='replace')
    (OUT/'observer.log').write_text(log)
    checks=re.findall(r'JC_REMOTE PASS phase=(\d) level=(\S+) size=(\S+) observer=1',log)
    print(checks)
    assert len(checks)==4 and 'JC_REMOTE FAIL' not in log, log[-4000:]
    assert all(p.returncode==0 for p in processes)
    print('JULIET_CHARGE_REMOTE_PASS: remote 0/50/100%, release; live owner and observer screenshots')
finally:
    for p in processes:
        if p.poll() is None: p.kill(); p.wait()
    for stream in streams: stream.close()
