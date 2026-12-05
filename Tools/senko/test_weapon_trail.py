"""Recoverable local tests: original geometry, native views and real melee replication."""
from pathlib import Path
import os, subprocess, tempfile, re, time
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'worldsrc/build/senko-trails'
ENV=os.environ.copy()
ENV['PATH']='C:/msys64/mingw64/bin;'+ENV.get('PATH','')

def run_pair(prefix):
    OUT.mkdir(parents=True,exist_ok=True)
    for side in ('client','server'):
        folder=ROOT/'base/src'/side
        source=(folder/'progs.src').read_text().replace('#endlist',f'../../../Tools/tests/{prefix}_{side}.qc\n#endlist')
        with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix=prefix+'_',dir=folder,delete=False) as f:
            f.write(source);path=Path(f.name)
        try:
            r=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',path.name,'-o',str(ROOT/f'base/maps/{prefix}_{side}.dat')],cwd=folder,env=ENV,capture_output=True,text=True)
            (OUT/f'{prefix}_{side}_compile.log').write_text(r.stdout+r.stderr)
            if r.returncode: raise RuntimeError((r.stdout+r.stderr)[-5000:])
        finally: path.unlink()
    args=[str(ROOT/'fteqw64.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-nojoy','-nomouse','-nosound','-window','-width','1280','-height','800','-ip','127.0.0.1','-port','0']
    settings={'cfg_save_auto':'0','sv_public':'0','net_enable':'0','webcore_hud':'0','webcore_menu_enabled':'0','vfx_zoo_enabled':'0','g_gametype':'singleplayer','sv_progs':f'maps/{prefix}_server.dat','sv_csqc_progname':f'maps/{prefix}_client.dat','log_name':prefix+'_native','log_enable':'1','motdfile':'','vid_renderer':'gl','r_clear':'1','con_notifytime':'0','cg_axeTrail':'1','cg_senkoWeaponTrail_style':'1','pm_thirdPerson':'0','cg_killer7Cel':'0'}
    for k,v in settings.items(): args+=['+set',k,v]
    args+=['+setinfo','*hero','hero_collier' if prefix=='senko_weapon' else 'hero_archstiletto','+map','envtest']
    startup=subprocess.STARTUPINFO();startup.dwFlags|=subprocess.STARTF_USESHOWWINDOW;startup.wShowWindow=0
    log=ROOT/f'base/{prefix}_native.log';log.unlink(missing_ok=True)
    with (OUT/f'{prefix}_stdout.log').open('w') as f:
        p=subprocess.Popen(args,cwd=ROOT,env=ENV,stdout=f,stderr=subprocess.STDOUT,startupinfo=startup,creationflags=subprocess.CREATE_NO_WINDOW)
        deadline=time.monotonic()+45
        while p.poll() is None and time.monotonic()<deadline:
            if log.exists() and re.search(r'FAIL:|QC Exception|NULL function',log.read_text(errors='replace')):
                p.kill();break
            time.sleep(0.2)
        if p.poll() is None: p.kill()
        p.wait()
    result=log.read_text(errors='replace') if log.exists() else ''
    (OUT/f'{prefix}_runtime.log').write_text(result)
    marker='SENKO_WEAPON_PASS:' if prefix=='senko_weapon' else 'AXE_TRAIL_PASS:'
    assert p.returncode==0 and marker in result and not re.search(r'FAIL:|QC Exception|NULL function',result),result[-7000:]
    print('\n'.join(line for line in result.splitlines() if ('SENKO_WEAPON_' if prefix=='senko_weapon' else 'AXE_TRAIL_') in line))

if __name__=='__main__':
    run_pair('senko_weapon')
    im=Image.open(ROOT/'base/senko_weapon_preview.png').convert('RGB')
    im.save(OUT/'preview.png')
    for hero in range(2):
        for view in range(2):
            pixels=im.crop((hero*640,view*400+24,hero*640+638,view*400+398))
            blue=sum(1 for r,g,b in pixels.getdata() if b>g+15 and b>r+15 and b>60)
            assert blue>100,f'Missing Senko blade pixels for hero {hero}, view {view}: {blue}'
    run_pair('dirge_axe')
    material=(ROOT/'base/textures/vfx/senko_weapon/trail.mat').read_text()
    assert 'depthhack' not in material and 'depthFunc always' not in material
    print('PASS: both heroes render the original blue blade/afterimage in world and first-person views; real networked melee and existing Arch trail pass.')
