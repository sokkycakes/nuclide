"""Initialize local-only patch caches when receiving/copying terrain geometry."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent/'workspace/fteqw/_worktrees/webcore-cpu-renderer'
path = ENGINE/'engine/gl/gl_heightmap.c'
source = path.read_text()
marker = 'Tessellation is a local cache, never part of received/copied geometry.'
if marker not in source:
    backup = ROOT/'worldsrc/build/ftew-client-freeze/source-before/gl_heightmap.c'
    backup.parent.mkdir(parents=True,exist_ok=True)
    if not backup.exists(): backup.write_text(source)
    old = '\t\tmemcpy(out->patch, brush->patch, sizeof(*out->patch)-sizeof(out->patch->cp) + sizeof(*out->patch->cp)*brush->patch->numcp[0]*brush->patch->numcp[1]);'
    assert source.count(old)==1
    source=source.replace(old,old+'''
        /* Tessellation is a local cache, never part of received/copied geometry.
         * Zero-subdivision patches use their control points directly. */
        out->patch->tessvert = NULL;
        out->patch->tesssize[0] = out->patch->tesssize[1] = 0;''')
    old = '\tbr->patch = mem;\n\tbr->patch->numcp[0] = br->numplanes;'
    assert source.count(old)==1
    source=source.replace(old,'''\tbr->patch = mem;
    /* The packet contains no cache pointer or tessellation dimensions. */
    br->patch->tessvert = NULL;
    br->patch->tesssize[0] = br->patch->tesssize[1] = 0;
\tbr->patch->numcp[0] = br->numplanes;''')
    path.write_text(source)
    print('Initialized received and copied patch render caches.')
