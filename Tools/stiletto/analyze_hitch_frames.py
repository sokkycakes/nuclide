"""Summarize buffered frame timings; nested stage timings are not additive."""
import csv
import json
from pathlib import Path
import sys

path = Path(sys.argv[1])
names = ['time', 'hud', 'idle', 'server_input', 'gfx', 'sound', 'refresh', 'csqc_physics',
         'csqc_draw', 'entities', 'world', 'lightmaps', 'opaque', 'lights', 'transparent',
         'protocol', 'particle_physics', 'particles', 'palette', 'ui_2d', 'server', 'audio',
         'setup', 'submit', 'present', 'acquire', 'mainthread_work', 'windows_events',
         'input_poll', 'input_commands', 'commands', 'read_packets', 'download',
         'server_frame', 'menu_frame', 'lobby_frame', 'plugin_tick', 'net_tick']
rows = []
previous = None
for raw in csv.reader(path.open()):
    r = {n: float(v)/(1 if n in ('time', 'hud') else 1000) for n, v in zip(names, raw)}
    if previous is None or r['time'] - previous > .5:
        previous = r['time']
        continue
    r['frame'] = (r['time'] - previous)*1000
    previous = r['time']
    rows.append(r)
result = {}
for hud in (1, 0):
    selected = [r for r in rows if r['hud'] == hud]
    if not selected:
        continue
    stats = {}
    for n in ['frame'] + names[2:]:
        if n not in selected[0]:
            continue
        vs = sorted(r[n] for r in selected)
        stats[n] = dict(mean_ms=round(sum(vs)/len(vs), 3), p99_ms=round(vs[int((len(vs)-1)*.99)], 3),
                        max_ms=round(vs[-1], 3), over_16ms=sum(v>16 for v in vs), over_33ms=sum(v>33 for v in vs))
    worst = sorted(selected, key=lambda r:r['frame'], reverse=True)[:15]
    result['hud_' + ('on' if hud else 'off')] = dict(frames=len(selected), metrics=stats, worst=worst)
path.with_name('buffered-summary.json').write_text(json.dumps(result, indent=2))
for phase, data in result.items():
    print(phase, data['frames'], data['metrics']['frame'])
    for r in data['worst'][:7]:
        print({n: round(v, 3) for n, v in r.items() if n in ('time', 'frame') or (n != 'hud' and v > 3)})
