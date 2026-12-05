"""A LAN guest must keep its proven host address when loading gameplay."""
import argparse
from pathlib import Path
import re
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--address', required=True)
    parser.add_argument('--exe', default='fteqw-world.exe')
    args=parser.parse_args()
    out=ROOT/'worldsrc/build/lobby-network'/('handoff-'+Path(args.exe).stem)
    out.mkdir(parents=True,exist_ok=True)
    processes=[]; streams=[]; configs=[]
    try:
        for role in ('host','guest'):
            directory=out/role; directory.mkdir(exist_ok=True)
            name='parallel_route_'+role
            cfg=ROOT/'base'/(name+'.cfg'); configs.append(cfg)
            (ROOT/'base'/(name+'.log')).unlink(missing_ok=True)
            actions=['lobby_create_lan','lobby_set map duel_alley','in 7 lobby_start'] if role=='host' else ['lobby_join '+args.address+':29093']
            cfg.write_text('\n'.join(['wait','cfg_save_auto 0','set webcore_menumap ""',
                'set webcore_menu_enabled 0','set webcore_hud 0','set cl_webcore_arena_ui 0',
                'set lobby_port 29093','sv_progs progs.dat','sv_csqc_progname csprogs.dat',
                'developer 1','log_enable 1','name Route_'+role]+actions+['in 17 status','in 20 quit'])+'\n')
            stream=(directory/'stdout.log').open('w'); streams.append(stream)
            processes.append(subprocess.Popen([str(ROOT/args.exe),'-basedir',str(ROOT),
                '-manifest',str(ROOT/'base.fmf'),'-nohome','-noupdates','-nosound','-nojoy',
                '-port','29094','+set','vid_renderer','headless','+set','cfg_save_auto','0',
                '+set','log_name',name,'+exec',cfg.name],cwd=str(directory),stdout=stream,
                stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW))
            if role=='host': time.sleep(2)
        deadline=time.monotonic()+35
        while time.monotonic()<deadline and any(p.poll() is None for p in processes): time.sleep(.1)
        assert all(p.poll()==0 for p in processes), 'Engine did not exit cleanly'
        logs={}
        for role in ('host','guest'):
            logs[role]=(ROOT/'base'/('parallel_route_'+role+'.log')).read_text(errors='replace')
            (out/role/'console.log').write_text(logs[role])
        target=re.search(r'Lobby: connecting to game (\S+)',logs['guest'])
        assert target, 'No game handoff'
        assert target.group(1)==args.address+':29094', 'Wrong handoff address: '+target.group(1)
        assert 'Client game initialized.' in logs['guest'][target.end():], 'Guest never initialized gameplay after handoff'
        assert 'QC exception' not in logs['guest']
        print('PASS: LAN lobby -> gameplay retained',target.group(1),'and initialized client gamecode')
    finally:
        for p in processes:
            if p.poll() is None: p.kill(); p.wait()
        for stream in streams: stream.close()
        for cfg in configs: cfg.unlink(missing_ok=True)

if __name__=='__main__': main()
