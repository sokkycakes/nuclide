"""Probe direct executable startup, without a manifest or game argument."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
paths = [ROOT / 'direct_launch_test.log', ROOT / 'base/direct_launch_test.log']
for path in paths:
    path.unlink(missing_ok=True)
args = [str(ROOT / 'fteqw-world.exe'), '-window', '-width', '640', '-height', '360',
        '-nomouse', '-nojoy', '-port', '0', '+set', 'cfg_save_auto', '0',
        '+set', 'log_name', 'direct_launch_test', '+set', 'log_enable', '1',
        '+set', 'developer', '1', '+set', 'mastervolume', '0',
        '+in', '7', 'path', '+in', '10', 'quit']
process = subprocess.Popen(args, cwd=ROOT, creationflags=subprocess.CREATE_NO_WINDOW)
try:
    process.wait(timeout=25)
except subprocess.TimeoutExpired:
    process.kill()
    process.wait()
for path in paths:
    if path.exists():
        output = path.read_text(errors='replace')
        print(f'LOG: {path}')
        print('\n'.join(line for line in output.splitlines() if any(
            item in line for item in ('background02', 'webcore_menu:', 'Search', 'base/', 'base\\', 'title-menu', 'Game dir'))))
print(f'Exit: {process.returncode}')
