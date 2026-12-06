"""Render actual IQM / GLSL through FTE and check both player color channels."""
from pathlib import Path
import os, subprocess, tempfile, re, json, shutil
from PIL import Image
import numpy as np

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'Tools/smash-animator/output'
BUILD=ROOT/'worldsrc/build/joker-gradient'

def reference_grade(base, vivid_opacity=.10, hue_opacity=.25):
    vivid=np.stack([np.zeros(base.shape[:-1]),np.minimum(1,base[...,1]/(2*(1-193/255))),np.ones(base.shape[:-1])],-1)
    base=(1-vivid_opacity)*base+vivid_opacity*vivid
    lum_weights=np.array([.30,.59,.11])
    saturation=base.max(-1)-base.min(-1)
    hue=saturation[...,None]*np.array([0,193/255,1])
    lum=(base*lum_weights).sum(-1)
    hue+=(lum-(hue*lum_weights).sum(-1))[...,None]
    lo=hue.min(-1);hi=hue.max(-1)
    m=lo<0
    hue[m]=lum[m,None]+(hue[m]-lum[m,None])*lum[m,None]/np.maximum(lum[m]-lo[m],.00001)[:,None]
    m=hi>1
    hue[m]=lum[m,None]+(hue[m]-lum[m,None])*(1-lum[m,None])/np.maximum(hi[m]-lum[m],.00001)[:,None]
    return (1-hue_opacity)*base+hue_opacity*hue

def verify_images():
    # Original reference images used 33% for both layers, before tuning.
    reference=reference_grade(np.array([[70,76,86],[180,50,0]],float)/255,.33,.33)*255
    assert np.max(abs(reference-np.array([[44,104,138],[100,76,91]])))<2
    reports=[]
    for name in ['challenger_colors','challenger_swapped','challenger_stock','challenger_gradient']:
        image=np.asarray(Image.open(OUT/(name+'.png')).convert('RGB'),dtype=float)/255
        normal=image[:450];graded=image[500:950];background=image[0,0]
        expected=normal
        for i,hero in enumerate(['Collier','Vagrant','Archstiletto','Juliet']):
            sl=slice(i*400,(i+1)*400)
            mask=np.any(normal[:,sl]!=background,2)
            assert mask.sum()>2000,(name,hero,'model not rendered')
            assert np.count_nonzero(mask!=np.any(graded[:,sl]!=background,2))<30,(name,hero,'silhouette changed')
            error=np.abs(expected[:,sl]-graded[:,sl])[mask]*255
            p99=float(np.percentile(error,99))
            assert p99<2,(name,hero,'does not match ordinary #2F3FB7 Secondary rendering',p99)
            reports.append({'image':name,'hero':hero,'99th_percentile_channel_error':p99})
    reference=np.asarray(Image.open(OUT/'challenger_actual_team.png')).astype(int)[0:450]
    forced=np.asarray(Image.open(OUT/'challenger_colors.png')).astype(int)[500:950]
    for i,hero in enumerate(['Collier','Vagrant','Archstiletto','Juliet']):
        error=abs(reference[:,i*400:(i+1)*400]-forced[:,i*400:(i+1)*400])
        assert np.count_nonzero(error>2)<100,(hero,'forced Secondary differs from actual team-color userinfo',int(np.count_nonzero(error>2)))
    a=np.asarray(Image.open(OUT/'challenger_colors.png')).astype(int)[500:950]
    b=np.asarray(Image.open(OUT/'challenger_swapped.png')).astype(int)[500:950]
    assert np.count_nonzero(np.max(abs(a-b),2)>20)>10000,'Primary player color stopped responding'
    (OUT/'challenger-render-report.json').write_text(json.dumps(reports,indent=2))

def main():
    BUILD.mkdir(parents=True,exist_ok=True); OUT.mkdir(parents=True,exist_ok=True)
    srcdir=ROOT/'base/src/client'
    source=(srcdir/'progs.src').read_text().replace('#endlist','../../../Tools/tests/challenger_colors.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix='jg_',dir=srcdir,delete=False) as f:
        f.write(source); src=Path(f.name)
    try:
        result=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',src.name,'-o',str(ROOT/'base/maps/challenger_colors.dat')],cwd=srcdir,capture_output=True,text=True)
        (BUILD/'compile.log').write_text(result.stdout+result.stderr); result.check_returncode()
    finally: src.unlink()
    for name in ['challenger_colors.png','challenger_stock.png','challenger_colors.log']:
        (ROOT/'base'/name).unlink(missing_ok=True)
    args=[os.environ.get('FTE_TEST_ENGINE',str(ROOT/'fteqw64.exe')),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome',
          '-window','-nojoy','-nomouse','-nosound','-width','1600','-height','1000','-port','0']
    settings={'cfg_save_auto':'0','sv_public':'0','net_enable':'0','webcore_hud':'0','webcore_menu_enabled':'0',
              'vfx_zoo_enabled':'0','g_gametype':'archstiletto','deathmatch':'1','sv_progs':'maps/ftew_framework.dat',
              'sv_csqc_progname':'maps/challenger_colors.dat','log_name':'challenger_colors','log_enable':'1',
              'con_notifytime':'0','cg_jokerGradient':'0','cg_killer7Cel':'1','vid_renderer':'gl','developer':'1','show_fps':'0','r_shadows':'2',
              'topcolor':'0xff2b00','bottomcolor':'0x00a7ff','vid_srgb':'0','gamma':'1','vid_gamma':'1','contrast':'1','vid_multisample':'0','bot_minClients':os.environ.get('FTE_TEST_BOTS','0'),'bot_autoReady':'0','bot_hero':'collier'}
    for k,v in settings.items(): args+=['+set',k,v]
    args+=['+map','arch_alley.ftew']
    env=os.environ.copy(); env['PATH']='C:/msys64/mingw64/bin;'+env.get('PATH','')
    startup=subprocess.STARTUPINFO(); startup.dwFlags=subprocess.STARTF_USESHOWWINDOW; startup.wShowWindow=0
    with (BUILD/'stdout.log').open('w') as f:
        process=subprocess.Popen(args,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,
                                 creationflags=subprocess.CREATE_NO_WINDOW,startupinfo=startup)
        try: process.wait(timeout=55)
        except subprocess.TimeoutExpired: process.kill(); process.wait(); raise
    log=(ROOT/'base/challenger_colors.log').read_text(errors='replace')
    assert process.returncode==0 and 'CHALLENGER_PREVIEW_PASS' in log,log[-5000:]
    assert 'GLSL compilation failed' not in log,log[-5000:]
    assert not re.search(r'(?im)^.*(?:error|failed|unable).*joker_gradient',log),log[-5000:]
    assert 'CHALLENGER_LIVE_PASS team=2 mode=archstiletto top=0xff2b00 bottom=0x00a7ff' in log
    assert 'CHALLENGER_TEAM_COLOR_PASS' in log
    if os.environ.get('FTE_TEST_BOTS'):
        assert 'CHALLENGER_REMOTE_PASS' in log,'Remote Challenger was not exercised'
    assert 'CHALLENGER_EXIT_PASS' in log and 'top=0x00a7ff bottom=0xff2b00' in log
    for name in ['challenger_actual_team.png','challenger_gameplay.png','challenger_colors.png','challenger_swapped.png','challenger_stock.png','challenger_gradient.png']:
        shutil.copy2(ROOT/'base'/name,OUT/name)
    verify_images()
    print('PASS: real challenger assignment, boss exclusion, player RGB retention and spectator role clearing.')

if __name__=='__main__': main()
