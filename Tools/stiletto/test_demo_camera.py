from pathlib import Path
import subprocess,tempfile,time,shutil,re,json,math
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'worldsrc/build/demo-camera';OUT.mkdir(exist_ok=True,parents=True)
addon=ROOT/'base/csaddon.dat'
production=addon.read_bytes()
source=ROOT/'src/client/_demo_camera_test.src'
source.write_text((ROOT/'src/client/demo_camera.src').read_text().replace('#endlist','../../Tools/tests/demo_camera.qc\n#endlist'))
proc=None
try:
 r=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',source.name,'-o',str(OUT/'test.dat')],cwd=source.parent,capture_output=True)
 (OUT/'compile.log').write_bytes(r.stdout+r.stderr);assert r.returncode==0
 shutil.copyfile(OUT/'test.dat',str(addon)+'.tmp');Path(str(addon)+'.tmp').replace(addon)
 actions=['cfg_save_auto 0','log_enable 1','log_name demo_camera_regression','cl_maxfps 60','cl_idlefps 60','set webcore_menumap ""','set webcore_menu_enabled 0','set webcore_hud 0','bind w +forward','bind SPACE +jump','playdemo test01-animations-fixed.qwd.gz','in 5 demo_jump 20','in 7 demo_freecam 1','in 8 demo_camera_test 0 119 119','in 10 demo_camera_test 1 119 119','in 10 demo_camera_test 2 80 -30','in 11 demo_camera_test 0 32 32','in 12 demo_camera_test 1 32 32','in 14 demo_freecam 0','in 17 quit']
 for i in range(8,17):actions.append(f'in {i+.5} coredump_csqc')
 cfg=ROOT/'base/_demo_camera_test.cfg';cfg.write_text('\n'.join(actions)+'\n')
 core=ROOT/'base/csqccore.txt';last=core.stat().st_mtime_ns if core.exists() else None
 proc=subprocess.Popen([str(ROOT/'fteqw64.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-noupdates','-window','-width','960','-height','720','-nosound','-nojoy','+exec',cfg.name],cwd=OUT,stdout=subprocess.DEVNULL,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
 end=time.monotonic()+45;rows=[]
 while proc.poll() is None and time.monotonic()<end:
  if core.exists() and core.stat().st_mtime_ns!=last:
   last=core.stat().st_mtime_ns;data=core.read_text(errors='replace');(OUT/f'{len(rows)}.core').write_text(data)
   rows.append(dict(re.findall(r'^"(demoCamera[^"]+)" "(.*)"$',data,re.M)))
  time.sleep(.1)
 assert proc.poll()==0
 log=(ROOT/'base/demo_camera_regression.log').read_text(errors='replace');(OUT/'engine.log').write_text(log)
 active=[r for r in rows if r.get('demoCameraEnabled')=='1']
 pos=lambda r:tuple(map(float,r['demoCameraOrigin'].split()))
 positions=[pos(r) for r in active]
 checks={
 'input_consumed_by_engine':len(re.findall(r'CAMERA_INPUT .* handled=1$',log,re.M))==5,
 'input_callback_moves_forward':bool(re.search(r'CAMERA_INPUT type=0 x=119 forward=1',log)),
 'key_release_stops_forward':bool(re.search(r'CAMERA_INPUT type=1 x=119 forward=0',log)),
 'input_callback_moves_up':bool(re.search(r'CAMERA_INPUT type=0 x=32 forward=0 up=1',log)),
 'mouse_turns_camera':len({r.get('demoCameraAngles') for r in active})>1,
 'horizontal_flight':len({p[:2] for p in positions})>=2,
 'vertical_flight':len({p[2] for p in positions})>=3,
 'stays_detached_when_idle':len(positions)>=6 and math.dist(positions[-1],positions[-2])<.01,
 'returns_to_recorded_view':bool(rows) and rows[-1].get('demoCameraEnabled')=='0',
 'no_errors':not any(s in log for s in ['QC Exception','NULL function','Host_EndGame','Illegible server message']),
 }
 result={'ok':all(checks.values()),'checks':checks,'samples':rows};(OUT/'result.json').write_text(json.dumps(result,indent=2));print(json.dumps(checks,indent=2));assert result['ok']
finally:
 if proc is not None and proc.poll() is None:proc.kill();proc.wait()
 Path(str(addon)+'.tmp').write_bytes(production);Path(str(addon)+'.tmp').replace(addon)
 source.unlink(missing_ok=True)
 (ROOT/'base/_demo_camera_test.cfg').unlink(missing_ok=True)
