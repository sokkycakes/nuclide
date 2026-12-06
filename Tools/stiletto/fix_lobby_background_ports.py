"""Keep title backdrop servers on engine loopback, preserving gameplay listeners."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent/'workspace/fteqw/_worktrees/webcore-cpu-renderer'
path = ENGINE/'engine/common/net_wins.c'
source = path.read_text()
old = '\tqboolean singleplayer = (sv.allocated_client_slots == 1) && !isDedicated;'
new = '''\t/* Nuclide title backdrops use two coop slots, but are local scenery.
\t * Their fallback game port must never occupy another window's lobby port.
\t * Read the spawn flag here, before worldspawn consumes/resets it. The next
\t * gameplay map therefore opens its normal configured listeners again. */
\tqboolean singleplayer = !isDedicated && (sv.allocated_client_slots == 1 ||
\t\tCvar_VariableValue("sv_background") != 0);'''
if new not in source:
    assert source.count(old) == 1
    backup = ROOT/'worldsrc/build/lobby-background/source-before/net_wins.c'
    backup.parent.mkdir(parents=True, exist_ok=True)
    if not backup.exists(): backup.write_text(source)
    path.write_text(source.replace(old, new))
    print('Title backdrop networking now uses engine loopback only.')
