"""Exercise the real hero spawn and userinfo color path in a local FTE session."""
from pathlib import Path
import os, subprocess, tempfile, shutil, json, argparse
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'worldsrc/build/joker-gradient'
OUT = ROOT / 'Tools/smash-animator/output/hero-colors'
HERO = None

def verify_images():
    images = {}
    for suffix in ('gameplay', 'colors', 'swapped', 'uncel'):
        name = 'hero_live_' + suffix + '.png'
        shutil.copy2(ROOT/'base'/name, OUT/(HERO+'_'+name))
        images[suffix] = np.asarray(Image.open(OUT/(HERO+'_'+name)).convert('RGB')).astype(float)
    a, b, flat = [images[key][:650] for key in ('colors', 'swapped', 'uncel')]
    def masks(im):
        r, g, blue = im[...,0], im[...,1], im[...,2]
        return (r > blue*1.5) & (r > g*1.5) & (r > 20), (blue > r*1.5) & (g > r*1.5) & (blue > 20)
    ar, ab = masks(a)
    br, bb = masks(b)
    assert min(ar.sum(), ab.sum(), br.sum(), bb.sum()) > 1000, 'Both color channels must be visible'
    # The same real player's exact regions swap colors after changing userinfo cvars.
    assert (ar & bb).sum()/ar.sum() > .95 and (ab & br).sum()/ab.sum() > .95, 'Player color regions did not swap'
    background = a[0,0]
    silhouettes = [np.any(im != background, axis=2) for im in (a,b,flat)]
    assert np.count_nonzero(silhouettes[0] != silhouettes[1]) < 30, 'Color changes affected the silhouette'
    assert np.count_nonzero(silhouettes[1] != silhouettes[2]) < 30, 'Cel shader affected the silhouette'
    neutral = flat[:,427:853]
    def brightness(y0,y1):
        crop = neutral[y0:y1]
        return float(crop[np.any(crop != background, axis=2)].mean())
    ys=np.where(np.any(neutral!=background,axis=2))[0]; top,bottom=int(ys.min()),int(ys.max()); span=bottom-top
    assert brightness(top,top+span//5) > brightness(bottom-span//5,bottom)+25, 'Baked gradient missing with cel shader disabled'
    assert np.count_nonzero(np.max(abs(b-flat), axis=2)>15) > 10000, 'Cel shading did not change the model'
    report = {'real_player_colormap':1, 'rgb_channels_swap':True, 'cel_shading_changes_pixels':int(np.count_nonzero(np.max(abs(b-flat),axis=2)>15)),
              'neutral_top_brightness':brightness(top,top+span//5), 'neutral_bottom_brightness':brightness(bottom-span//5,bottom), 'silhouette_preserved':True}
    (OUT/(HERO+'-render-report.json')).write_text(json.dumps(report,indent=2))
    print('PASS:', report)

def main():
    global HERO
    parser=argparse.ArgumentParser()
    parser.add_argument('hero',choices=['collier','archstiletto','juliet'])
    HERO=parser.parse_args().hero
    model,frame={'collier':('models/player/jennifer2/jennifer2.mdl',1),'archstiletto':('models/player/mhp3_hunter.iqm',0),'juliet':('models/player/damus.iqm',2)}[HERO]
    OUT.mkdir(parents=True,exist_ok=True)
    BUILD.mkdir(parents=True, exist_ok=True)
    srcdir = ROOT / 'base/src/client'
    source = (srcdir/'progs.src').read_text().replace('#endlist', '../../../Tools/tests/hero_live_colors.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='jl_', dir=srcdir, delete=False) as f:
        f.write(source)
        src = Path(f.name)
    try:
        result = subprocess.run([str(ROOT/'fteqcc.exe'), '-srcfile', src.name, '-o', str(ROOT/'base/maps/hero_live_colors.dat')], cwd=srcdir, capture_output=True, text=True)
        (BUILD/'live-compile.log').write_text(result.stdout + result.stderr)
        result.check_returncode()
    finally:
        src.unlink()
    (ROOT/'base/hero_live_colors.log').unlink(missing_ok=True)
    for suffix in ('gameplay', 'colors', 'swapped', 'uncel'):
        (ROOT/'base'/('hero_live_'+suffix+'.png')).unlink(missing_ok=True)
    args = [str(ROOT/'fteqw64.exe'), '-basedir', str(ROOT), '-manifest', str(ROOT/'base.fmf'), '-nohome',
            '-window', '-nojoy', '-nomouse', '-nosound', '-width', '1280', '-height', '720', '-port', '0']
    settings = {'cfg_save_auto':'0', 'sv_public':'0', 'net_enable':'0', 'webcore_hud':'0', 'webcore_menu_enabled':'0',
                'vfx_zoo_enabled':'0', 'g_gametype':'deathmatch', 'deathmatch':'1', 'sv_progs':'maps/ftew_framework.dat',
                'sv_csqc_progname':'maps/hero_live_colors.dat', 'log_name':'hero_live_colors', 'log_enable':'1',
                'con_notifytime':'0', 'cg_jokerGradient':'0', 'cg_killer7Cel':'1', 'vid_renderer':'gl', 'developer':'1',
                'show_fps':'0', 'r_shadows':'2', 'hero_color_test_model':model, 'hero_color_test_hero':'hero_'+HERO, 'hero_color_test_frame':str(frame), 'hero_color_test_distance':'270' if HERO=='archstiletto' else '215'}
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'arch_alley.ftew']
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    startup = subprocess.STARTUPINFO()
    startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = 0
    with (BUILD/'live-stdout.log').open('w') as f:
        process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=f, stderr=subprocess.STDOUT,
                                   creationflags=subprocess.CREATE_NO_WINDOW, startupinfo=startup)
        try:
            process.wait(timeout=55)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
            raise
    log = (ROOT/'base/hero_live_colors.log').read_text(errors='replace')
    print('\n'.join(line for line in log.splitlines() if any(s in line for s in ['HERO_LIVE', 'Bad user command', 'Now playing', 'ERROR', 'Error'])))
    assert process.returncode == 0 and 'HERO_LIVE_DONE' in log, log[-5000:]
    assert ('model='+model+' top=0xff2b00 bottom=0x00a7ff') in log
    assert 'HERO_LIVE_SWAPPED colormap=1 top=0x00a7ff bottom=0xff2b00' in log
    assert 'GLSL compilation failed' not in log
    verify_images()

if __name__ == '__main__':
    main()
