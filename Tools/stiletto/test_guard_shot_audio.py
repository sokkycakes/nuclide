"""Check native mixer playback when guard follows a fired shot or active charge."""
from pathlib import Path
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'worldsrc/build/paige_plot_armor/shot_audio'
BUILD.mkdir(parents=True, exist_ok=True)
cfg = ['wait', 'con_notifytime 0', 'set hero_actions_debug 1']
def at(t, command):
    cfg.append('in %g %s' % (t, command))
at(12, 'changehero juliet')
at(13, 'poke_csqc g_uiDesktop.vguiWidget::__mm_bVisible=0')
at(14, 'setang "0 0 0"')
at(14.9, 's_show 2')
at(17, '+attack')
at(17.1, '-attack')
at(18.2, '+attack')
at(18.3, '-attack')
at(18.35, 'echo AUDIO_FIRE_BEFORE_GUARD')
at(18.4, '+hero_guard')
at(18.55, 'echo AUDIO_FIRE_AFTER_GUARD')
at(18.75, 'echo AUDIO_FIRE_WINDOW_END')
at(20, '-hero_guard')
at(22, '+attack')
at(22.1, '-attack')
at(22.3, 'echo AUDIO_CHARGING_BEFORE_STORE')
at(22.5, '+hero_guard')
at(22.7, 'echo AUDIO_CHARGING_AFTER_STORE')
at(23, 'echo AUDIO_STORE_WINDOW_END')
at(23.1, 's_show 0')
at(23.2, '-hero_guard')
at(24, 'quit')
(ROOT / 'base/guard_shot_audio_test.cfg').write_text('\n'.join(cfg)+'\n')
log = ROOT / 'base/guard_shot_audio_test.log'
log.unlink(missing_ok=True)
args = [str(ROOT/'fteqw64.exe'), '-basedir', str(ROOT), '-manifest', str(ROOT/'base.fmf'),
        '-nohome', '-window', '-nojoy', '-nomouse', '-width', '960', '-height', '540']
settings = {'cfg_save_auto':'0', 'log_name':'guard_shot_audio_test', 'log_enable':'1',
            'sv_public':'0', 'maxclients':'4', 'motdfile':'', 'sv_cheats':'1',
            'volume':'0.05', 'bgmvolume':'0', 'pm_thirdPerson':'0'}
for key, value in settings.items():
    args += ['+set', key, value]
args += ['+map', 'ai', '+exec', 'guard_shot_audio_test.cfg']
env = os.environ.copy()
env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
with (BUILD/'stdout.log').open('w') as output:
    process = subprocess.Popen(args, cwd=ROOT, env=env, stdout=output, stderr=subprocess.STDOUT,
                               creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        code = process.wait(timeout=45)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
        code = -1
text = log.read_text(errors='replace') if log.exists() else ''
(BUILD/'runtime.log').write_text(text)
def window(start, end):
    return text.split(start, 1)[1].split(end, 1)[0] if start in text and end in text else ''
fire = 'weapons/julietcharge_fire.ogg'
charge = 'weapons/julietcharge_loop.wav'
checks = {
    'engine_exited': code == 0,
    'shot_playing_before_guard': fire in window('AUDIO_FIRE_BEFORE_GUARD', 'AUDIO_FIRE_AFTER_GUARD'),
    'shot_continues_after_guard': fire in window('AUDIO_FIRE_AFTER_GUARD', 'AUDIO_FIRE_WINDOW_END'),
    'charging_before_store': charge in window('AUDIO_CHARGING_BEFORE_STORE', 'AUDIO_CHARGING_AFTER_STORE'),
    'charging_stops_when_stored': bool(window('AUDIO_CHARGING_AFTER_STORE', 'AUDIO_STORE_WINDOW_END'))
        and charge not in window('AUDIO_CHARGING_AFTER_STORE', 'AUDIO_STORE_WINDOW_END'),
    'guard_accepted': text.count('[hero_actions] guard=1') >= 2,
}
result = {'ok':all(checks.values()), 'checks':checks}
(BUILD/'result.json').write_text(json.dumps(result, indent=2))
print(json.dumps(result))
raise SystemExit(0 if result['ok'] else 1)
