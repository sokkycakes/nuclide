"""Compile and run production capture rules with two native arena bots."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'worldsrc/build/arch-capture'

def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    result = subprocess.run([str(ROOT / 'fteqcc.exe'), '-srcfile', 'arch_capture_probe.qc',
        '-o', str(ROOT / 'base/progs/arch_capture_probe.dat')], cwd=ROOT / 'Tools/tests',
        capture_output=True, text=True)
    (BUILD / 'compile.log').write_text(result.stdout + result.stderr)
    result.check_returncode()
    logpath = ROOT / 'base/arch_capture_probe.log'
    logpath.unlink(missing_ok=True)
    command = [str(ROOT / 'fteqw-world-server.exe'), '-basedir', str(ROOT),
        '-manifest', str(ROOT / 'base.fmf'), '-nohome', '-port', '0']
    settings = {'sv_public': 0, 'net_enable': 0, 'sv_progs': 'progs.dat',
        'bot_enable': 1, 'bot_minClients': 2, 'bot_hero': 'hero_collier',
        'maxclients': 16, 'sv_playerslots': 16, 'deathmatch': 1,
        'g_gametype': 'arch_capture_probe', 'arch_captureUnlock': 80,
        'arch_captureTime': 5, 'log_enable': 1, 'log_name': 'arch_capture_probe',
        'cfg_save_auto': 0}
    for key, value in settings.items(): command += ['+set', key, str(value)]
    command += ['+map', 'arch_alley.ftew']
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    with (BUILD / 'stdout.log').open('w') as output:
        result = subprocess.run(command, cwd=ROOT, env=env, stdout=output,
            stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW, timeout=30)
    log = logpath.read_text(errors='replace')
    (BUILD / 'result.log').write_text(log)
    assert result.returncode == 0 and 'ARCH_CAPTURE_DONE 24 assertions' in log, log[-5000:]
    assert 'ARCH_CAPTURE_FAIL' not in log, log[-5000:]
    print('PASS: 24 native capture assertions, including unlock, timing, contest, both winners and reset.')

if __name__ == '__main__': main()
