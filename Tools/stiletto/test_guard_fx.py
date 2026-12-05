"""Exercise real +hero_guard input and native rendered Paige shields."""
from pathlib import Path
import argparse
import json
import os
import subprocess
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser()
parser.add_argument('--installed-map', help='Test fteqw64 with normal game settings on this map')
parser.add_argument('--depletion', action='store_true', help='Drain guard HP with real damage while holding guard')
options = parser.parse_args()
if options.depletion and not options.installed_map:
    parser.error('--depletion requires --installed-map')
BUILD = ROOT / ('worldsrc/build/paige_plot_armor/installed' if options.installed_map else 'worldsrc/build/paige_plot_armor')
if options.depletion:
    BUILD = BUILD / 'depletion'
BUILD.mkdir(parents=True, exist_ok=True)
shots = []
cfg = ['wait', 'volume 0', 'r_particledesc classic', 'show_fps 0', 'con_notifytime 0',
       'set cg_guardFX_debug 1', 'set hero_actions_debug 1', 'in 2 set vfx_zoo_view 0']


def at(t, command):
    # Commands run on wall time, including the first shader/map load.
    cfg.append('in %g %s' % (t + 10, command))


def shot(t, name):
    filename = 'ftew_guard_' + name + '.png'
    (ROOT / 'base' / filename).unlink(missing_ok=True)
    at(t, 'screenshot ' + filename)
    shots.append(name)


at(3, 'set pm_thirdPerson 1')
at(3, 'sv_progs')
at(3, 'sv_csqc_progname')
at(3, 'g_gametype')
at(3, 'cg_guardFX')
at(3, 'bind q')
if options.installed_map:
    at(2, 'changehero vagrant')
    at(3, 'poke_csqc g_uiDesktop.vguiWidget::__mm_bVisible=0')
    at(6.8, 'coredump_csqc')
if options.depletion:
    # Look down enough to include the guard-state ring at the player's feet.
    at(4, 'setang "40 0 0"')
shot(5, 'third_off')
at(6, '+hero_guard')
shot(6.6, 'third_on_a')
if options.depletion:
    at(7, 'input 1 Damage 1')
shot(7.6, 'third_on_b')
if options.depletion:
    at(7.7, '-hero_guard')
    at(7.9, '+hero_guard')
    at(8, 'input 1 Damage 1')
shot(8.6, 'third_on_c')
at(9, '+moveleft')
shot(9.8, 'moving')
at(10, '-moveleft')
at(11, '-hero_guard')
shot(11.6, 'released')
at(12, 'set pm_thirdPerson 0')
if options.depletion:
    at(12.1, 'setang "60 0 0"')
shot(12.8, 'first_off')
at(13, '+hero_guard')
shot(13.7, 'first_on_a')
shot(14.7, 'first_on_b')
shot(15.7, 'first_on_c')
at(16, '-hero_guard')
shot(16.7, 'first_released')
if options.depletion:
    at(17, 'input 1 Damage 1000')
    at(19, '+attack')
    at(19.3, '-attack')
    at(20, '+hero_guard')
    shot(20.7, 'respawn_guard_a')
    shot(21.7, 'respawn_guard_b')
    at(22, '-hero_guard')
    shot(22.7, 'respawn_released')
    at(23, 'echo GUARD_FX_TEST_DONE')
    at(24, 'quit')
else:
    at(17, 'echo GUARD_FX_TEST_DONE')
    at(18, 'quit')
(ROOT / 'base/ftew_guard_test.cfg').write_text('\n'.join(cfg) + '\n')
log = ROOT / 'base/ftew_guard_test.log'
log.unlink(missing_ok=True)
env = os.environ.copy()
env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
args = [str(ROOT / ('fteqw64.exe' if options.installed_map else 'fteqw-world.exe')), '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'),
        '-nohome', '-window', '-nojoy', '-nomouse', '-nosound', '-width', '1280', '-height', '720']
settings = {'cfg_save_auto':'0', 'log_name':'ftew_guard_test', 'log_enable':'1',
            'webcore_hud':'0', 'webcore_menu_enabled':'1', 'pm_thirdPerson':'1',
            'r_showViewModels':'1', 'sv_public':'0', 'maxclients':'4', 'g_gametype':'singleplayer',
            'sv_progs':'maps/guard_fx_test_server.dat', 'sv_csqc_progname':'maps/guard_fx_test_client.dat',
            'vfx_zoo_enabled':'0', 'cg_guardFX':'1'}
if options.installed_map:
    for key in ('webcore_hud', 'webcore_menu_enabled', 'g_gametype', 'sv_progs', 'sv_csqc_progname', 'cg_guardFX'):
        del settings[key]
    # Start as a selected hero with no modal MOTD, equivalent to dismissing
    # the initial dialogs before holding guard in ordinary gameplay.
    settings['motdfile'] = ''
    settings['sv_cheats'] = '1'
for key, value in settings.items():
    args += ['+set', key, value]
if options.installed_map:
    args += ['+setinfo', '*hero', 'hero_juliet']
args += ['+map', options.installed_map or 'vfx_zoo.ftew', '+exec', 'ftew_guard_test.cfg']
with (BUILD / 'stdout.log').open('w') as output:
    process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT,
                               creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        code = process.wait(timeout=50)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
        code = -1
text = log.read_text(errors='replace') if log.exists() else ''
(BUILD / 'runtime.log').write_text(text)
images = {}
for name in shots:
    path = ROOT / 'base' / ('ftew_guard_' + name + '.png')
    if path.exists():
        with Image.open(path) as im:
            images[name] = im.convert('RGB')
        images[name].save(BUILD / (name + '.png'))


def green(im):
    # A BSP wall may push the third-person camera close to the player, placing
    # shields near the screen edge. Compare the full viewport with its baseline.
    region = im if options.installed_map else im.crop((240,100,1040,620))
    return sum(1 for r, g, b in region.getdata()
               if g > 100 and g > r*1.3 and g > b*1.12)


counts = {name:green(im) for name, im in images.items()}
third = max((counts.get('third_on_' + x, 0) for x in 'abc'), default=0)
first = max((counts.get('first_on_' + x, 0) for x in 'abc'), default=0)
passed = (code == 0 and len(images) == len(shots) and 'GUARD_FX_TEST_DONE' in text
          and text.count('GUARD_FX: ent=1 active=1') == (4 if options.depletion else 2)
          and text.count('GUARD_FX: ent=1 active=0') == (4 if options.depletion else 2)
          # Orbiting geometry may be occluded in an individual frame.
          # Transition counts above verify guard remained held throughout.
          and (options.depletion or counts.get('moving', 0) > 100)
          and counts.get('released', third) < third - 100
          and third > counts.get('third_off', 0) + 100
          and (options.depletion or (first > counts.get('first_off', 0) + 100
               and counts.get('first_released', first) < first - 100)))
if options.depletion:
    passed = (passed and 'guard absorbed=1 remaining=1' in text
              and 'guard absorbed=1 remaining=0' in text
              and 'guard=1 hp=0' in text
              and 'guard=1 player=1 hp=1' in text
              and 'guard=1 player=1 hp=0' in text
              and counts.get('third_on_b', 0) > counts.get('third_off', 0)+100
              and 'GUARD_FX_SHIELDS: ent=1 guard=1 shields=2' in text
              and 'GUARD_FX_SHIELDS: ent=1 guard=1 shields=1' in text
              and 'GUARD_FX_SHIELDS: ent=1 guard=1 shields=0' in text
              and counts.get('third_on_c', 0) > counts.get('third_off', 0)+100
              and counts.get('moving', 0) > counts.get('third_off', 0)+100
              and all(counts.get('first_on_'+x, 0) > counts.get('first_off', 0)+100 for x in 'abc')
              and counts.get('first_released', third) <= counts.get('first_off', 0)+100
              and max(counts.get('respawn_guard_a', 0), counts.get('respawn_guard_b', 0)) > 100
              and counts.get('respawn_released', third) <= 100)
# With the downward depletion camera, this band contains the head/shoulders
# above the foot ring. At zero HP there are no shield meshes or body particles,
# so green here verifies the player highlight rather than merely the ring.
if options.depletion and 'third_on_c' in images and 'third_off' in images:
    body_region = (480, 315, 800, 432)
    # Empty guard is deliberately pale (30% saturation). Allow its subtle
    # green hue here; the stronger full-viewport metric still checks the ring.
    def pale_green(im):
        return sum(1 for r, g, b in im.crop(body_region).getdata()
                   if g > 100 and g > r*1.04 and g > b*1.04)
    passed = (passed and pale_green(images['third_on_c'])
              > pale_green(images['third_off']) + 100)
# The first-person weapon tip is above the ring and HUD. Empty guard has no
# orbiting shields, so a pale-green increase here verifies the viewmodel pass.
if options.depletion and all(n in images for n in ('first_off', 'first_on_b', 'first_released')):
    def weapon_highlight(im):
        return sum(1 for r, g, b in im.crop((730, 205, 920, 330)).getdata()
                   if g > 80 and g > r*1.04 and g > b*1.04)
    passed = (passed and weapon_highlight(images['first_on_b'])
              > weapon_highlight(images['first_off']) + 100
              and weapon_highlight(images['first_released'])
              <= weapon_highlight(images['first_off']) + 100)
sheet = Image.new('RGB', (1280,780), (10,13,18))
draw = ImageDraw.Draw(sheet)
selected = [('Before guard','third_off'),
            ('Guard in third person',max(('third_on_'+x for x in 'abc'), key=lambda n:counts.get(n,0))),
            ('Guard in first person',max(('first_on_'+x for x in 'abc'), key=lambda n:counts.get(n,0))),
            ('After release','first_released')]
if options.depletion:
    selected = [('One guard HP left','third_on_b'), ('Zero HP: ring, tint and outline','moving'),
                ('Re-raised, still empty','first_on_b'), ('Respawn restores guard HP','respawn_guard_b')]
for i, (title, name) in enumerate(selected):
    if name in images:
        x, y = i%2*640, i//2*390
        sheet.paste(images[name].resize((640,360)), (x,y+25))
        draw.text((x+12,y+6), title, fill='white')
sheet.save(BUILD / 'contact_sheet.jpg')
result = {'ok':passed, 'exit':code, 'captures':len(images), 'green_pixels':counts}
(BUILD / 'result.json').write_text(json.dumps(result, indent=2))
print(json.dumps(result))
raise SystemExit(0 if passed else 1)
