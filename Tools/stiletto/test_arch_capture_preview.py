"""Render the capture hologram on the real arch_alley platform."""
from pathlib import Path
import os, subprocess, tempfile, shutil

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'worldsrc/build/arch-capture-preview'
BUILD=ROOT/'worldsrc/build/arch-capture-preview'

def main():
    BUILD.mkdir(parents=True,exist_ok=True); OUT.mkdir(parents=True,exist_ok=True)
    srcdir=ROOT/'base/src/client'
    source=(srcdir/'progs.src').read_text().replace('#endlist','../../../Tools/tests/arch_capture_preview.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix='capture_',dir=srcdir,delete=False) as f:
        f.write(source); src=Path(f.name)
    try:
        result=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',src.name,'-o',str(ROOT/'base/maps/arch_capture_preview.dat')],cwd=srcdir,capture_output=True,text=True)
        (BUILD/'compile.log').write_text(result.stdout+result.stderr); result.check_returncode()
    finally: src.unlink()
    for name in ['arch_capture_preview.png','arch_capture_preview.log']:
        (ROOT/'base'/name).unlink(missing_ok=True)
    args=[str(ROOT/'fteqw64.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome',
          '-window','-nojoy','-nomouse','-nosound','-width','1280','-height','720','-port','0']
    settings={'cfg_save_auto':'0','sv_public':'0','net_enable':'0','webcore_hud':'0','webcore_menu_enabled':'0',
              'vfx_zoo_enabled':'0','g_gametype':'archstiletto','sv_progs':'maps/ftew_framework.dat',
              'sv_csqc_progname':'maps/arch_capture_preview.dat','log_name':'arch_capture_preview','log_enable':'1',
              'con_notifytime':'0', 'bot_enable':'0', 'vid_renderer':'gl', 'developer':'0', 'show_fps':'0'}
    for k,v in settings.items(): args+=['+set',k,v]
    args+=['+map','arch_alley.ftew']
    env=os.environ.copy(); env['PATH']='C:/msys64/mingw64/bin;'+env.get('PATH','')
    startup=subprocess.STARTUPINFO(); startup.dwFlags=subprocess.STARTF_USESHOWWINDOW; startup.wShowWindow=0
    with (BUILD/'stdout.log').open('w') as f:
        process=subprocess.Popen(args,cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,
                                 creationflags=subprocess.CREATE_NO_WINDOW,startupinfo=startup)
        try: process.wait(timeout=55)
        except subprocess.TimeoutExpired: process.kill(); process.wait(); raise
    log=(ROOT/'base/arch_capture_preview.log').read_text(errors='replace')
    assert process.returncode==0 and 'ARCH_CAPTURE_PREVIEW_DONE' in log,log[-5000:]
    assert 'GLSL compilation failed' not in log,log[-5000:]
    for name in ['arch_capture_preview.png']:
        shutil.copy2(ROOT/'base'/name,OUT/name)
    print('Capture preview rendered.')

if __name__=='__main__': main()
