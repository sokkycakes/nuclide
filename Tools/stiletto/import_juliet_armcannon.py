"""Import the supplied Metroid Prime Source Power Beam as an animated FTE IQM."""
from pathlib import Path
import argparse
import math
import re
import struct
import subprocess
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
# Authored camera-local placement, equivalent to cg_gunX -11 / Y 0 / Z -2.
# Apply to geometry and every root pose so animation retains the same offset.
VIEW_OFFSET = (-11.0, 0.0, -2.0)
parser = argparse.ArgumentParser()
parser.add_argument('source', type=Path)
args = parser.parse_args()
src = args.source / 'assets_output/armcannon'
materials = args.source / 'assets/materials/models/metroid/armcannon'
build = ROOT / 'worldsrc/build/juliet_armcannon'
out = ROOT / 'base/models/weapons/juliet_armcannon'
build.mkdir(parents=True, exist_ok=True)
out.mkdir(parents=True, exist_ok=True)

def smd(source, target):
    # Source's decompiled viewmodel points down -Y; FTE looks down +X.
    # Rotate both bind geometry and root motion, retaining local child poses.
    section = ''
    lines = []
    for line in source.read_text().splitlines():
        words = line.split()
        if line in ('nodes', 'skeleton', 'triangles', 'end'):
            section = line
        elif section == 'triangles' and len(words) >= 9:
            for a, b in ((1, 2), (4, 5)):
                x, y = float(words[a]), float(words[b])
                words[a], words[b] = str(-y), str(x)
            for axis, offset in enumerate(VIEW_OFFSET, 1):
                words[axis] = str(float(words[axis]) + offset)
            line = ' '.join(words)
        elif section == 'triangles' and len(words) == 1:
            line = 'models/weapons/juliet_armcannon/' + line.lower()
        elif section == 'skeleton' and len(words) == 7 and words[0] == '0':
            x, y = float(words[1]), float(words[2])
            words[1], words[2] = str(-y), str(x)
            for axis, offset in enumerate(VIEW_OFFSET, 1):
                words[axis] = str(float(words[axis]) + offset)
            words[6] = str(float(words[6]) + math.pi / 2)
            line = ' '.join(words)
        lines.append(line)
    target.write_text('\n'.join(lines) + '\n')

smd(src/'gun.smd', build/'gun.smd')
animations = [('idle','powerBasePosition',True), ('fire','powerShoot',False),
              ('draw','powerBaseDraw',False), ('charge','powerChargeUp',False),
              ('charge_loop','powerChargeLoop',True), ('charge_fire','powerChargeShoot',False)]
commands = [f'import "{(build/"gun.smd").as_posix()}" noanim 1']
for name, original, loop in animations:
    path = build/(name+'.smd')
    smd(src/'c_power_anims'/(original+'.smd'), path)
    commands.append(f'import "{path.as_posix()}" noanim 0 name {name} fps 30 ' + ('loop' if loop else 'clamp'))
commands.append(f'output "{(out/"v_armcannon.iqm").as_posix()}"')
cmd = build/'import.cmd'
cmd.write_text('\n'.join(commands)+'\n')
subprocess.run([str(ROOT/'Tools/iqmtool64.exe'), str(cmd)], check=True)

def texture(path, name):
    data = path.read_bytes()
    assert data[:4] == b'VTF\0' and struct.unpack_from('<II',data,4) == (7,2)
    w,h = struct.unpack_from('<HH',data,16)
    frames = struct.unpack_from('<H',data,24)[0]
    fmt = struct.unpack_from('<I',data,52)[0]
    assert fmt in (1,12), (path,fmt)
    size = w*h*4
    offset = len(data)-size*frames
    names = []
    for frame in range(frames):
        raw = data[offset+frame*size:offset+(frame+1)*size]
        if fmt == 1: # ABGR8888
            rgba = bytearray(size)
            for i in range(4): rgba[i::4] = raw[3-i::4]
            img = Image.frombytes('RGBA',(w,h),bytes(rgba))
        else:
            img = Image.frombytes('RGBA',(w,h),raw,'raw','BGRA')
        filename = name + (f'_{frame}' if frames > 1 else '') + '.png'
        img.save(out/filename)
        names.append('models/weapons/juliet_armcannon/'+filename)
    return names

shaders = ['// Imported by Tools/stiletto/import_juliet_armcannon.py']
for name in sorted(set(re.findall(r'^models/weapons/juliet_armcannon/(\w+)$', (build/'gun.smd').read_text(), re.M))):
    vmt = (materials/'power'/(name+'.vmt')).read_text()
    base = re.search(r'\$basetexture"?\s+"?([^"\s]+)',vmt,re.I).group(1).replace('\\','/').split('armcannon/')[-1].lower()
    textures = texture(materials/(base+'.vtf'),name)
    mapline = 'map '+textures[0] if len(textures)==1 else 'animMap '+('10' if name=='mat_0_2' else '8')+' '+' '.join(textures)
    rgb = 'identity' if '$selfillum' in vmt.lower() else 'lightingDiffuse'
    shaders.append(f'models/weapons/juliet_armcannon/{name}\n{{\n    {{\n        {mapline}\n        rgbGen {rgb}\n        depthWrite\n    }}\n}}')
(ROOT/'base/scripts/juliet_armcannon.shader').write_text('\n\n'.join(shaders)+'\n')
print('Imported:', out/'v_armcannon.iqm')
