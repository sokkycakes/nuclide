"""Two persistent headless game clients exchange LAN host roles after disconnect.

--pregame additionally checks an occupied LAN port followed by a successful retry.
--render enables graphics for a manual/full renderer regression.
"""
from pathlib import Path
import json, os, subprocess, sys, time
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'worldsrc/build/lobby-reuse'/('pregame' if '--pregame' in sys.argv else 'parallel-render' if '--parallel' in sys.argv else 'after')

def main():
    env = dict(os.environ, PATH='C:/msys64/mingw64/bin;'+os.environ['PATH'])
    processes, streams, configs = [], [], []
    events, previous = [], {}
    commands = {
        'a': ['lobby_create_lan', 'lobby_set map duel_parallel_lab', 'in 8 lobby_start',
              'in 22 disconnect', 'in 30 lobby_join 127.0.0.1:28997'],
        'b': ['lobby_join 127.0.0.1:28997', 'in 20 disconnect',
              'in 25 lobby_create_lan', 'in 27 menu_webcore_lobby',
              'in 40 lobby_start']}
    if '--parallel' in sys.argv:
        commands['a'].insert(2, 'lobby_set parallel_play 1')
        commands['b'].insert(-1, 'in 28 lobby_set map duel_parallel_lab')
        commands['b'].insert(-1, 'in 29 lobby_set parallel_play 1')
    if '--pregame' in sys.argv:
        commands['a'] = ['lobby_create_lan', 'in 22 disconnect', 'in 30 lobby_join 127.0.0.1:28997']
        commands['b'] = ['lobby_join 127.0.0.1:28997', 'in 15 lobby_create_lan',
                         'in 25 lobby_create_lan']
    try:
        for role in ('a','b'):
            directory=OUT/role; directory.mkdir(parents=True,exist_ok=True)
            snap=directory/'lobby_snapshot.json'
            if snap.exists():snap.unlink()
            cfg=ROOT/'base'/('parallel_reuse_'+role+'.cfg');configs.append(cfg)
            cfg.write_text('\n'.join(['wait','cfg_save_auto 0','set ruleset_allow_in 1',
                'set webcore_menumap ""','set lobby_port 28997','set lobby_readytime 1',
                'set webcore_hud 0', 'set webcore_menu_enabled 0',
                'set cl_webcore_arena_ui 0',
                'sv_progs progs.dat', 'sv_csqc_progname csprogs.dat',
                'cl_nocsqc 0',
                'set developer 1','log_enable 1','name Reuse_'+role]+commands[role]+
                ['in 16 screenshot parallel_reuse_'+role+'_first.png',
                 'in 52 screenshot parallel_reuse_'+role+'_second.png',
                 'in 54 status','in 58 quit']))
            for match in ('first','second'):
                (ROOT/'base'/('parallel_reuse_'+role+'_'+match+'.png')).unlink(missing_ok=True)
            log=ROOT/'base'/('parallel_reuse_'+role+'.log')
            if log.exists():log.unlink()
            stream=(directory/'stdout.txt').open('w');streams.append(stream)
            processes.append(subprocess.Popen([str(ROOT/'fteqw-world.exe'),'-basedir',str(ROOT),
                '-manifest',str(ROOT/'base.fmf'),'-nohome','-noupdates','-nosound','-nojoy',
                '+set', 'vid_renderer', 'gl' if '--render' in sys.argv else 'headless',
                '-window','-width','640','-height','480','-port','28998',
                '+set','cfg_save_auto','0','+set','log_name','parallel_reuse_'+role,
                '+exec',cfg.name],cwd=directory,env=env,stdout=stream,stderr=subprocess.STDOUT,
                creationflags=subprocess.CREATE_NO_WINDOW))
            if role=='a':time.sleep(2)
        deadline=time.monotonic()+70
        while time.monotonic()<deadline and any(p.poll() is None for p in processes):
            for role in ('a','b'):
                try:
                    state=json.loads((OUT/role/'lobby_snapshot.json').read_text())
                    key=(state.get('sessionId'),state.get('phase'),state.get('isHost'),len(state.get('players',[])))
                    if previous.get(role)!=key:
                        events.append(dict(role=role,state=state));previous[role]=key
                except (OSError,ValueError):pass
            time.sleep(.1)
        (OUT/'events.json').write_text(json.dumps(events,indent=2))
        logs = {}
        for role in ('a','b'):
            log=(ROOT/'base'/('parallel_reuse_'+role+'.log')).read_text(errors='replace')
            logs[role] = log
            (OUT/role/'console.log').write_text(log)
        first=all(any(e['role']==r and e['state'].get('phase')=='INGAME' and
                      e['state'].get('isHost')==(r=='a') for e in events) for r in ('a','b'))
        swapped=all(any(e['role']==r and e['state'].get('phase')=='WAITING' and
                        e['state'].get('isHost')==(r=='b') and len(e['state'].get('players',[]))==2 and
                        e['state'].get('max')==16 for e in events) for r in ('a','b'))
        second=all(any(e['role']==r and e['state'].get('phase')=='INGAME' and
                       e['state'].get('isHost')==(r=='b') for e in events) for r in ('a','b'))
        print(json.dumps(dict(first_game=first,recreated_lobby=swapped,second_game=second)))
        failed_create=any(e['role']=='b' and not e['state'].get('active') and e['state'].get('error') for e in events)
        if '--pregame' in sys.argv:
            assert failed_create and swapped, 'Pregame conflict/retry failed; see '+str(OUT/'events.json')
        else:
            assert first and swapped and second, 'Lobby reuse failed; see '+str(OUT/'events.json')
            for role in ('a','b'):
                assert logs[role].count('Client game initialized.') >= 2, 'Both matches must load the real client gamecode'
                assert any(e['role']==role and not e['state'].get('active') for e in events), 'Disconnect must publish inactive state'
                if '--render' in sys.argv:
                    for match in ('first','second'):
                        capture=ROOT/'base'/('parallel_reuse_'+role+'_'+match+'.png')
                        assert capture.exists(), 'Client stopped rendering: '+str(capture)
                        (OUT/role/(match+'.png')).write_bytes(capture.read_bytes())
                if '--parallel' in sys.argv:
                    assert all(e['state']['settings']['parallel_play']=='1' for e in events if e['role']==role and e['state'].get('phase')=='INGAME')
    finally:
        for p in processes:
            if p.poll() is None:p.kill()
        for stream in streams:stream.close()
        for cfg in configs:cfg.unlink(missing_ok=True)
if __name__=='__main__':main()
