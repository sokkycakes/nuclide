"""Record a real QWD and check that its recording player's pose is animated.

Uses an isolated instrumented client; retains logs and recording under
worldsrc/build/demo-animation. Run with Python on Windows.
"""
from pathlib import Path
import ctypes
import json
import re
import socket
import struct
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'worldsrc/build/demo-animation' / time.strftime('%Y%m%d-%H%M%S')
OUT.mkdir(parents=True)
NAME = 'demo_anim_' + OUT.name.replace('-', '_')
configs = []
processes = []


def compile_client():
    folder = ROOT / 'base/src/client'
    source = (folder / 'progs.src').read_text().replace(
        '#endlist', '../../../Tools/tests/demo_animation_client.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', dir=folder, delete=False) as f:
        f.write(source)
        path = Path(f.name)
    try:
        output = ROOT / 'base/maps' / (NAME + '.dat')
        result = subprocess.run([str(ROOT/'fteqcc.exe'), '-srcfile', path.name,
                                 '-o', str(output)], cwd=folder, capture_output=True)
        (OUT/'compile.log').write_bytes(result.stdout + result.stderr)
        assert result.returncode == 0, 'Probe compilation failed'
        return output
    finally:
        path.unlink()


def cache_client(path):
    api = ctypes.WinDLL('advapi32', use_last_error=True)
    provider, digest = ctypes.c_void_p(), ctypes.c_void_p()
    assert api.CryptAcquireContextW(ctypes.byref(provider), None, None, 1, 0xf0000000)
    try:
        assert api.CryptCreateHash(provider, 0x8002, None, 0, ctypes.byref(digest))
        data = path.read_bytes()
        assert api.CryptHashData(digest, data, len(data), 0)
        value, size = ctypes.create_string_buffer(16), ctypes.c_uint(16)
        assert api.CryptGetHashParam(digest, 2, value, ctypes.byref(size), 0)
        a, b, c, d = struct.unpack('<4I', value.raw)
        cache = ROOT/'base/csprogsvers'/('%x.dat' % (a ^ b ^ c ^ d))
        if cache.exists():
            assert cache.read_bytes() == data
        else:
            cache.write_bytes(data)
    finally:
        if digest:
            api.CryptDestroyHash(digest)
        api.CryptReleaseContext(provider, 0)


def launch(role, commands, actions):
    prefix = NAME + '_' + role
    action = ROOT/'base'/(prefix+'_actions.cfg')
    action.write_text('\n'.join(actions)+'\n')
    cfg = ROOT/'base'/(prefix+'.cfg')
    cfg.write_text('\n'.join([
        'cfg_save_auto 0', 'log_enable 1', 'log_name '+prefix,
        'cl_maxfps 60', 'cl_idlefps 60', 'set webcore_menumap ""',
        'set webcore_hud 0', 'set webcore_menu_enabled 0',
        'set demo_anim_actions '+action.name] + commands)+'\n')
    configs.extend([action, cfg])
    with (OUT/(role+'.stdout')).open('w') as stream:
        proc = subprocess.Popen([str(ROOT/'fteqw64.exe'), '-basedir', str(ROOT),
            '-manifest', str(ROOT/'base.fmf'), '-nohome', '-noupdates',
            '-window', '-width', '640', '-height', '480', '-nosound', '-nojoy',
            '-ip', '127.0.0.1', '-port', str(port), '+exec', cfg.name],
            cwd=OUT, stdout=stream, stderr=subprocess.STDOUT,
            creationflags=subprocess.CREATE_NO_WINDOW)
        processes.append(proc)
        proc.wait(timeout=50)
    log = (ROOT/'base'/(prefix+'.log')).read_text(errors='replace')
    (OUT/(role+'.log')).write_text(log)
    assert proc.returncode == 0, role+' failed'
    return log


try:
    client = compile_client()
    cache_client(client)
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    recorded = launch('record', [
        'sv_public 0', 'maxplayers 4', 'spectator 0', 'name AnimationRecorder',
        'set g_gametype duel', 'deathmatch 1', 'sv_cheats 1',
        'sv_progs progs.dat', 'sv_csqc_progname maps/'+client.name,
        'map duel_alley.bsp'], [
        'in 1 record '+NAME, 'in 2 cmd play', 'in 3 cmd changehero hero_vagrant',
        'in 4 hideArenaSelectionMenu',
        'in 7 +forward', 'in 8 -forward', 'in 9 +moveleft',
        'in 10 -moveleft', 'in 11 +jump', 'in 11.3 -jump',
        'in 14 stop', 'in 16 quit'])
    demos = list((ROOT/'base').glob(NAME+'.qwd*'))
    assert len(demos) == 1, 'Expected one recorded QWD'
    (OUT/demos[0].name).write_bytes(demos[0].read_bytes())
    replay = launch('replay', ['cl_nocsqc 0', 'playdemo '+demos[0].name], ['in 11 quit'])
    rows = re.findall(r'DEMO_ANIM owner=(\S+) updates=(\S+) frame=(\S+) clock=(\S+) speed=(\S+) health=(\S+)', replay)
    checks = {
        'recorder_drawn': len(rows) >= 10,
        'recorder_animations_advance': bool(rows) and float(rows[-1][1]) > 30,
        'recorder_pose_changes': len({r[2] for r in rows}) >= 2,
        'recorder_animation_clock_changes': len({r[3] for r in rows}) >= 5,
        'recorded_movement_present': any(float(r[4]) > 20 for r in rows),
        'living_hero_present': any(float(r[5]) > 0 for r in rows),
        'no_playback_physics': 'DEMO_ANIM_UNEXPECTED_PHYSICS' not in replay,
        'no_runtime_errors': not any(e in recorded+replay for e in
            ['QC Exception', 'NULL function', 'CSQC_Abort', 'Host_Error', 'Illegible server message']),
    }
    (OUT/'result.json').write_text(json.dumps(checks, indent=2))
    print(json.dumps(checks, indent=2), flush=True)
    print(OUT, flush=True)
    assert all(checks.values()), 'Playback regression failed'
finally:
    for proc in processes:
        if proc.poll() is None:
            proc.kill()
            proc.wait()
    for cfg in configs:
        cfg.unlink(missing_ok=True)
