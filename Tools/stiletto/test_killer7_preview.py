"""Compile and render all four real hero models with the installed FTE engine."""
from pathlib import Path
import argparse
import os
import subprocess
import tempfile
import re

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'worldsrc/build/killer7'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--engine', default='fteqw64.exe')
    parser.add_argument('--fullbright', action='store_true',
        help='Render with r_fullbright 1; the built-in key light must still band.')
    args_ = parser.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    source_dir = ROOT / 'base/src/client'
    source = (source_dir / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/killer7_preview.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='k7_', dir=source_dir, delete=False) as f:
        f.write(source)
        source_path = Path(f.name)
    try:
        result = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', source_path.name,
            '-o', str(ROOT / 'base/maps/killer7_preview.dat')], cwd=source_dir, capture_output=True, text=True)
        (BUILD / 'preview-compile.log').write_text(result.stdout + result.stderr)
        result.check_returncode()
    finally:
        source_path.unlink()
    for name in ['killer7_preview.png', 'killer7_stock.png', 'killer7_preview.log']:
        (ROOT / 'base' / name).unlink(missing_ok=True)
    args = [str(ROOT / args_.engine), '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'),
        '-nohome', '-window', '-nojoy', '-nomouse', '-nosound', '-width', '1280', '-height', '720', '-port', '0']
    settings = {'cfg_save_auto': '0', 'sv_public': '0', 'net_enable': '0', 'webcore_hud': '0',
        'webcore_menu_enabled': '0', 'vfx_zoo_enabled': '0', 'g_gametype': 'singleplayer',
        'sv_progs': 'maps/ftew_framework.dat', 'sv_csqc_progname': 'maps/killer7_preview.dat',
        'log_name': 'killer7_preview', 'log_enable': '1', 'con_notifytime': '0',
        'cg_killer7Cel': '1', 'vid_renderer': 'gl', 'developer': '1', 'show_fps': '0',
        'r_shadows': '2'}
    if args_.fullbright:
        settings['r_fullbright'] = '1'
    for key, value in settings.items():
        args += ['+set', key, value]
    args += ['+map', 'arch_alley.ftew']
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    startup = subprocess.STARTUPINFO()
    startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = 0
    with (BUILD / 'preview-stdout.log').open('w') as out:
        process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=out, stderr=subprocess.STDOUT,
            creationflags=subprocess.CREATE_NO_WINDOW, startupinfo=startup)
        try:
            process.wait(timeout=55)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
            raise
    log = (ROOT / 'base/killer7_preview.log').read_text(errors='replace')
    assert process.returncode == 0 and 'KILLER7_PREVIEW_PASS' in log, log[-4000:]
    assert 'GLSL compilation failed' not in log
    assert not re.search(r'(?im)^.*(?:error|failed|unable).*killer7_skin', log), log[-4000:]
    for name in ['killer7_preview.png', 'killer7_stock.png']:
        assert (ROOT / 'base' / name).is_file(), name
    # Each hero must actually change, without changing its opaque silhouette.
    from PIL import Image, ImageChops
    cel = Image.open(ROOT / 'base/killer7_preview.png').convert('RGB')
    stock = Image.open(ROOT / 'base/killer7_stock.png').convert('RGB')
    assert cel.size == stock.size
    for i in range(4):
        box = (cel.width*i//4, 0, cel.width*(i+1)//4, cel.height-50)
        a, b = cel.crop(box), stock.crop(box)
        differences = list(ImageChops.difference(a,b).getdata())
        changed = sum(max(pixel) > 10 for pixel in differences)
        assert changed > 500, ('hero shading did not change', i, changed)
        # Background is flat and both captures use an identical frozen pose.
        # Losing pixels means alpha cutouts (hair, hat feathers) broke. The
        # forced material is double-sided for those cutouts, so a few hundred
        # interior back faces (inside the hunter's hat) may become visible.
        background = cel.getpixel((0,0))
        am = [pixel != background for pixel in a.getdata()]
        bm = [pixel != background for pixel in b.getdata()]
        lost = sum(1 for x,y in zip(am,bm) if not x and y)
        added = sum(1 for x,y in zip(am,bm) if x and not y)
        assert lost < 100, ('cutout silhouette lost pixels', i, lost)
        assert added < 1000, ('silhouette grew unexpectedly', i, added)
    print('Native four-hero preview passed. Inspect base/killer7_preview.png and killer7_stock.png.')


if __name__ == '__main__':
    main()
