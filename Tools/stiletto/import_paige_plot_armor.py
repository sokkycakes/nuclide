"""Convert the supplied Source 2 Viewer shield export to a native static IQM.

This is a specific asset port, not a general VPCF/material importer. Keep the
authored Source-unit, Z-up vertex data; the glTF root is a meter/axis wrapper.
"""
from pathlib import Path
import json
import shutil
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'worldsrc/assets/deadlock_decomp'
BUILD = ROOT / 'worldsrc/build/paige_plot_armor'
MODELS = ROOT / 'base/models/vfx'
TEXTURES = ROOT / 'base/textures/vfx/paige_plot_armor'


def main():
    for path in (BUILD, MODELS, TEXTURES):
        path.mkdir(parents=True, exist_ok=True)
    doc = json.loads((SOURCE / 'bookworm_shield.gltf').read_text())
    buffers = [(SOURCE / b['uri']).read_bytes() for b in doc['buffers']]

    def accessor(index):
        a = doc['accessors'][index]
        view = doc['bufferViews'][a['bufferView']]
        types = {5126: 'f', 5125: 'I', 5123: 'H', 5121: 'B'}
        widths = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
        fmt = '<' + types[a['componentType']] * widths[a['type']]
        stride = view.get('byteStride', struct.calcsize(fmt))
        start = view.get('byteOffset', 0) + a.get('byteOffset', 0)
        return [struct.unpack_from(fmt, buffers[view['buffer']], start + i * stride)
                for i in range(a['count'])]

    output = ['# Inter-Quake Export']
    triangle_count = 0
    for primitive in doc['meshes'][0]['primitives']:
        material = doc['materials'][primitive['material']]
        name = material['name']
        native_material = 'textures/vfx/paige_plot_armor/' + name
        texture_index = material['pbrMetallicRoughness']['baseColorTexture']['index']
        image_index = doc['textures'][texture_index]['source']
        shutil.copyfile(SOURCE / doc['images'][image_index]['uri'], TEXTURES / (name + '.png'))
        # The source materials are unlit/additive. Keep original texture pixels.
        (TEXTURES / (name + '.mat')).write_text('''{
    cull disable
    sort additive
    {
        map %s.png
        blendFunc GL_SRC_ALPHA GL_ONE
        rgbGen entity
        alphaGen entity
    }
}
''' % native_material)
        attrs = primitive['attributes']
        positions = accessor(attrs['POSITION'])
        normals = accessor(attrs['NORMAL'])
        uvs = accessor(attrs['TEXCOORD_0'])
        indices = [v[0] for v in accessor(primitive['indices'])]
        unique = sorted(set(indices))
        remap = {old: new for new, old in enumerate(unique)}
        output.extend(['mesh "' + name + '"', 'material "' + native_material + '"'])
        for old in unique:
            output.extend(['vp %.9g %.9g %.9g' % positions[old],
                           'vn %.9g %.9g %.9g' % normals[old],
                           'vt %.9g %.9g' % uvs[old]])
        for i in range(0, len(indices), 3):
            output.append('fm %d %d %d' % tuple(remap[j] for j in indices[i:i+3]))
            triangle_count += 1
    iqe = BUILD / 'paige_plot_armor.iqe'
    iqe.write_text('\n'.join(output) + '\n')
    target = MODELS / 'paige_plot_armor.iqm'
    subprocess.run([str(ROOT / 'Tools/iqmtool64.exe'), str(target), str(iqe)], check=True, cwd=ROOT)
    shutil.copyfile(ROOT / 'base/textures/vfx_zoo/glow.png', TEXTURES / 'body_glow.png')
    report = {'source': str(SOURCE / 'bookworm_shield.gltf'), 'model': str(target),
              'triangles': triangle_count, 'materials': len(doc['materials']),
              'missing_source_dependencies': ['bookworm_shield_symbol.vpcf',
                                              'bookworm_shield_flow_energy.vpcf', 'glow07.vtex']}
    (BUILD / 'import.json').write_text(json.dumps(report, indent=2))
    print(json.dumps(report))


if __name__ == '__main__':
    main()
