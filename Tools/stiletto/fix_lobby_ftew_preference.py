"""Prefer installed FTE worlds when launching extensionless lobby pool entries."""
from pathlib import Path
import difflib

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer'
path = ENGINE / 'engine/common/lobby_session.c'
source = path.read_text()
old = '\tCbuf_AddText(va("map %s%s\\n", mapname, atoi(InfoBuf_ValueForKey(&lobby.settings, "parallel_play")) ? ".ftew" : ""), RESTRICT_LOCAL);'
new = '''    /* The pool deduplicates BSP/FTEW names. Prefer the authored FTE world
     * even without Parallel Play; preserve explicit raw .map selections. */
    Cbuf_AddText(va("map %s%s\\n", mapname,
        !strchr(mapname, '.') && FS_FLocateFile(va("maps/%s.ftew", mapname), FSLF_IFFOUND, NULL)
            ? ".ftew" : ""), RESTRICT_LOCAL);'''
if new not in source:
    assert source.count(old) == 1, 'Lobby launch anchor changed; inspect before applying.'
    updated = source.replace(old, new)
    backup = ROOT / 'worldsrc/build/lobby-ftew/source-before/lobby_session.c'
    backup.parent.mkdir(parents=True, exist_ok=True)
    if not backup.exists():
        backup.write_text(source)
    patch = ROOT / 'docs/verification/2026-09-17-lobby-ftew-engine.patch'
    patch.write_text(''.join(difflib.unified_diff(source.splitlines(True), updated.splitlines(True),
        fromfile='a/engine/common/lobby_session.c', tofile='b/engine/common/lobby_session.c')))
    path.write_text(updated)
    print('Updated lobby launch to prefer installed FTEW maps.')
else:
    print('Lobby FTEW preference already installed.')
