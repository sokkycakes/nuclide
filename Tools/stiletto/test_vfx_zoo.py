"""Capture native FTEW effects, including an emission off/on comparison."""
from pathlib import Path
import os, subprocess, json
from PIL import Image, ImageChops, ImageStat, ImageDraw
ROOT=Path(__file__).resolve().parents[2]
BUILD=ROOT/'worldsrc/build/vfx_zoo'
BUILD.mkdir(parents=True,exist_ok=True)
shots=[]
cfg=['wait','volume 0','r_particledesc "classic"','r_part_density 1','r_part_maxparticles 16384','r_shadow_realtime_dlight 1','r_coronas 0','show_fps 0','con_notifytime 0','in 1 set vfx_zoo_view 0']
def command(t,text): cfg.append('in %g %s'%(t,text))
def shot(t,name):
    command(t,'screenshot ftew_zoo_'+name+'.png');shots.append(name)
    (ROOT/'base'/('ftew_zoo_'+name+'.png')).unlink(missing_ok=True)
shot(8,'overview')
command(9,'set vfx_zoo_view 1')
for i in range(23):shot(9.5+i*.22,'explosion_'+str(i))
command(15,'set vfx_zoo_view 2');shot(17,'energy');shot(18,'energy_b')
command(19,'set vfx_zoo_view 3')
for i in range(6):shot(21+i*.22,'impact_'+str(i))
command(23,'set vfx_zoo_view 4');shot(25,'fire');shot(26,'fire_b')
command(27,'set vfx_zoo_enabled 0');shot(32,'fire_off')
command(33,'set vfx_zoo_enabled 1');shot(35,'fire_restart')
command(36,'echo VFX_ZOO_TEST_DONE');command(37,'quit')
(ROOT/'base/ftew_zoo_test.cfg').write_text('\n'.join(cfg)+'\n')
log=ROOT/'base/ftew_zoo_test.log';log.unlink(missing_ok=True)
env=os.environ.copy();env['PATH']='C:/msys64/mingw64/bin;'+env.get('PATH','')
cmd=[str(ROOT/'fteqw-world.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-window','-nojoy','-nomouse','-nosound','-width','1280','-height','720']
for k,v in [('cfg_save_auto','0'),('log_name','ftew_zoo_test'),('log_enable','1'),('webcore_hud','0'),('webcore_menu_enabled','1'),('pm_thirdPerson','0'),('r_showViewModels','1'),('sv_public','0'),('maxclients','4'),('g_gametype','singleplayer'),('sv_progs','maps/ftew_framework.dat'),('sv_csqc_progname','maps/ftew_client.dat')]:cmd+=['+set',k,v]
cmd+=['+map','vfx_zoo.ftew','+exec','ftew_zoo_test.cfg']
with (BUILD/'stdout.log').open('w') as out:
    p=subprocess.Popen(cmd,env=env,cwd=ROOT,stdout=out,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
    try:code=p.wait(timeout=65)
    except subprocess.TimeoutExpired:p.kill();p.wait();code=-1
text=log.read_text(errors='replace') if log.exists() else ''
(BUILD/'runtime.log').write_text(text)
images={}
for name in shots:
    path=ROOT/'base'/('ftew_zoo_'+name+'.png')
    if path.exists():
        with Image.open(path) as im:images[name]=im.convert('RGB')
        images[name].save(BUILD/(name+'.png'))
def warmth(im):
    return sum(1 for r,g,b in im.crop((450,230,830,375)).getdata() if r>100 and r>g*1.25 and g>b*1.4)
selection={}
for label,prefix in [('Explosion','explosion_'),('Charge orb','energy'),('Bullet impact','impact_'),('Fire','fire')]:
    candidates=[(name,im) for name,im in images.items() if name.startswith(prefix) and name not in ('fire_off','fire_restart')]
    if candidates:selection[label]=max(candidates,key=lambda item:warmth(item[1]))[1]
sheet=Image.new('RGB',(1280,780),(10,13,18));d=ImageDraw.Draw(sheet)
for i,(name,im) in enumerate(selection.items()):
    x,y=(i%2)*640,(i//2)*390
    sheet.paste(im.resize((640,360)),(x,y+25));d.text((x+12,y+6),name,fill='white')
sheet.save(BUILD/'contact_sheet.jpg')
delta=0
if 'fire_off' in images and 'fire_restart' in images:
    delta=sum(ImageStat.Stat(ImageChops.difference(images['fire_off'],images['fire_restart']).crop((450,220,830,560))).mean)
explosion_pixels=warmth(selection['Explosion']) if 'Explosion' in selection else 0
passed=code==0 and len(images)==len(shots) and 'VFX_ZOO_TEST_DONE' in text and 'emitters=4' in text and 'view=4' in text and delta>1 and explosion_pixels>20
result={'ok':passed,'exit':code,'captures':len(images),'explosion_bright_pixels':explosion_pixels,'fire_off_on_difference':delta}
(BUILD/'result.json').write_text(json.dumps(result,indent=2));print(json.dumps(result))
raise SystemExit(0 if passed else 1)
