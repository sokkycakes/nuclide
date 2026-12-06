"""Use the server packet volume scale for the targeted local-sound builtin."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
path = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/server/pr_cmds.c'
source = path.read_text()
old = 'CHAN_AUTO, sample, 1/*vol*/, 0/*attn*/, 1/*rate*/, 0/*ofs*/, CF_SV_UNICAST|CF_SV_RELIABLE|CF_NOREVERB|CF_NOSPACIALISE);'
new = 'CHAN_AUTO, sample, 255/*packet volume: full scale*/, 0/*attn*/, 1/*rate*/, 0/*ofs*/, CF_SV_UNICAST|CF_SV_RELIABLE|CF_NOREVERB|CF_NOSPACIALISE);'
if new not in source:
    assert source.count(old) == 1
    backup = ROOT / 'worldsrc/build/countdown-audio/pr_cmds-before.c'
    backup.parent.mkdir(parents=True, exist_ok=True)
    if not backup.exists():
        backup.write_text(source)
    path.write_text(source.replace(old, new))
    print('Corrected ex_localsound packet volume from 1 to 255.')
