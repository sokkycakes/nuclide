"""Render the Juliet Quick Reload body flash in an isolated native FTE client."""
from pathlib import Path
import os
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/juliet_reload'
BUILD.mkdir(parents=True, exist_ok=True)
(ROOT/'base/juliet_reload_preview.png').unlink(missing_ok=True)
(ROOT/'base/juliet_reload_preview.log').unlink(missing_ok=True)
source_dir = ROOT / 'base/src/client'
source = (source_dir / 'progs.src').read_text().replace(
    '#endlist', '../../../Tools/tests/juliet_reload_preview.qc\n#endlist')
with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='juliet_reload_preview_', dir=source_dir, delete=False) as handle:
    handle.write(source)
    source_path = Path(handle.name)
try:
    result = subprocess.run([str(ROOT/'fteqcc.exe'), '-srcfile', source_path.name,
        '-o', str(ROOT/'base/maps/juliet_reload_preview.dat')], cwd=source_dir, capture_output=True, text=True)
    (BUILD/'preview-compile.log').write_text(result.stdout+result.stderr)
    result.check_returncode()
finally:
    source_path.unlink()
args = [str(ROOT/'fteqw64.exe'), '-basedir', str(ROOT), '-manifest', str(ROOT/'base.fmf'),
        '-nohome', '-window', '-nojoy', '-nomouse', '-nosound', '-width', '960', '-height', '640', '-port', '0']
settings = {'cfg_save_auto':'0', 'sv_public':'0', 'net_enable':'0', 'webcore_hud':'0',
    'webcore_menu_enabled':'0', 'vfx_zoo_enabled':'0', 'g_gametype':'singleplayer',
    'sv_progs':'maps/ftew_framework.dat', 'sv_csqc_progname':'maps/juliet_reload_preview.dat',
    'log_name':'juliet_reload_preview', 'log_enable':'1', 'con_notifytime':'0'}
for key,value in settings.items(): args += ['+set',key,value]
args += ['+map','arch_alley.ftew']
env = os.environ.copy()
env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH','')
startup = subprocess.STARTUPINFO()
startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
with (BUILD/'preview-stdout.log').open('w') as output:
    process = subprocess.Popen(args,cwd=ROOT,env=env,stdout=output,stderr=subprocess.STDOUT,
        creationflags=subprocess.CREATE_NO_WINDOW,startupinfo=startup)
    deadline=time.monotonic()+45
    while process.poll() is None and time.monotonic()<deadline:
        logpath=ROOT/'base/juliet_reload_preview.log'
        if logpath.exists() and any(k in logpath.read_text(errors='replace') for k in ('CSQC_Abort', 'JULIET_RELOAD_PREVIEW_FAIL')):
            process.kill(); process.wait(); break
        time.sleep(0.1)
    if process.poll() is None:
        process.kill(); process.wait(); raise RuntimeError('Preview timed out')
log = (ROOT/'base/juliet_reload_preview.log').read_text(errors='replace')
assert process.returncode == 0 and 'JULIET_RELOAD_PREVIEW_PASS' in log, log[-2000:]
assert (ROOT/'base/juliet_reload_preview.png').exists()
print('Native reload flash preview passed:', ROOT/'base/juliet_reload_preview.png')


