"""Run boss eye assertions and capture native glints, trails and charcoal materials."""
from pathlib import Path
import os
import subprocess
import tempfile
import sys

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'worldsrc/build/arch_boss_eyes'
BUILD.mkdir(parents=True, exist_ok=True)
ASSERTIONS_ONLY = '--assertions-only' in sys.argv
source_dir = ROOT / 'base/src/client'
source = (source_dir / 'progs.src').read_text().replace('#endlist', '../../../Tools/tests/arch_boss_eyes_client.qc\n#endlist')
with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='arch_eyes_test_', dir=source_dir, delete=False) as f:
    f.write(source)
    path = Path(f.name)
try:
    result = subprocess.run([str(ROOT/'fteqcc.exe'), '-srcfile', path.name, '-o', str(ROOT/'base/maps/arch_eyes_test_client.dat')], cwd=source_dir, capture_output=True, text=True)
    (BUILD/'compile.log').write_text(result.stdout + result.stderr)
    if result.returncode:
        print(result.stdout[-4000:] + result.stderr)
        raise SystemExit(1)
finally:
    path.unlink()
args = [str(ROOT/'fteqw64.exe'), '-basedir', str(ROOT), '-manifest', str(ROOT/'base.fmf'), '-nohome', '-nojoy', '-nosound', '-window', '-width', '1200', '-height', '640', '-ip', '127.0.0.1', '-port', '0']
settings = {'cfg_save_auto':'0', 'sv_public':'0', 'net_enable':'0', 'webcore_hud':'0', 'webcore_menu_enabled':'0', 'vfx_zoo_enabled':'0', 'sv_progs':'maps/ftew_framework.dat', 'sv_csqc_progname':'maps/arch_eyes_test_client.dat', 'g_gametype':'singleplayer', 'maxclients':'4', 'log_name':'arch_boss_eyes_test', 'log_enable':'1', 'con_notifytime':'0', 'show_fps':'0'}
if ASSERTIONS_ONLY:
    settings['arch_eyes_test_assertions_only'] = '1'
for key,value in settings.items():
    args += ['+set',key,value]
args += ['+map','envtest']
log = ROOT/'base/arch_boss_eyes_test.log'
log.unlink(missing_ok=True)
for name in (() if ASSERTIONS_ONLY else ('preview',)):
    (ROOT/('base/arch_boss_eyes_'+name+'.png')).unlink(missing_ok=True)
env = os.environ.copy()
env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH','')
with (BUILD/'stdout.log').open('w') as output:
    process = subprocess.Popen(args,cwd=ROOT,env=env,stdout=output,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        process.wait(timeout=35)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
text = log.read_text(errors='replace') if log.exists() else ''
(BUILD/'runtime.log').write_text(text)
for line in text.splitlines():
    if any(x in line for x in ('ARCH_EYES_', 'Exception', 'error', 'Error', 'shader')):
        print(line)
passed = 'ARCH_EYES_PASS:' in text and process.returncode == 0 and 'ARCH_EYES_FAIL:' not in text and 'QC Exception' not in text
for name in (() if ASSERTIONS_ONLY else ('preview',)):
    path = ROOT/('base/arch_boss_eyes_'+name+'.png')
    passed = passed and path.exists()
    if path.exists():
        (BUILD/(name+'.png')).write_bytes(path.read_bytes())
print('PASS' if passed else 'FAIL', 'native boss eyes; exit', process.returncode)
raise SystemExit(0 if passed else 1)
