"""Two real clients: the observer sees a one-second label over a Groove Action caster."""
from pathlib import Path
import os, re, socket, subprocess, tempfile, time
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'worldsrc/build/groove_label/live'
OUT.mkdir(parents=True,exist_ok=True)
for kind,test in (('server','groove_label_live_server'),('client','groove_label_live_client')):
 directory=ROOT/('base/src/'+kind)
 source=(directory/'progs.src').read_text().replace('#endlist','../../../Tools/tests/'+test+'.qc\n#endlist')
 with tempfile.NamedTemporaryFile(mode='w',suffix='.src',dir=directory,delete=False) as f:
  f.write(source);path=Path(f.name)
 try:
  result=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',path.name,'-o',str(ROOT/('base/maps/groove_label_live_'+kind+'.dat'))],cwd=directory,capture_output=True,text=True)
  (OUT/(kind+'-compile.log')).write_text(result.stdout+result.stderr)
  assert result.returncode==0,result.stdout[-3000:]
 finally:path.unlink()
with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as s:
 s.bind(('127.0.0.1',0));port=s.getsockname()[1]
processes=[];streams=[]
try:
 for i,name in enumerate(['exLiveServer','exLiveA','exLiveB']):
  cfg=['cfg_save_auto 0','set webcore_menumap ""','set webcore_hud 1','set webcore_menu_enabled 0','set cl_webcore_arena_ui 0','set vfx_zoo_enabled 0','cl_maxfps 30','cl_idlefps 30','name '+name,'in 25 quit']
  if i==0:cfg+=['maxplayers 4','deathmatch 1','sv_public 0','sv_progs maps/groove_label_live_server.dat','sv_csqc_progname maps/groove_label_live_client.dat','set g_gametype deathmatch','set g_parallelPlay 0','map envtest']
  else:cfg+=['spectator 0','in 1 connect 127.0.0.1:'+str(port)]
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
  print('\n'.join(line for line in log.splitlines() if ('GROOVE_LABEL_' in line and 'GROOVE_LABEL_PASS' not in line)))
  assert not any(bad in log for bad in ('SV_Error','NULL function from qc','QC Exception')),log[-3000:]
  if name=='exLiveServer':
   announced=re.findall(r'GROOVE_LABEL_SERVER phase=(\d+) sequence=(\d+) kind=(\d+)',log)
   # One announcement per cast, tagged as Double Lasers.
   assert announced and all(phase==sequence and kind=='1' for phase,sequence,kind in announced),log[-3000:]
   continue
  shows=re.findall(r'GROOVE_LABEL_SHOW viewer=\S+ phase=\d+ text=(.+)',log)
  assert shows and all(text.strip()=='DOUBLE LASERS' for text in shows),log[-3000:]
  durations=[float(d) for d in re.findall(r'GROOVE_LABEL_HIDE viewer=\S+ phase=\d+ duration=([\d.]+)',log)]
  assert durations and all(0.95<=d<=1.1 for d in durations),durations
  drawn=re.findall(r'GROOVE_LABEL_DRAWN viewer=\S+ phase=\d+ drawn=(\d)',log)
  # Third person: the caster sees their own callout as well.
  assert drawn and all(flag=='1' for flag in drawn),drawn
 for shot in (ROOT/'base').glob('groove_label_exLive*.png'):shot.replace(OUT/shot.name)
 assert all(p.returncode==0 for p in processes)
 print('GROOVE_LABEL_LIVE_PASS: caster and observer both draw the label for one second per cast')
finally:
 for p in processes:
  if p.poll() is None:p.kill();p.wait()
 for s in streams:s.close()
