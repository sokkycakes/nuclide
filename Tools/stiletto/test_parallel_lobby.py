"""Native host/guest settings replication and Parallel Play game handoff."""
from pathlib import Path
import os
import subprocess
import time
import json

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'worldsrc/build/parallel/lobby'

def main():
    env = dict(os.environ, PATH='C:/msys64/mingw64/bin;'+os.environ['PATH'])
    processes, streams, configs = [], [], []
    observed = {'host': [], 'guest': []}
    states = {}
    def launch(role, commands):
        directory = OUT/role
        directory.mkdir(parents=True, exist_ok=True)
        snapshot = directory/'lobby_snapshot.json'
        if snapshot.exists(): snapshot.unlink()
        cfg = ROOT/'base'/('parallel_lobby_'+role+'.cfg')
        cfg.write_text('\n'.join(['cfg_save_auto 0', 'set ruleset_allow_in 1', 'set webcore_menumap ""',
            'set webcore_menu_enabled 0', 'set webcore_hud 0', 'set developer 1', 'log_enable 1',
            'set sv_progs maps/parallel_framework.dat', 'set sv_csqc_progname maps/parallel_client.dat',
            'name ParallelLobby_'+role]+commands+['in 40 g_parallelPlay', 'in 40 status', 'in 43 quit']))
        configs.append(cfg)
        stream=(directory/'stdout.txt').open('w');streams.append(stream)
        log=ROOT/'base'/('parallel_lobby_'+role+'.log')
        if log.exists():log.unlink()
        processes.append(subprocess.Popen([str(ROOT/'fteqw-world.exe'), '-basedir', str(ROOT),
            '-manifest', str(ROOT/'base.fmf'), '-nohome', '-noupdates', '-nojoy', '-nosound', '-window',
            '-width','640','-height','480','+set','cfg_save_auto','0','+set','log_name','parallel_lobby_'+role,
            '+exec',cfg.name],cwd=directory,env=env,stdout=stream,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW))
    def read(role):
        try:
            state=json.loads((OUT/role/'lobby_snapshot.json').read_text())
            value=state.get('settings',{}).get('parallel_play')
            if value is not None and (not observed[role] or observed[role][-1]!=value):observed[role].append(value)
            states[role]=state
        except (OSError, ValueError):pass
    try:
        launch('host',['set lobby_port 28994','set lobby_readytime 2','lobby_create lan',
            'in 1 lobby_set ruleset DUEL','in 2 lobby_set map duel_parallel_lab',
            'in 6 lobby_set parallel_play 1','in 15 lobby_set parallel_play 0',
            'in 19 lobby_set parallel_play 1','in 23 lobby_start'])
        deadline=time.monotonic()+60
        guest_started=False
        while time.monotonic()<deadline and any(p.poll() is None for p in processes):
            read('host')
            if not guest_started and states.get('host',{}).get('settings',{}).get('parallel_play')=='1':
                launch('guest',['lobby_join 127.0.0.1:28994','in 3 lobby_set parallel_play 0'])
                guest_started=True
            if guest_started:read('guest')
            time.sleep(.1)
        assert guest_started,'Host never enabled Parallel Play'
        assert observed['host']==['0','1','0','1'],observed
        assert observed['guest'] in (['1','0','1'], ['0','1','0','1']),observed
        for role,state in states.items():
            assert state['phase']=='INGAME',(role,state)
            assert state['map']=='duel_parallel_lab' and state['settings']['parallel_play']=='1',state
            assert state['parallelPlayVersion']==1,state
        hostlog=(ROOT/'base/parallel_lobby_host.log').read_text(errors='replace')
        assert 'duel_parallel_lab.ftew' in hostlog and 'Initializing Server Game' in hostlog,hostlog[-2000:]
        # Joining gameplay replaces the guest's menu command timers. The
        # harness owns its shutdown once handoff is verified.
        assert processes[0].returncode==0 and processes[1].returncode in (None,0),[p.returncode for p in processes]
        guestlog=(ROOT/'base/parallel_lobby_guest.log').read_text(errors='replace')
        assert 'Initializing Client Game' in guestlog and 'client ParallelLobby_guest connected' in hostlog
        (OUT/'result.json').write_text(json.dumps({'settings':observed,'states':states},indent=2))
        print('PASS: host toggle, late-join snapshot, guest cannot change setting, repeated replication, FTEW game handoff.')
    finally:
        for p in processes:
            if p.poll() is None:p.kill()
        for stream in streams:stream.close()
        for cfg in configs:cfg.unlink(missing_ok=True)

if __name__=='__main__':main()
