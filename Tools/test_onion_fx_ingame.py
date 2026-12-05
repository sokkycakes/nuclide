"""Verify real dash/stall inputs and visible echoes on a BSP map (Pillow required)."""
from pathlib import Path
import subprocess, os
root=Path(__file__).resolve().parents[1]
build=root/'worldsrc/build/onion_fx'
build.mkdir(parents=True, exist_ok=True)
cfg=['wait','volume 0','in 4 cmd selecthero hero_vagrant','in 5 poke_csqc g_uiDesktop.vguiWidget::__mm_bVisible=0','in 6 setang "15 0 0"','in 8 screenshot onion_ingame_before.png','in 10 +jump','in 10.06 -jump','in 10.12 +moveleft','in 10.25 +jump','in 10.32 screenshot onion_ingame_dash.png','in 10.34 -jump','in 10.5 screenshot onion_ingame_dash_late.png','in 10.6 -moveleft','in 12 +jump','in 12.06 -jump','in 12.25 +jump','in 12.32 screenshot onion_ingame_stall.png','in 12.34 -jump','in 12.42 screenshot onion_ingame_stall_late.png','in 14 echo ONION_INGAME_DONE','in 15 quit']
cfg = ['in %g %s' % (float(c.split(' ',2)[1])+8, c.split(' ',2)[2]) if c.startswith('in ') else c for c in cfg]
(root/'base/onion_ingame_test.cfg').write_text('\n'.join(cfg)+'\n')
args=[str(root/'fteqw64.exe'),'-basedir',str(root),'-manifest',str(root/'base.fmf'),'-nohome','-nojoy','-nosound','-window','-width','960','-height','540','-ip','127.0.0.1','-port','0']
settings={'cfg_save_auto':'0','sv_public':'0','net_enable':'0','webcore_hud':'0','webcore_menu_enabled':'0','vfx_zoo_enabled':'0','sv_progs':'maps/ftew_framework.dat','sv_csqc_progname':'maps/ftew_client.dat','g_gametype':'deathmatch','maxclients':'4','log_name':'onion_ingame_test','log_enable':'1','cg_onionFX':'1','cg_onionFX_debug':'1','con_notifytime':'0','show_fps':'0','pm_thirdPerson':'1','sv_cheats':'1','motdfile':'','cl_idlefps':'120','cl_maxfps':'120'}
for k,v in settings.items(): args+=['+set',k,v]
args+=['+setinfo','*hero','hero_vagrant','+map','envtest','+exec','onion_ingame_test.cfg']
log=root/'base/onion_ingame_test.log'
log.unlink(missing_ok=True)
for name in ('before','dash','dash_late','stall','stall_late'):
 (root/('base/onion_ingame_'+name+'.png')).unlink(missing_ok=True)
env=os.environ.copy();env['PATH']='C:/msys64/mingw64/bin;'+env.get('PATH','')
with (build/'ingame_stdout.log').open('w') as out:
 p=subprocess.Popen(args,cwd=root,env=env,stdout=out,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
 try:p.wait(timeout=35)
 except subprocess.TimeoutExpired:p.kill();p.wait()
s=log.read_text(errors='replace') if log.exists() else ''
(build/'ingame_runtime.log').write_text(s)
for line in s.splitlines():
 if any(k in line for k in ('ONION_','error','Error','Exception','underread')):print(line)
from PIL import Image

def pixels(name, kind):
    path = root / ('base/onion_ingame_' + name + '.png')
    if not path.exists():
        return 0
    (build / ('ingame_' + name + '.png')).write_bytes(path.read_bytes())
    with Image.open(path) as image:
        rgb = image.convert('RGB')
        if kind == 'dash':
            return sum(g > 90 and b > r * 1.3 and g > r * 1.3 for r,g,b in rgb.getdata())
        return sum(b > 90 and b > r * 1.1 and r > g * 1.1 for r,g,b in rgb.getdata())

counts = {kind: max(pixels(kind, kind), pixels(kind + '_late', kind)) for kind in ('dash','stall')}
passed = (p.returncode == 0 and 'ONION_INGAME_DONE' in s and
          s.count('kind=1') == 1 and s.count('kind=2') == 1 and
          not any(x in s for x in ('QC Exception', 'underread', 'SV_Error')) and
          counts['dash'] > pixels('before', 'dash') + 100 and
          counts['stall'] > pixels('before', 'stall') + 100)
print('PASS' if passed else 'FAIL', 'real inputs and BSP visibility:', counts)
raise SystemExit(0 if passed else 1)
