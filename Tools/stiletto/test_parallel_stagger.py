"""Listen host and three clients: join after the first pair leaves warmup."""
from pathlib import Path
import json
import os
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'worldsrc/build/parallel-stagger' / ('before' if '--before' in sys.argv else 'production' if '--production' in sys.argv else 'after')

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, PATH='C:/msys64/mingw64/bin;' + os.environ['PATH'])
    actions = [
        ['maxplayers 8', 'deathmatch 1', 'sv_progs progs.dat', 'sv_csqc_progname csprogs.dat',
         'set g_gametype parallel_stagger', 'set g_parallelPlay 1', 'set duel_roundLimit 50',
         'map duel_parallel_lab.ftew'],
        *[['in 1 connect 127.0.0.1:29028'] for _ in range(3)],
    ]
    # The RuleC wrapper schedules actions only after all four players have spawned.
    if '--before' not in sys.argv and '--production' not in sys.argv:
        actions[0][2:4] = ['sv_progs maps/stagger_framework.dat', 'sv_csqc_progname maps/stagger_client.dat']
    processes, streams = [], []
    try:
        for n, commands in enumerate(actions):
            name = 'stagger' + str(n)
            log = ROOT/'base'/(name+'.log')
            log.unlink(missing_ok=True)
            config = ['wait', 'cfg_save_auto 0', 'set ruleset_allow_in 1', 'set webcore_menumap ""',
                      'set webcore_hud 1', 'set webcore_menu_enabled 1', 'set cl_webcore_arena_ui 1',
                      'cl_maxfps 30', 'name '+name, 'log_enable 1'] + commands
            config += ['in 78 quit']
            (ROOT/'base'/(name+'.cfg')).write_text('\n'.join(config)+'\n')
            stream = (OUT/(name+'.stdout')).open('w')
            streams.append(stream)
            command = [str(ROOT/'fteqw-world.exe'), '-basedir', str(ROOT), '-manifest', str(ROOT/'base.fmf'),
                       '-nohome', '-noupdates', '-nojoy', '-nosound', '-port', '29028',
                       '-window', '-width', '640', '-height', '480', '+set', 'vid_renderer', 'gl',
                       '+set', 'cfg_save_auto', '0', '+set', 'log_name', name, '+exec', name+'.cfg']
            processes.append(subprocess.Popen(command, cwd=ROOT, env=env, stdout=stream,
                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW))
            if n == 0: time.sleep(2)
        deadline = time.monotonic()+95
        while any(p.poll() is None for p in processes) and time.monotonic() < deadline:
            time.sleep(.2)
        logs = [(ROOT/'base'/('stagger'+str(n)+'.log')).read_text(errors='replace') for n in range(4)]
        for n, log in enumerate(logs):
            (OUT/('stagger'+str(n)+'.log')).write_text(log)
        for capture in ['stagger-join.png'] + ['stagger'+str(n)+'.png' for n in range(4)]:
            if (ROOT/'base'/capture).exists(): (OUT/capture).write_bytes((ROOT/'base'/capture).read_bytes())
        checks = {'no_crash': not any(x in log for log in logs for x in
                  ['QC Exception', 'NULL function', 'CSQC_Abort', 'Host_Error']),
                  'responsive': all('STAGGER_RESPONSIVE' in log for log in logs),
                  'clean_exit': all(p.returncode == 0 for p in processes)}
        final = re.findall(r'STAGGER t=32 name=(stagger\d) arena=(\d) phase=LIVE state=3 ', logs[0])
        checks['two_live_pairs'] = len(final) == 4 and sorted(a for _, a in final) == ['1','1','2','2']
        checks['late_pair_allocated_while_first_live'] = all(text in logs[0] for text in [
            'STAGGER t=16 name=stagger1 arena=1 phase=LIVE state=3',
            'STAGGER t=16 name=stagger2 arena=1 phase=LIVE state=3',
            'STAGGER t=16 name=stagger3 arena=2 phase=WARMUP state=1'])
        checks['late_hero_menu'] = '"needsHero":true,"joining":true' in logs[3].replace('\\"', '"')
        checks['rejoin_hero_menu'] = '"needsHero":true,"joining":true' in logs[1].replace('\\"', '"')
        checks['repeated_respawns'] = 'STAGGER_ROUNDS_DONE' in logs[0] and 'STAGGER_ROUND FAIL' not in logs[0]
        if '--before' not in sys.argv and '--production' not in sys.argv:
            checks['input_lifetime'] = 'STAGGER_INPUT PASS' in logs[0] and 'STAGGER_INPUT FAIL' not in logs[0]
            checks['spectator_menu_and_identity'] = 'STAGGER_UI PASS' in logs[1] and 'STAGGER_UI FAIL' not in logs[1]
        result = dict(ok=all(checks.values()), checks=checks)
        (OUT/'result.json').write_text(json.dumps(result, indent=2))
        print(json.dumps(result))
        return 0 if result['ok'] else 1
    finally:
        for p in processes:
            if p.poll() is None: p.kill(); p.wait()
        for stream in streams: stream.close()

if __name__ == '__main__': raise SystemExit(main())
