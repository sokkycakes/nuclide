"""Reproduce local gameplay and summarize existing engine stage timings (microseconds)."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
p = argparse.ArgumentParser()
p.add_argument('--root', type=Path, default=ROOT)
p.add_argument('--exe', default='fteqw64.exe')
p.add_argument('--map', default='duel_alley.ftew')
p.add_argument('--label', default='workspace')
p.add_argument('--buffered', action='store_true')
p.add_argument('--time-scale', type=float, default=1)
p.add_argument('--extra', action='append', default=[])
a = p.parse_args()
out = ROOT / 'worldsrc/build/frame-hitches' / a.label
out.mkdir(parents=True, exist_ok=True)
name = 'hitch-profile-' + a.label
cfg = a.root / 'base' / (name + '.cfg')
commands = ['wait', 'cfg_save_auto 0', 'developer 0', 'con_notifytime 0',
            'cl_maxfps 144', 'cl_idlefps 0', 'show_fps 0',
            'set webcore_profile 1', 'webcore_menumap ""', 'webcore_closemenu',
            'sv_public 0', 'sv_playerslots 4', 'maxclients 4', 'sv_cheats 1',
            'motdfile ""', 'set cl_webcore_arena_ui 1', 'sv_progs progs.dat',
            'sv_csqc_progname csprogs.dat', 'set g_gametype duel', 'deathmatch 1', 'map ' + a.map,
            'in 5 cmd play', 'in 6 cmd selecthero hero_vagrant', 'in 7 changehero vagrant',
            'in 8 hideArenaSelectionMenu',
            'in 8 poke_csqc g_uiDesktop.vguiWidget::__mm_bVisible=0', 'in 8 webcore_closemenu',
            'in 8 screenshot ' + name + '.png',
            'in 9 echo PROFILE_PHASE hud_on', 'in 9 host_speeds 1',
            'in 12 +left', 'in 12 +forward', 'in 15 +attack',
            'in 27 -attack', 'in 28 -forward', 'in 28 -left',
            'in 30 host_speeds 0', 'in 30 webcore_hud 0',
            'in 32 echo PROFILE_PHASE hud_off', 'in 32 host_speeds 1',
            'in 35 +left', 'in 35 +forward', 'in 38 +attack',
            'in 50 -attack', 'in 51 -forward', 'in 51 -left',
            'in 53 host_speeds 0', 'in 54 quit']
commands[1:1] = a.extra
commands[1:1] = ['log_name ' + name, 'log_enable 1']
if a.buffered:
    commands = [x.replace('host_speeds 1', 'host_speeds 2') for x in commands]
    commands[1:1] = ['r_speeds 2']
    capture = a.root / 'frame-profile.csv'
    if capture.exists():
        raise SystemExit('Archive the existing frame-profile.csv before recording again.')
if a.time_scale != 1:
    adjusted = []
    for command in commands:
        match = re.match(r'in ([0-9.]+) (.*)', command)
        if match and float(match[1]) > 9:
            command = 'in %g %s' % (9 + (float(match[1])-9)*a.time_scale, match[2])
        adjusted.append(command)
    commands = adjusted
cfg.write_text('\n'.join(commands) + '\n')
args = [str(a.root / a.exe), '-basedir', str(a.root), '-manifest', str(a.root / 'base.fmf'),
        '-nohome', '-nojoy', '-noupdates', '-debugstdout', '-window', '-width', '1280', '-height', '720',
        '+set', 'cfg_save_auto', '0', '+set', 'log_enable', '0', '+exec', cfg.name]
env = dict(os.environ)
env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
with (out / 'stdout.log').open('w') as log:
    proc = subprocess.Popen(args, cwd=a.root, env=env, stdout=log, stderr=subprocess.STDOUT,
                            creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        code = proc.wait(timeout=40 + 45*a.time_scale)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
        raise
cfg.unlink()
if a.buffered and capture.exists():
    capture.replace(out / 'frames.csv')
pattern = re.compile(r'(\d+) tot\s+(\d+) idle\s+(\d+) server\s+(\d+) gfx\s+(\d+) snd')
phases = {}
phase = None
console = a.root / 'base' / (name + '.log')
console_text = console.read_text(errors='replace') if console.exists() else ''
(out / 'console.log').write_text(console_text)
if 'Host_EndGame:' in console_text or 'QC Exception:' in console_text:
    raise SystemExit('Invalid gameplay capture: engine error. See ' + str(out / 'console.log'))
if a.buffered:
    if not (out / 'frames.csv').exists():
        raise SystemExit('No buffered samples were written; use the diagnostic executable.')
    subprocess.run([sys.executable, str(ROOT / 'Tools/stiletto/analyze_hitch_frames.py'),
                    str(out / 'frames.csv')], check=True)
    raise SystemExit(code)
for line in console_text.splitlines():
    if 'PROFILE_PHASE ' in line:
        phase = line.split('PROFILE_PHASE ')[-1].strip()
        phases[phase] = []
    match = pattern.search(line)
    if match and phase:
        row = [int(x) / 1000 for x in match.groups()]
        phases[phase].append(row)
summary = {'exit': code, 'phases': {}}
for phase, rows in phases.items():
    rows = rows[1:]  # host_speeds' first idle value spans the disabled period.
    if not rows:
        continue
    metrics = {}
    for i, field in enumerate(('total', 'idle', 'server', 'gfx', 'sound')):
        values = sorted(r[i] for r in rows)
        metrics[field] = {'mean_ms': sum(values)/len(values), 'p99_ms': values[int((len(values)-1)*.99)],
                          'max_ms': values[-1], 'over_16ms': sum(x > 16 for x in values),
                          'over_33ms': sum(x > 33 for x in values)}
    summary['phases'][phase] = {'frames': len(rows), 'metrics': metrics,
                                'worst_frames_ms': sorted(rows, reverse=True)[:15]}
(out / 'summary.json').write_text(json.dumps(summary, indent=2))
print(json.dumps(summary, indent=2))
