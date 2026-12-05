"""Render actual IQM / GLSL through FTE and check both player color channels."""
from pathlib import Path
import os, subprocess, tempfile, re, json, shutil
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'Tools/smash-animator/output'
BUILD=ROOT/'worldsrc/build/joker-gradient'

def main():
    BUILD.mkdir(parents=True,exist_ok=True); OUT.mkdir(parents=True,exist_ok=True)
    srcdir=ROOT/'base/src/client'
    source=(srcdir/'progs.src').read_text().replace('#endlist','../../../Tools/tests/joker_gradient_preview.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix='jg_',dir=srcdir,delete=False) as f:
        f.write(source); src=Path(f.name)
    try:
        result=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',src.name,'-o',str(ROOT/'base/maps/joker_gradient_preview.dat')],cwd=srcdir,capture_output=True,text=True)
        (BUILD/'compile.log').write_text(result.stdout+result.stderr); result.check_returncode()
    finally: src.unlink()
    for name in ['joker_gradient_preview.png','joker_gradient_stock.png','joker_gradient_preview.log']:
        (ROOT/'base'/name).unlink(missing_ok=True)
    args=[str(ROOT/'fteqw64.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome',
          '-window','-nojoy','-nomouse','-nosound','-width','1280','-height','720','-port','0']
    settings={'cfg_save_auto':'0','sv_public':'0','net_enable':'0','webcore_hud':'0','webcore_menu_enabled':'0',
              'vfx_zoo_enabled':'0','g_gametype':'singleplayer','sv_progs':'maps/ftew_framework.dat',
              'sv_csqc_progname':'maps/joker_gradient_preview.dat','log_name':'joker_gradient_preview','log_enable':'1',
              'con_notifytime':'0','cg_jokerGradient':'1','vid_renderer':'gl','developer':'1','show_fps':'0','r_shadows':'2',
              'topcolor':'4','bottomcolor':'13'}
    for k,v in settings.items(): args+=['+set',k,v]
    args+=['+map','arch_alley.ftew']
    env=os.environ.copy(); env['PATH']='C:/msys64/mingw64/bin;'+env.get('PATH','')
    startup=subprocess.STARTUPINFO(); startup.dwFlags=subprocess.STARTF_USESHOWWINDOW; startup.wShowWindow=0
    with (BUILD/'stdout.log').open('w') as f:
        process=subprocess.Popen(args,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,
                                 creationflags=subprocess.CREATE_NO_WINDOW,startupinfo=startup)
        try: process.wait(timeout=55)
        except subprocess.TimeoutExpired: process.kill(); process.wait(); raise
    log=(ROOT/'base/joker_gradient_preview.log').read_text(errors='replace')
    assert process.returncode==0 and 'JOKER_GRADIENT_PREVIEW_PASS' in log,log[-5000:]
    assert 'GLSL compilation failed' not in log,log[-5000:]
    assert not re.search(r'(?im)^.*(?:error|failed|unable).*joker_gradient',log),log[-5000:]
    for name in ['joker_gradient_preview.png','joker_gradient_stock.png']:
        shutil.copy2(ROOT/'base'/name,OUT/name)
    image=Image.open(OUT/'joker_gradient_preview.png').convert('RGB')
    stats=[]
    for i in range(2):
        pixels=list(image.crop((i*320,0,(i+1)*320,650)).getdata())
        red=sum(r>g*1.3 and r>b*1.3 and r>25 for r,g,b in pixels)
        blue=sum(b>r*1.3 and b>g*1.05 and b>25 for r,g,b in pixels)
        assert red>300 and blue>300,(i,red,blue)
        stats.append({'panel':i,'red_pixels':red,'blue_pixels':blue})
    assert abs(stats[0]['red_pixels']-stats[1]['blue_pixels'])<100
    assert abs(stats[0]['blue_pixels']-stats[1]['red_pixels'])<100
    background=image.getpixel((0,0))
    def brightness(y0,y1):
        pixels=[p for p in image.crop((640,y0,960,y1)).getdata() if p!=background]
        assert pixels
        return sum(sum(p)/3 for p in pixels)/len(pixels)
    assert brightness(140,210)>brightness(510,600)+25, 'Top-to-bottom gradient missing'
    stock=Image.open(OUT/'joker_gradient_stock.png').convert('RGB')
    am=[p!=background for p in image.crop((0,0,1280,650)).getdata()]
    bm=[p!=background for p in stock.crop((0,0,1280,650)).getdata()]
    assert sum(x!=y for x,y in zip(am,bm))<100, 'Cutout silhouette changed'
    (OUT/'joker-gradient-render-report.json').write_text(json.dumps(stats,indent=2))
    print('PASS: FTE compiled/rendered the gradient, both player colors are visible, shader state restored.',stats)

if __name__=='__main__': main()
