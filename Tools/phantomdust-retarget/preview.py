"""Compile and render the installed animations in an isolated FTE client."""
from pathlib import Path
import os,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[2]
BUILD=ROOT/'worldsrc/build/phantomdust-juliet'
source_dir=ROOT/'base/src/client'
source=(source_dir/'progs.src').read_text().replace('#endlist','../../../Tools/phantomdust-retarget/preview.qc\n#endlist')
with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix='pd_preview_',dir=source_dir,delete=False) as f:
    f.write(source);sp=Path(f.name)
try:
    r=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',sp.name,'-o',str(ROOT/'base/maps/juliet_phantomdust_preview.dat')],cwd=source_dir,capture_output=True,text=True)
    (BUILD/'preview-compile.log').write_text(r.stdout+r.stderr);r.check_returncode()
finally:sp.unlink()
args=[str(ROOT/'fteqw64.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-window','-nojoy','-nomouse','-nosound','-width','1500','-height','900','-port','0']
settings={'cfg_save_auto':'0','sv_public':'0','net_enable':'0','webcore_hud':'0','webcore_menu_enabled':'0','vfx_zoo_enabled':'0','g_gametype':'singleplayer','sv_progs':'maps/ftew_framework.dat','sv_csqc_progname':'maps/juliet_phantomdust_preview.dat','log_name':'juliet_phantomdust_preview','log_enable':'1','con_notifytime':'0','pd_preview_speed':'0.5'}
for k,v in settings.items():args+=['+set',k,v]
args+=['+map','arch_alley.ftew']
env=os.environ.copy();env['PATH']='C:/msys64/mingw64/bin;'+env.get('PATH','')
si=subprocess.STARTUPINFO();si.dwFlags=subprocess.STARTF_USESHOWWINDOW;si.wShowWindow=0
with (BUILD/'preview-stdout.log').open('w') as f:
    p=subprocess.Popen(args,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW,startupinfo=si)
    try:p.wait(timeout=60)
    except subprocess.TimeoutExpired:p.kill();p.wait();raise
log=(ROOT/'base/juliet_phantomdust_preview.log').read_text(errors='replace')
assert p.returncode==0 and 'PD_PREVIEW_PASS' in log,log[-2500:]
print('FTE preview passed')
