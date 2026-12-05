"""Check that a listen host does not resend file-backed FTEW geometry.

Use --expect-stream with an old host as a negative control. The joining client
can remain on the old executable, proving that the fix belongs to the host.
Logs and rendered captures are retained under worldsrc/build/ftew-join-geometry.
"""
from pathlib import Path
import argparse
import json
import os
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(__doc__)
    parser.add_argument('--host-exe', default='fteqw64.exe')
    parser.add_argument('--client-exe', default='fteqw64.exe')
    parser.add_argument('--map', default='neden_1.ftew')
    parser.add_argument('--expect-stream', action='store_true')
    parser.add_argument('--csqc', action='store_true', help='Use the normal game renderer')
    parser.add_argument('--rejoin', action='store_true', help='Also disconnect and join a second time')
    args = parser.parse_args()
    label = ('before' if args.expect_stream else 'after') + '-' + Path(args.map).stem
    out = ROOT / 'worldsrc/build/ftew-join-geometry' / (time.strftime('%Y%m%d-%H%M%S') + '-' + label)
    out.mkdir(parents=True)
    prefix = 'ftew_join_' + out.name.replace('-', '_')
    processes, streams, configs = [], [], []
    env = dict(os.environ, PATH='C:/msys64/mingw64/bin;' + os.environ.get('PATH', ''))
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]

    def readlog(role):
        path = ROOT / 'base' / (prefix + '_' + role + '.log')
        return path.read_text(errors='replace') if path.exists() else ''

    def launch(role, exe, commands, extra=()):
        name = prefix + '_' + role
        cfg = ROOT / 'base' / (name + '.cfg')
        configs.append(cfg)
        common = ['wait', 'cfg_save_auto 0', 'log_enable 1', 'developer 0',
                  'ruleset_allow_in 1', 'sv_public 0', 'cl_maxfps 60', 'cl_idlefps 60',
                  'set webcore_menumap ""', 'set webcore_hud 0',
                  'set webcore_menu_enabled 0', 'set cl_webcore_arena_ui 0',
                  'con_notifytime 0', 'show_fps 0', 'viewsize 120']
        cfg.write_text('\n'.join(common + commands) + '\n')
        (out / (role + '.cfg')).write_bytes(cfg.read_bytes())
        cmd = [str(ROOT / exe), '-basedir', str(ROOT), '-manifest', str(ROOT / 'base.fmf'),
               '-nohome', '-noupdates', '-nosound', '-nojoy', '-nomouse',
               '-window', '-width', '960', '-height', '720',
               '+set', 'cfg_save_auto', '0', '+set', 'log_name', name]
        cmd += list(extra) + ['+exec', cfg.name]
        stream = (out / (role + '.stdout')).open('w')
        streams.append(stream)
        proc = subprocess.Popen(cmd, cwd=out, env=env, stdout=stream,
                                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        processes.append(proc)
        return proc

    try:
        # Use the client-capable executable as a listen server: a dedicated
        # server omits visual patches and cannot reproduce this bug.
        host = launch('host', args.host_exe,
                      ['maxclients 4', 'maxspectators 4', 'name GeometryHost',
                       'sv_progs progs.dat', 'sv_csqc_progname csprogs.dat',
                       'map ' + args.map, 'echo FTEW_JOIN_HOST_READY',
                       'in 35 quit'],
                      ['-ip', '127.0.0.1', '-port', str(port), '+set', 'vid_renderer', 'headless'])
        deadline = time.monotonic() + 25
        while time.monotonic() < deadline:
            if 'FTEW_JOIN_HOST_READY' in readlog('host'):
                break
            if host.poll() is not None:
                raise AssertionError('Host exited before loading; see ' + str(out))
            time.sleep(.1)
        assert 'FTEW_JOIN_HOST_READY' in readlog('host'), 'Host load timed out'
        captures = (3, 6, 10, 21) if args.rejoin else (3, 6, 10)
        guest = launch('guest', args.client_exe,
                       ['name GeometryGuest', 'spectator 1', 'cl_nocsqc %d' % (not args.csqc),
                        'cl_shownet 2', 'rate 30000', 'connect 127.0.0.1:' + str(port)] +
                       ['in %s screenshot %s_guest_%s.png' % (t, prefix, t) for t in captures] +
                       (['in 11 disconnect', 'in 12 connect 127.0.0.1:' + str(port),
                         'in 22 echo FTEW_JOIN_GUEST_ALIVE', 'in 23 quit'] if args.rejoin else
                        ['in 11 echo FTEW_JOIN_GUEST_ALIVE', 'in 12 quit']),
                       ['+set', 'vid_renderer', 'gl'])
        guest.wait(timeout=30)
        guestlog = readlog('guest')
        hostlog = readlog('host')
        messages = guestlog.count(':svcfte_brushedit')
        checks = {
            'host_loaded': 'FTEW loaded maps/' + args.map in hostlog,
            'guest_loaded': 'FTEW loaded maps/' + args.map in guestlog,
            'guest_spawned': 'GeometryGuest connected' in hostlog,
            'guest_responsive': 'FTEW_JOIN_GUEST_ALIVE' in guestlog and guest.returncode == 0,
            'expected_replication': messages > 0 if args.expect_stream else messages == 0,
        }
        if args.csqc:
            checks['game_renderer_initialized'] = guestlog.count('CSQC_WorldLoaded') >= (2 if args.rejoin else 1)
        if args.rejoin:
            checks['joined_twice'] = hostlog.count('GeometryGuest connected') == 2
        for t in captures:
            path = ROOT / 'base' / ('%s_guest_%s.png' % (prefix, t))
            checks['capture_%s' % t] = path.exists()
            if path.exists():
                (out / ('guest_%s.png' % t)).write_bytes(path.read_bytes())
                path.unlink()
        checks['no_runtime_errors'] = not any(error in hostlog + guestlog for error in
            ('QC Exception', 'CSQC_Abort', 'Host_Error', 'Host_EndGame'))
        result = dict(ok=all(checks.values()), map=args.map, host=args.host_exe,
                      client=args.client_exe, brush_edit_messages=messages, checks=checks)
        (out / 'result.json').write_text(json.dumps(result, indent=2))
        print(json.dumps(result, indent=2), flush=True)
        print(out, flush=True)
        return 0 if result['ok'] else 1
    finally:
        for proc in processes:
            if proc.poll() is None:
                proc.kill()
            proc.wait()
        for stream in streams:
            stream.close()
        for role in ('host', 'guest'):
            (out / (role + '.log')).write_text(readlog(role))
        for cfg in configs:
            cfg.unlink(missing_ok=True)


if __name__ == '__main__':
    raise SystemExit(main())
