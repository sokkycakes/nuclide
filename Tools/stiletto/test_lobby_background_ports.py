"""Two title backdrops must leave the LAN port free, through gameplay and rehost.

Uses real gamecode and background02 with a headless renderer. --before runs
the currently installed executable and expects the original port collision.
"""
from pathlib import Path
import json
import os
import socket
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
BEFORE = '--before' in sys.argv
OUT = ROOT/'worldsrc/build/lobby-background'/('before' if BEFORE else 'after')
GAME, LOBBY = 28980, 28981

def main():
    processes=[]; streams=[]; configs=[]; events=[]; previous={}
    env=dict(os.environ, PATH='C:/msys64/mingw64/bin;'+os.environ['PATH'])
    commands={
        'a':['in 12 lobby_create_lan','in 14 lobby_set map duel_parallel_lab',
             'in 22 lobby_start','in 38 disconnect','in 39 reuse_backdrop',
             f'in 50 lobby_join 127.0.0.1:{LOBBY}'],
        'b':[f'in 16 lobby_join 127.0.0.1:{LOBBY}','in 36 disconnect',
             'in 37 reuse_backdrop','in 43 lobby_create_lan',
             'in 46 lobby_set map duel_parallel_lab','in 60 lobby_start']}
    ports_free=None
    try:
        for role in ('a','b'):
            directory=OUT/role; directory.mkdir(parents=True,exist_ok=True)
            (directory/'lobby_snapshot.json').unlink(missing_ok=True)
            cfg=ROOT/'base'/('parallel_backdrop_'+role+'.cfg');configs.append(cfg)
            cfg.write_text('\n'.join([
                'wait','cfg_save_auto 0','ruleset_allow_in 1','webcore_menu_enabled 0',
                'webcore_hud 0','cl_webcore_arena_ui 0','webcore_menumap ""',
                'sv_progs progs.dat','sv_csqc_progname csprogs.dat','cl_nocsqc 0',
                f'lobby_port {LOBBY}','lobby_readytime 1','log_enable 1','developer 1',
                'name Backdrop_'+role,
                'alias reuse_backdrop "set g_gametype singleplayer; set sv_playerslots 2; set coop 1; set sv_background 1; map background02"',
                'reuse_backdrop']+commands[role]+['in 72 status','in 75 quit']))
            (ROOT/'base'/('parallel_backdrop_'+role+'.log')).unlink(missing_ok=True)
            stream=(directory/'stdout.txt').open('w');streams.append(stream)
            exe=ROOT/('fteqw64.exe' if BEFORE else 'fteqw-world.exe')
            processes.append(subprocess.Popen([str(exe),'-basedir',str(ROOT),
                '-manifest',str(ROOT/'base.fmf'),'-nohome','-noupdates','-nosound','-nojoy',
                '-port',str(GAME),'+set','vid_renderer','headless','+set','cfg_save_auto','0',
                '+set','log_name','parallel_backdrop_'+role,'+exec',cfg.name],
                cwd=directory,env=env,stdout=stream,stderr=subprocess.STDOUT,
                creationflags=subprocess.CREATE_NO_WINDOW))
            if role=='a':time.sleep(2)
        started=time.monotonic()
        while time.monotonic()-started < (22 if BEFORE else 84):
            elapsed=time.monotonic()-started
            if elapsed>=5 and ports_free is None:
                ports_free={}
                for port in (GAME,LOBBY):
                    with socket.socket(socket.AF_INET6,socket.SOCK_DGRAM) as sock:
                        sock.setsockopt(socket.IPPROTO_IPV6,socket.IPV6_V6ONLY,0)
                        sock.setsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE,1)
                        try: sock.bind(('::',port)); ports_free[str(port)]=True
                        except OSError: ports_free[str(port)]=False
                print('Ports free while both title backdrops run:',ports_free,flush=True)
            for role in ('a','b'):
                try:
                    state=json.loads((OUT/role/'lobby_snapshot.json').read_text())
                    key=(state.get('sessionId'),state.get('phase'),state.get('isHost'),len(state.get('players',[])))
                    if previous.get(role)!=key:
                        events.append(dict(role=role,state=state));previous[role]=key
                except (OSError,ValueError):pass
            if all(p.poll() is not None for p in processes):break
            time.sleep(.1)
        logs={}
        for role in ('a','b'):
            logs[role]=(ROOT/'base'/('parallel_backdrop_'+role+'.log')).read_text(errors='replace')
            (OUT/role/'console.log').write_text(logs[role])
        (OUT/'events.json').write_text(json.dumps(events,indent=2))
        (OUT/'ports.json').write_text(json.dumps(ports_free,indent=2))
        if BEFORE:
            assert not ports_free[str(LOBBY)],'Expected title backdrop to occupy lobby port'
            assert any(e['role']=='a' and not e['state'].get('active') and e['state'].get('error') for e in events)
            print('Reproduced: two title backdrops block LAN creation.')
        else:
            assert all(ports_free.values()),'Title backdrop opened external game sockets'
            for role in ('a','b'):
                for host in (False,True):
                    assert any(e['role']==role and e['state'].get('isHost')==host and e['state'].get('phase')=='INGAME' for e in events)
                    assert any(e['role']==role and e['state'].get('isHost')==host and e['state'].get('phase')=='WAITING' and len(e['state'].get('players',[]))==2 for e in events)
                assert logs[role].count('Client game initialized.')>=4,'Expected two backdrops and two gameplay loads'
                assert 'Failed to bind UDP port' not in logs[role]
            print('Passed: local title backdrops, two-player LAN handoff, return to title, host swap, second match.')
    finally:
        for process in processes:
            if process.poll() is None:process.kill()
            process.wait(timeout=10)
        for stream in streams:stream.close()
        for cfg in configs:cfg.unlink(missing_ok=True)

if __name__=='__main__':main()
