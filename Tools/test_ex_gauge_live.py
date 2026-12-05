"""Two real deathmatch clients, ordinary hero selection and gauge diagnostics."""
from pathlib import Path
import os, re, socket, subprocess, tempfile, time
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'worldsrc/build/ex_gauge/live'
OUT.mkdir(parents=True,exist_ok=True)
for kind in ('server','client'):
 directory=ROOT/('base/src/'+kind)
 source=(directory/'progs.src').read_text().replace('#endlist','../../../Tools/tests/ex_gauge_live_'+kind+'.qc\n#endlist')
 with tempfile.NamedTemporaryFile(mode='w',suffix='.src',dir=directory,delete=False) as f:
  f.write(source);path=Path(f.name)
 try:
  result=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',path.name,'-o',str(ROOT/('base/maps/ex_live_'+kind+'.dat'))],cwd=directory,capture_output=True,text=True)
  (OUT/(kind+'-compile.log')).write_text(result.stdout+result.stderr)
  assert result.returncode==0
 finally:path.unlink()
with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:
 s.bind(('127.0.0.1',0));port=s.getsockname()[1]
processes=[];streams=[]
try:
 for i,name in enumerate(['exLiveServer','exLiveA','exLiveB']):
  cfg=['cfg_save_auto 0','set webcore_menumap ""','set webcore_hud 1','set webcore_menu_enabled 0','set cl_webcore_arena_ui 0','set vfx_zoo_enabled 0','cl_maxfps 30','cl_idlefps 30','name '+name,'in 25 quit']
  if i==0:cfg+=['maxplayers 4','deathmatch 1','sv_public 0','sv_progs maps/ex_live_server.dat','sv_csqc_progname maps/ex_live_client.dat','set g_gametype deathmatch','set g_parallelPlay 0','map envtest']
  else:cfg+=['spectator 0','in 1 connect 127.0.0.1:'+str(port),'in 18 screenshot '+name+'.png']
  (ROOT/'base'/(name+'.cfg')).write_text('\n'.join(cfg)+'\n')
  (ROOT/'base'/(name+'.log')).unlink(missing_ok=True)
  args=[str(ROOT/('fteqw-world-server.exe' if i==0 else 'fteqw64.exe')),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-noupdates','-nojoy','-nosound','+set','cfg_save_auto','0','+set','log_enable','1','+set','log_name',name]
  args+=['-ip','127.0.0.1','-port',str(port)] if i==0 else ['-window','-width','960','-height','720','+set','vid_renderer','gl']
  args+=['+exec',name+'.cfg']
  stream=(OUT/(name+'.stdout')).open('w');streams.append(stream)
  processes.append(subprocess.Popen(args,cwd=ROOT,env=dict(os.environ,PATH='C:/msys64/mingw64/bin;'+os.environ['PATH']),stdout=stream,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW))
  time.sleep(1)
 for p in processes:p.wait(timeout=35)
 for name in ['exLiveServer','exLiveA','exLiveB']:
  log=(ROOT/'base'/(name+'.log')).read_text(errors='replace');(OUT/(name+'.log')).write_text(log)
  print(name)
  print('\n'.join(line for line in log.splitlines() if 'GAUGE_' in line))
  assert not any(bad in log for bad in ('SV_Error', 'NULL function from qc', 'QC Exception')), log[-3000:]
  if name != 'exLiveServer':
   samples=re.findall(r'GAUGE_CLIENT t=([\d.]+) ex=([\d.]+) max=100 groove=1 cvar=([\d.]+)',log)
   assert len(samples)>=3, (name,samples)
   samples=[tuple(map(float,row)) for row in samples]
   assert samples[-1][1]-samples[0][1]>4, (name,samples)
   assert all(abs(ex-cvar)<0.001 for _,ex,cvar in samples), (name,samples)
 assert all(p.returncode==0 for p in processes), [p.returncode for p in processes]
 print('EX_GAUGE_LIVE_PASS: both deathmatch clients receive increasing fractional EX and publish it to the HUD')
finally:
 for p in processes:
  if p.poll() is None:p.kill();p.wait()
 for s in streams:s.close()
