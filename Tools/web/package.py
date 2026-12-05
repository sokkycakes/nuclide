"""Export an allowlisted browser runtime; never include user configs or credentials."""
import argparse
import hashlib
import json
import shutil
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ASSET_DIRS = ['cfg', 'decls', 'env', 'fonts', 'gfx', 'glsl', 'id1/gfx', 'lights', 'models',
              'particles', 'progs', 'resource', 'scripts', 'sound', 'sprites', 'textures']
EXTENSIONS = {'.def', '.decl', '.ogg', '.wav', '.mp3', '.iqm', '.mdl', '.md3', '.spr',
              '.png', '.tga', '.jpg', '.jpeg', '.bmp', '.pcx', '.lmp', '.wad', '.cfg',
              '.shader', '.glsl', '.h', '.mat', '.font', '.ttf', '.otf', '.txt', '.ent',
              '.sndshd', '.efx', '.events', '.framegroups', '.skin', '.lst',
              '.vvm', '.seq', '.ktx', '.dds', '.gltf', '.glb', '.bin', '.json', '.bsp'}


def export(output, maps, music=False):
    output = output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    code = ROOT / 'build/web/gamecode'
    engine = ROOT / 'build/web/fte/engine/release'
    files = {}
    for directory in ASSET_DIRS + (['music'] if music else []):
        for path in (ROOT / 'base' / directory).rglob('*'):
            if not path.is_file() or path.suffix.lower() not in EXTENSIONS:
                continue
            relative = path.relative_to(ROOT / 'base').as_posix()
            if any(part.startswith('.') or part in ('src', 'modelsrc', 'stiletto_particle_preview') for part in path.parts):
                continue
            if '_stiletto_preview' in path.name:
                continue
            files[relative] = path
    for name in ['default.cfg', 'liblist.gam']:
        files[name] = ROOT / 'base' / name
    for path in (ROOT / 'base').glob('default_*.cfg'):
        files[path.name] = path
    for name in ['progs.dat', 'csprogs.dat', 'hud.dat']:
        files[name] = code / name
    for path in (code / 'progs').glob('*.dat'):
        files['progs/' + path.name] = path
    for alias, original in [('ftew_framework', 'progs'), ('parallel_framework', 'progs'),
                             ('ftew_client', 'csprogs'), ('parallel_client', 'csprogs')]:
        files['maps/' + alias + '.dat'] = code / (original + '.dat')
    for name in maps:
        if '/' in name or '\\' in name or '..' in name:
            raise ValueError('Map names must be filenames without a directory.')
        world = ROOT / 'base/maps' / name
        if not world.is_file():
            raise FileNotFoundError(world)
        files['maps/' + world.name] = world
        # Nuclide reads navigation from data/<full map name>.way.
        navigation = ROOT / 'base/data' / (world.name + '.way')
        if navigation.is_file():
            files['data/' + navigation.name] = navigation
        for path in world.parent.glob(world.stem + '.*'):
            if path.suffix in ('.add', '.ent', '.dat', '.lit', '.lux', '.way', '.nav', '.cfg'):
                files['maps/' + path.name] = path
    files['web.cfg'] = HERE / 'web.cfg'
    inventory = []
    with zipfile.ZipFile(output / 'stiletto.pk3.tmp', 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for name, path in sorted(files.items()):
            data = path.read_bytes()
            archive.writestr(name, data)
            inventory.append({'path': name, 'size': len(data), 'sha256': hashlib.sha256(data).hexdigest()})
        archive.writestr('quake.rc', 'exec default.cfg\nexec web.cfg\n')
    (output / 'stiletto.pk3.tmp').replace(output / 'stiletto.pk3')
    for name in ['ftewebgl.js', 'ftewebgl.wasm']:
        shutil.copyfile(engine / name, output / name)
    (output / 'base.fmf').write_text('FTEMANIFEST 1\nGAME quake\nGAMEDIR base\ndisablehomedir 1\n', encoding='utf-8')
    # Keep the exact corresponding engine sources beside the distributable.
    staged = ROOT / 'build/web/fte'
    source_info = json.loads((staged / 'source-inventory.json').read_text(encoding='utf-8'))
    with zipfile.ZipFile(output / 'engine-source.zip', 'w', zipfile.ZIP_DEFLATED) as archive:
        for name in source_info['files']:
            archive.write(staged / name, name)
        for path in HERE.glob('*'):
            if path.is_file():
                archive.write(path, 'web-build/' + path.name)
        archive.writestr('BUILD.txt', 'FTE browser engine source snapshot, including Stiletto patches.\n'
                        'Install/activate Emscripten 3.1.64, then run from engine/:\n'
                        '  EMSDK=/path/to/emsdk bash ../web-build/build-engine.sh\n'
                        'Requires GNU make and a POSIX shell (MSYS2 on Windows).\n'
                        'Outputs: engine/release/ftewebgl.js and ftewebgl.wasm.\n'
                        'See LICENSE for FTE engine terms. Game assets are separate.\n')
    # Browser pages run as same-origin frames and use the bridge before app startup.
    for directory in ['hud', 'ql-menu']:
        src = ROOT / 'base/data/web' / directory
        dst = output / 'ui' / directory
        shutil.copytree(src, dst, dirs_exist_ok=True)
        html = (dst / 'index.html').read_text(encoding='utf-8')
        html = html.replace('<head>', '<head>\n<style>:root{color-scheme:dark}</style>\n<script src="../../frame-bridge.js"></script>')
        (dst / 'index.html').write_text(html, encoding='utf-8')
    for name in ['index.html', 'app.js', 'style.css', 'frame-bridge.js', 'pwa.js', 'manifest.webmanifest']:
        shutil.copyfile(HERE / 'shell' / name, output / name)
    shutil.copytree(HERE / 'shell/icons', output / 'icons', dirs_exist_ok=True)
    (output / 'build.json').write_text(json.dumps({'maps': maps, 'music': music, 'emscripten': '3.1.64',
        'packageBytes': (output / 'stiletto.pk3').stat().st_size,
        'files': inventory}, indent=2), encoding='utf-8')
    print(f'Browser export: {output} ({len(files)} assets; {(output / "stiletto.pk3").stat().st_size / 1048576:.1f} MiB package)')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / 'dist/web')
    parser.add_argument('--maps', nargs='+', default=['duel_terraces_counter.ftew', 'duel_alley.ftew', 'arch_alley.ftew'])
    parser.add_argument('--music', action='store_true')
    args = parser.parse_args()
    export(args.output, args.maps, args.music)
