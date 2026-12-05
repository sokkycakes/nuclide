"""A late LAN guest joins, leaves and rejoins an already running listen game."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'worldsrc/build/lobby-dropin' / ('off' if '--off' in sys.argv else 'on')

def main():
    commands = {
        'host': ['lobby_create_lan', 'lobby_set map duel_parallel_lab',
                 'lobby_set parallel_play ' + ('0' if '--off' in sys.argv else '1'),
                 'in 8 lobby_start', 'in 23 status', 'in 44 status', 'in 52 quit'],
        'early': ['in 1 lobby_join 127.0.0.1:29017', 'in 47 quit'],
        'late': ['in 15 lobby_join 127.0.0.1:29017', 'in 23 screenshot dropin-first.png',
                 'in 27 disconnect', 'in 32 lobby_join 127.0.0.1:29017',
                 'in 43 screenshot dropin-second.png', 'in 47 quit'],
    }
    env = dict(os.environ, PATH='C:/msys64/mingw64/bin;' + os.environ['PATH'])
    processes, streams, events, last = [], [], [], {}
    try:
        for role, actions in commands.items():
            directory = OUT / role
            directory.mkdir(parents=True, exist_ok=True)
            (directory/'lobby_snapshot.json').unlink(missing_ok=True)
            name = 'dropin_' + OUT.name + '_' + role
            (ROOT/'base'/(name+'.log')).unlink(missing_ok=True)
            config = ['wait', 'cfg_save_auto 0', 'set ruleset_allow_in 1',
                      'set webcore_menumap ""', 'set lobby_port 29017',
                      'sv_progs progs.dat', 'sv_csqc_progname csprogs.dat',
                      'set webcore_menu_enabled 1', 'set webcore_hud 1',
                      'set cl_webcore_arena_ui 1', 'cl_maxfps 30',
                      'log_enable 1', 'name Dropin_' + role] + actions
            (ROOT/'base'/(name+'.cfg')).write_text('\n'.join(config)+'\n')
            stream = (directory/'stdout.log').open('w')
            streams.append(stream)
            args = [str(ROOT/'fteqw-world.exe'), '-basedir', str(ROOT), '-manifest', str(ROOT/'base.fmf'),
                    '-nohome', '-noupdates', '-nojoy', '-nosound', '-port', '29018',
                    '-window', '-width', '640', '-height', '480', '+set', 'vid_renderer', 'gl',
                    '+set', 'cfg_save_auto', '0', '+set', 'log_name', name, '+exec', name+'.cfg']
            processes.append(subprocess.Popen(args, cwd=directory, env=env, stdout=stream,
                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW))
            if role == 'host':
                time.sleep(2)
        deadline = time.monotonic() + 65
        while any(p.poll() is None for p in processes) and time.monotonic() < deadline:
            for role in commands:
                try:
                    state = json.loads((OUT/role/'lobby_snapshot.json').read_text())
                    key = (state.get('sessionId'), state.get('phase'), state.get('active'), len(state.get('players', [])))
                    if last.get(role) != key:
                        events.append(dict(role=role, state=state))
                        last[role] = key
                except (OSError, ValueError):
                    pass
            time.sleep(.1)
        logs = {}
        for role in commands:
            logs[role] = (ROOT/'base'/('dropin_'+OUT.name+'_'+role+'.log')).read_text(errors='replace')
            (OUT/role/'console.log').write_text(logs[role])
        (OUT/'events.json').write_text(json.dumps(events, indent=2))
        for name in ('dropin-first.png', 'dropin-second.png'):
            if (ROOT/'base'/name).exists():
                shutil.copy2(ROOT/'base'/name, OUT/name)
        checks = {
            'host_map_stays_loaded': logs['host'].count('Client game initialized.') == 1,
            'early_guest_not_reconnected': logs['early'].count('Client game initialized.') == 1
                and logs['early'].count('Lobby: connecting to game ') == 1,
            'late_guest_joins_twice': logs['late'].count('Client game initialized.') == 2
                and logs['late'].count('Lobby: connecting to game ') == 2,
            'late_guest_in_game_twice': sum(e['role']=='late' and e['state'].get('phase')=='INGAME'
                and e['state'].get('active') for e in events) >= 2,
            'host_roster_includes_three': any(e['role']=='host' and e['state'].get('phase')=='INGAME'
                and len(e['state'].get('players', [])) == 3 for e in events),
            'clean_exit': all(p.returncode == 0 for p in processes),
            'no_errors': not any(word in value for value in logs.values() for word in
                ('QC Exception', 'CSQC_Abort', 'join rejected', 'Host_Error')),
        }
        result = dict(ok=all(checks.values()), checks=checks)
        (OUT/'result.json').write_text(json.dumps(result, indent=2))
        print(json.dumps(result))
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
