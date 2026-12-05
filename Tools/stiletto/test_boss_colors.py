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
    source=(srcdir/'progs.src').read_text().replace('#endlist','../../../Tools/tests/boss_color_preview.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix='jg_',dir=srcdir,delete=False) as f:
        f.write(source); src=Path(f.name)
    try:
        result=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',src.name,'-o',str(ROOT/'base/maps/boss_color_preview.dat')],cwd=srcdir,capture_output=True,text=True)
        (BUILD/'compile.log').write_text(result.stdout+result.stderr); result.check_returncode()
    finally: src.unlink()
    for name in ['boss_color_preview.png','boss_color_stock.png','boss_color_preview.log']:
        (ROOT/'base'/name).unlink(missing_ok=True)
    args=[os.environ.get('FTE_TEST_ENGINE',str(ROOT/'fteqw64.exe')),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome',
          '-window','-nojoy','-nomouse','-nosound','-width','1280','-height','720','-port','0']
    settings={'cfg_save_auto':'0','sv_public':'0','net_enable':'0','webcore_hud':'0','webcore_menu_enabled':'0',
              'vfx_zoo_enabled':'0','g_gametype':'singleplayer','sv_progs':'maps/ftew_framework.dat',
              'sv_csqc_progname':'maps/boss_color_preview.dat','log_name':'boss_color_preview','log_enable':'1',
              'con_notifytime':'0','cg_jokerGradient':'0','cg_killer7Cel':'1','vid_renderer':'gl','developer':'1','show_fps':'0','r_shadows':'2',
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
    log=(ROOT/'base/boss_color_preview.log').read_text(errors='replace')
    assert process.returncode==0 and 'BOSS_COLOR_PREVIEW_PASS' in log,log[-5000:]
    assert 'GLSL compilation failed' not in log,log[-5000:]
    assert not re.search(r'(?im)^.*(?:error|failed|unable).*(?:joker_gradient|killer7_skin|arch_boss_cel)',log),log[-5000:]
    for name in ['boss_color_preview.png','boss_color_stock.png']:
        shutil.copy2(ROOT/'base'/name,OUT/name)
    import numpy as np
    for name in ['boss_color_preview.png','boss_color_stock.png']:
        rgb=np.asarray(Image.open(OUT/name).convert('RGB')).astype(int)[:650]
        a,b,c=[rgb[:,i*320:(i+1)*320] for i in range(3)]
        # Separate viewport origins can round a few filtered texels by one byte.
        assert np.abs(a-b).max()<=1 and np.abs(a-c).max()<=1, 'Boss changed with player color'
        pixels=a[np.any(a!=a[0,0],axis=2)]
        assert len(pixels)>10000, 'Boss model is missing'
        chroma=pixels.max(1)-pixels.min(1)
        if name=='boss_color_preview.png':
            red=(pixels[:,0]>pixels[:,1]+25)&(pixels[:,0]>pixels[:,2]+25)
            assert red.sum()>500, 'Boss cel shadows are not red'
            assert (chroma<=1).sum()>10000, 'Boss lost its charcoal lit surfaces'
            assert pixels[chroma<=1].max()<130, 'Boss lit surfaces are not dark gray'
            assert np.all(pixels[:,0]>=pixels[:,1]) and np.max(np.abs(pixels[:,1]-pixels[:,2]))<=1, 'Boss gained a non-red tint'
        else:
            assert pixels.max()<130, 'Boss stock material is not dark gray'
            assert chroma.max()<=1, 'Boss stock material has a color tint'
        regular=rgb[:,960:]
        assert np.count_nonzero(regular.max(2)-regular.min(2)>30)>5000, 'Regular Arch lost player colors'
    print('PASS: boss has charcoal lit surfaces and red cel shadows, independent of player colors; stock boss stays charcoal and regular Arch retains colors.')

if __name__=='__main__': main()
