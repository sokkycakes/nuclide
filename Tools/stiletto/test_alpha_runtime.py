"""Render opaque/half/zero alpha panes in FTE and verify glass stays collidable.

Prepare with test_alpha_export.gd -- --runtime-fixture. Optionally capture
the edited terrace map with --counter-scene after exporting that scene.
"""
from pathlib import Path
import argparse
import json
import os
import re
import socket
import subprocess
from PIL import Image, ImageStat

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT/'worldsrc/build/alpha-export'
NAME = 'ftew_alpha_runtime'

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--counter-scene', action='store_true')
    args = parser.parse_args()
    config = '''wait
cfg_save_auto 0
log_enable 1
sv_public 0
sv_cheats 1
maxclients 1
set g_gametype singleplayer
set sv_progs maps/ftew_framework.dat
set sv_csqc_progname maps/ftew_client.dat
set webcore_hud 0
set webcore_menu_enabled 0
set webcore_menumap ""
set cl_webcore_arena_ui 0
con_notifytime 0
show_fps 0
crosshair 0
r_drawviewmodel 0
in 2 map ftew_alpha_probe.ftew
in 8 cmd noclip
in 9 cmd setpos 0 -480 96
in 9 setang "0 90 0"
in 11 screenshot ftew_alpha_runtime.png
in 12 ftew_trace -240 -32 96 -240 32 96
in 12 ftew_trace -80 -32 96 -80 32 96
in 12 ftew_trace 80 -32 96 80 32 96
in 12 ftew_trace 240 -32 96 240 32 96
'''
    if args.counter_scene:
        config += '''in 13 map duel_terraces_counter.ftew
in 20 cmd noclip
in 21 cmd setpos 320 256 32
in 21 setang "0 90 0"
in 23 screenshot ftew_alpha_counter.png
in 23 ftew_trace 320 352 64 320 448 64
in 23 ftew_trace 224 512 64 352 512 64
in 23 ftew_trace 320 512 256 320 512 128
in 24 echo FTEW_ALPHA_DONE
in 25 quit
'''
    else:
        config += 'in 13 echo FTEW_ALPHA_DONE\nin 14 quit\n'
    cfg = ROOT/'base'/(NAME+'.cfg')
    log = ROOT/'base'/(NAME+'.log')
    screenshot = ROOT/'base'/(NAME+'.png')
    for path in (log,screenshot):
        path.unlink(missing_ok=True)
    cfg.write_text(config)
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH','')
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as sock:
        sock.bind(('127.0.0.1',0))
        port = sock.getsockname()[1]
    command = [str(ROOT/'fteqw-world.exe'),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),
               '-nohome','-nojoy','-nomouse','-nosound','-noupdates','-window','-width','960','-height','640',
               '-ip','127.0.0.1','-port',str(port),'+set','cfg_save_auto','0','+set','log_name',NAME,'+exec',cfg.name]
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = subprocess.SW_HIDE
    with (BUILD/'runtime.stdout').open('w') as out:
        process = subprocess.Popen(command,cwd=ROOT,env=env,stdout=out,stderr=subprocess.STDOUT,
                                   creationflags=subprocess.CREATE_NO_WINDOW,startupinfo=startup)
        try:
            code = process.wait(timeout=45)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
            code = -1
    cfg.unlink(missing_ok=True)
    output = log.read_text(errors='replace') if log.exists() else ''
    (BUILD/'runtime.log').write_text(output)
    traces = re.findall(r'FTEW_TRACE fraction ([\d.]+) end ([-\d.]+) ([-\d.]+) ([-\d.]+) startsolid (\d+)',output)
    collisions = len(traces)==(7 if args.counter_scene else 4) and all(0<float(t[0])<1 and t[4]=='0' for t in traces[:4])
    counter_collision = True
    if args.counter_scene:
        actual = [tuple(map(float,t)) for t in traces[4:]]
        counter_collision = (len(actual)==3 and all(t[4]==0 for t in actual)
                             and any(t[0]==1 for t in actual)
                             and any(0<t[0]<1 and abs(t[2]-383.969)<.1 for t in actual)
                             and any(0<t[0]<1 and abs(t[3]-192.195)<.15 for t in actual))
    values = []
    if screenshot.exists():
        with Image.open(screenshot) as shot:
            shot.save(BUILD/'runtime.png')
            # Find the four broad colored regions instead of assuming a first-
            # person FOV; the game's own camera is third person. Thin red margins
            # from background parallax are deliberately excluded.
            rgb = shot.convert('RGB')
            row = rgb.height//2
            regions = []
            for kind,accept in [('opaque',lambda r,g,b: b>100 and r<20 and g<20),
                                ('blend',lambda r,g,b: r>40 and b>40 and g<20),
                                ('clear',lambda r,g,b: r>100 and b<20 and g<20)]:
                begin = None
                for x in range(rgb.width+1):
                    matching = x<rgb.width and accept(*rgb.getpixel((x,row)))
                    if matching and begin is None: begin=x
                    if not matching and begin is not None:
                        if x-begin>=30: regions.append((begin,x,kind))
                        begin=None
            regions.sort()
            for left,right,kind in regions:
                x = (left+right)//2
                values.append(ImageStat.Stat(rgb.crop((x-6,row-8,x+6,row+8))).mean)
    # Opaque blue; lit and unlit half-alpha both show the red background;
    # zero alpha shows only red. Allow renderer color-space differences.
    blend_ok = (len(values)==4 and values[0][2]>150 and values[0][0]<25
                and all(v[0]>40 and v[2]>40 for v in values[1:3])
                and values[3][0]>150 and values[3][2]<25)
    if args.counter_scene and (ROOT/'base/ftew_alpha_counter.png').exists():
        with Image.open(ROOT/'base/ftew_alpha_counter.png') as shot:
            shot.save(BUILD/'counter_glass.png')
    passed = code==0 and 'FTEW_ALPHA_DONE' in output and collisions and blend_ok and counter_collision
    report = {'ok':passed,'exit':code,'collision_ok':collisions,'blending_ok':blend_ok,
              'counter_collision_ok':counter_collision,'pane_rgb':values,'traces':traces}
    (BUILD/'runtime-report.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report))
    return 0 if passed else 1

if __name__ == '__main__':
    raise SystemExit(main())
