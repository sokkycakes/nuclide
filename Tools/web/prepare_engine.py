"""Stage the canonical, locally modified FTE source without touching native builds."""
import argparse
import hashlib
import json
import shutil
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent


def replace(path, old, new):
    text = path.read_text(encoding='utf-8')
    if old not in text:
        raise RuntimeError(f'FTE source changed; update web patch for {path}: {old[:90]}')
    with path.open('w', encoding='utf-8', newline='\n') as output:
        output.write(text.replace(old, new))


def prepare(source, destination):
    source, destination = source.resolve(), destination.resolve()
    if not (source / 'engine/gl/gl_fteworld.h').is_file():
        raise RuntimeError('Use the canonical WebCore engine worktree with FTEW support.')
    if destination == source or source in destination.parents:
        raise RuntimeError('The web build must use a separate staging directory.')
    inventory = {}
    dirs = ['client', 'common', 'gl', 'server', 'qclib', 'web', 'sw', 'd3d', 'vk', 'shaders', 'partcfgs', 'http']
    files = list((source / 'engine').glob('*.*'))
    files += [source / 'engine/Makefile', source / 'LICENSE']
    files += [p for p in (source / 'plugins').rglob('*') if p.is_file() and p.suffix in ('.h', '.c')]
    for directory in dirs:
        files += [p for p in (source / 'engine' / directory).rglob('*') if p.is_file()]
    for path in files:
        if not path.is_file():
            continue
        if path.suffix.lower() in ('.o', '.obj', '.exe', '.dll', '.a', '.lib', '.pdb', '.gz', '.zip'):
            continue
        relative = path.relative_to(source)
        data = path.read_bytes()
        inventory[relative.as_posix()] = hashlib.sha256(data).hexdigest()
        target = destination / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        if not target.exists() or target.read_bytes() != data:
            target.write_bytes(data)
    # Emscripten supplies zlib; desktop UI libraries and voice codecs are not needed.
    makefile = destination / 'engine/Makefile'
    replace(makefile, 'HAVE_SLINT_UI?=0', 'HAVE_SLINT_UI?=')
    replace(destination / 'engine/client/m_mp3.c',
            '#ifdef GLQUAKE\n    cin_t *cin = ctx;',
            '#if defined(GLQUAKE) && !defined(FTE_TARGET_WEB)\n    cin_t *cin = ctx;')
    replace(destination / 'engine/common/lobby_session.c',
            '\t\tFILE *f = fopen("lobby_snapshot.json", "wb");',
            '#ifndef FTE_TARGET_WEB\n\t\tFILE *f = fopen("lobby_snapshot.json", "wb");')
    replace(destination / 'engine/common/lobby_session.c', '\t\t\tfclose(f);\n\t\t}',
            '\t\t\tfclose(f);\n\t\t}\n#endif')
    # Browser builds have no UDP listener; don't invent a LAN endpoint.
    replace(destination / 'engine/common/lobby_session.c',
            '\t\textern cvar_t sv_port_ipv4;\n\t\tQ_snprintfz(lobby.listen_endpoint, sizeof(lobby.listen_endpoint),\n\t\t\t"127.0.0.1:%i", sv_port_ipv4.ival ? sv_port_ipv4.ival : 27500);\n\t\treturn true;',
            '#ifdef HAVE_PACKET\n\t\textern cvar_t sv_port_ipv4;\n\t\tQ_snprintfz(lobby.listen_endpoint, sizeof(lobby.listen_endpoint),\n\t\t\t"127.0.0.1:%i", sv_port_ipv4.ival ? sv_port_ipv4.ival : 27500);\n\t\treturn true;\n#else\n\t\treturn false;\n#endif')
    replace(destination / 'engine/common/lobby_session.c',
            '#ifdef HAVE_SERVER\n\t\textern cvar_t sv_port_ipv4;',
            '#if defined(HAVE_SERVER) && defined(HAVE_PACKET)\n\t\textern cvar_t sv_port_ipv4;')
    shutil.copyfile(HERE / 'web_menu.c', destination / 'engine/client/m_webcore_menu.c')
    with (destination / 'engine/web/sys_web.c').open('a', encoding='utf-8') as out:
        out.write('\n' + (HERE / 'web_bridge.c').read_text(encoding='utf-8'))
    (destination / 'source-inventory.json').write_text(json.dumps({
        'source': str(source), 'files': inventory
    }, indent=2), encoding='utf-8')
    print(f'Staged {len(inventory)} FTE source files in {destination}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--destination', type=Path, default=ROOT / 'build/web/fte')
    args = parser.parse_args()
    prepare(args.source, args.destination)
