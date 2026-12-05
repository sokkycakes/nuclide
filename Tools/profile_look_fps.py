"""Separate fixed-view mouse callback cost from camera rotation; saved settings untouched."""
from pathlib import Path
import subprocess,tempfile,os,csv,json,statistics,argparse,datetime
parser=argparse.ArgumentParser();parser.add_argument("--physical",action="store_true");parser.add_argument("--bot",action="store_true");parser.add_argument("--arch",action="store_true");parser.add_argument("--saved-timing",action="store_true");parser.add_argument("--engine-profile",action="store_true");parser.add_argument("--isolate",action="store_true");parser.add_argument("--combat",action="store_true");opt=parser.parse_args()
if opt.combat:opt.isolate=True
if opt.arch:opt.bot=True
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'worldsrc/build/look-fps'/datetime.datetime.now().strftime('%Y%m%d-%H%M%S');OUT.mkdir(parents=True,exist_ok=True)
directory=ROOT/'base/src/client'
src=(directory/'progs.src').read_text().replace('#endlist','../../../Tools/tests/look_fps_client.qc\n../../../Tools/tests/look_fps_regression.qc\n#endlist')
with tempfile.NamedTemporaryFile(mode='w',suffix='.src',dir=directory,delete=False) as f:f.write(src);source=Path(f.name)
try:
 p=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',source.name,'-o',str(ROOT/'base/maps/look_fps_client.dat')],cwd=directory,capture_output=True,text=True)
 (OUT/'compile.log').write_text(p.stdout+p.stderr)
 if p.returncode:raise RuntimeError((p.stdout+p.stderr)[-3000:])
finally:source.unlink()
if opt.bot:
 directory=ROOT/'base/src/server'
 src=(directory/'progs.src').read_text().replace('#endlist','../../../Tools/tests/look_fps_server.qc\n#endlist')
 with tempfile.NamedTemporaryFile(mode='w',suffix='.src',dir=directory,delete=False) as f:f.write(src);source=Path(f.name)
 try:
  p=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',source.name,'-o',str(ROOT/'base/maps/look_fps_server.dat')],cwd=directory,capture_output=True,text=True)
  (OUT/'compile-server.log').write_text(p.stdout+p.stderr)
  if p.returncode:raise RuntimeError((p.stdout+p.stderr)[-3000:])
 finally:source.unlink()
cfg=ROOT/'base/look-fps.cfg'
if opt.arch:
 directory=ROOT/'base/src/rules'
 src=(directory/'archstiletto.src').read_text().replace('#endlist','../../../Tools/tests/look_fps_rules.qc\n#endlist')
 with tempfile.NamedTemporaryFile(mode='w',suffix='.src',dir=directory,delete=False) as f:f.write(src);source=Path(f.name)
 try:
  p=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',source.name,'-o',str(ROOT/'base/progs/look_fps_arch.dat')],cwd=directory,capture_output=True,text=True)
  (OUT/'compile-rules.log').write_text(p.stdout+p.stderr)
  if p.returncode:raise RuntimeError((p.stdout+p.stderr)[-3000:])
 finally:source.unlink()
settings='cfg_save_auto 0\nset webcore_menumap ""\nwebcore_closemenu\ncl_maxfps 0\ncl_idlefps 0\nvid_vsync 0\ncl_yieldcpu 0\ncon_notifytime 0\nshow_fps 0\nsv_public 0\nsv_progs progs.dat\nsv_csqc_progname maps/look_fps_client.dat\nset g_gametype singleplayer\nmap arch_alley.ftew\nin 45 quit\n'
if opt.physical or opt.saved_timing:
 settings=settings.replace('cl_maxfps 0\ncl_idlefps 0\nvid_vsync 0\ncl_yieldcpu 0\n','')
if opt.bot:
 settings=settings.replace('sv_progs progs.dat','sv_progs maps/look_fps_server.dat')
 settings=settings.replace('set g_gametype singleplayer\n', 'maxclients 4\nsv_playerslots 4\nset spectator 0\nset bot_enable 1\nset bot_minClients 2\nset bot_hero vagrant\nset bot_skill 2\nset bot_stiletto 1\ndeathmatch 1\nset g_gametype duel\n')
 settings+='sv_cheats 1\n'
if opt.arch:
 settings=settings.replace('maxclients 4\nsv_playerslots 4','maxclients 16\nsv_playerslots 16').replace('bot_minClients 2','bot_minClients 8\nset bot_autoReady 0').replace('bot_hero vagrant','bot_hero random').replace('g_gametype duel','g_gametype look_fps_arch')
settings+='set look_fps_bot '+('1' if opt.bot else '0')+'\n'
settings+='set look_fps_physical '+('1' if opt.physical else '0')+'\n'
settings+='set look_fps_engine '+('1' if opt.engine_profile else '0')+'\n'
settings+='set look_fps_isolate '+('2' if opt.combat else ('1' if opt.isolate else '0'))+'\n'
if opt.engine_profile:
 assert not (ROOT/'frame-profile.csv').exists(), 'Archive frame-profile.csv before recording again.'
 settings+='r_speeds 2\n'
settings=settings.replace('in 45 quit','in 90 quit')
cfg.write_text(settings)

log=ROOT/'base/look-fps.log';log.unlink(missing_ok=True)
args=[str(ROOT/'fteqw64.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-nojoy','-noupdates','-nosound','-window','-width','1280','-height','720','+set','cfg_save_auto','0','+set','log_enable','1','+set','log_name','look-fps','+exec',cfg.name]
if opt.engine_profile:args[0]=str(ROOT/'fteqw-hitch-profile.exe')
env=dict(os.environ,PATH='C:/msys64/mingw64/bin;'+os.environ.get('PATH',''))
with (OUT/'stdout.log').open('w') as f:
 p=subprocess.Popen(args,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
 try:p.wait(timeout=105)
 except subprocess.TimeoutExpired:p.kill();p.wait()
text=log.read_text(errors='replace');(OUT/'runtime.log').write_text(text)
if opt.engine_profile and (ROOT/'frame-profile.csv').exists():(ROOT/'frame-profile.csv').replace(OUT/'engine-frames.csv')
assert p.returncode==0 and 'LOOK_FPS_CAPTURE_DONE' in text,text[-2000:]
assert 'LOOK_PERF_PASS:' in text, 'Native performance regression checks did not pass.'
if opt.engine_profile:assert (OUT/'engine-frames.csv').exists(), 'Engine profiling did not flush a capture.'
rows=list(csv.DictReader((ROOT/'base/data/look-fps.csv').open()));result={}
(OUT/'conditions.json').write_text(json.dumps(vars(opt),indent=2))
names=['still_before','physical_mouse','still_after'] if opt.physical else ['idle','mouse_callback','turning','turning_mouse','idle_after']
if opt.isolate:names=['fighting','paused','paused_no_entities','paused_no_world','paused_neither','paused_restored','fighting_restored']
if opt.combat:names=['fighting','no_onion','onion_restored','no_entities','entities_restored','no_world','world_restored']
for phase,name in enumerate(names):
 selected=rows and [r for r in rows if int(float(r['phase']))==phase][(120 if opt.isolate else 10):]
 result[name]={}
 result[name]['mouse_events']=sum(float(r['mouse_events']) for r in selected)
 result[name]['focus_values']=sorted(set(r['focus'] for r in selected))
 result[name]['yaw_range']=[min(float(r['yaw']) for r in selected),max(float(r['yaw']) for r in selected)]
 result[name]['alive_frames']=sum(float(r['health'])>0 for r in selected)
 result[name]['frames']=len(selected)
 for key in ['frame_ms','draw_ms','input_ms']:
  v=sorted(float(r[key]) for r in selected);result[name][key]={'mean':round(statistics.mean(v),4),'p95':round(v[int(len(v)*.95)],4),'max':round(max(v),4)}
print(json.dumps(result,indent=2));(OUT/'summary.json').write_text(json.dumps(result,indent=2));(OUT/'frames.csv').write_bytes((ROOT/'base/data/look-fps.csv').read_bytes())
cfg.unlink()

print("Capture saved:",OUT)
if not opt.physical and not opt.isolate:
 assert result['turning']['yaw_range'][1]-result['turning']['yaw_range'][0]>30, 'Invalid turning capture: camera did not rotate.'
if opt.arch:
 assert all(v['alive_frames']==v['frames'] for v in result.values()), 'Capture includes death/spectator time; do not compare it as continuous gameplay.'
