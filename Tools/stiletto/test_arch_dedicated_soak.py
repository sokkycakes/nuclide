"""Run the eight-bot Archstiletto dedicated-server crash reproduction."""
import argparse
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / 'worldsrc/build/arch-crash'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--seconds', type=int, default=600)
    parser.add_argument('--port', type=int, default=27530)
    args = parser.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    # Fail before launching if another server already owns the requested port.
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
        probe.bind(('127.0.0.1', args.port))
    command = [str(ROOT / 'fteqw-world-server.exe'), '-basedir', '.', '-manifest',
               'base.fmf', '-nohome']
    settings = {'sv_public': 0, 'net_enable': 1, 'sv_port': args.port, 'rcon_password': 'x',
        'sv_progs': 'progs.dat', 'sv_csqc_progname': 'csprogs.dat', 'bot_enable': 1,
        'bot_minClients': 8, 'bot_hero': 'random', 'bot_skill': 3, 'bot_stiletto': 1,
        'maxclients': 16, 'sv_playerslots': 16, 'deathmatch': 1, 'teamplay': 0,
        'g_gametype': 'archstiletto', 'arena_roundTime': 900, 'log_enable': 1,
        'log_name': 'arch_crash_fixed', 'cfg_save_auto': 0}
    for key, value in settings.items():
        command += ['+set', key, str(value)]
    command += ['+map', 'arch_alley.ftew']
    env = os.environ.copy()
    env['PATH'] = 'C:/msys64/mingw64/bin;' + env.get('PATH', '')
    start = time.monotonic()
    samples = []
    passed = False
    with (BUILD / 'soak-stdout.log').open('w') as output, socket.socket(
            socket.AF_INET, socket.SOCK_DGRAM) as udp:
        udp.settimeout(2)
        process = subprocess.Popen(command, cwd=ROOT, env=env, stdout=output,
            stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            while time.monotonic() - start < args.seconds:
                if process.poll() is not None:
                    raise RuntimeError('Server exited unexpectedly: {}'.format(process.returncode))
                time.sleep(5)
                udp.sendto(b'\xff\xff\xff\xffrcon x serverinfo\n', ('127.0.0.1', args.port))
                raw = re.sub(r'\^\d', '', udp.recv(65535).decode('utf-8', 'replace'))
                sample = {'elapsed': round(time.monotonic() - start, 2), 'serverinfo': raw}
                samples.append(sample)
                (BUILD / 'soak-samples.json').write_text(json.dumps(samples, indent=2))
                if len(samples) % 6 == 0:
                    fields = dict(re.findall(r'^(arena_state|arch_boss|arch_alive|arch_remaining)\s+(.+)$', raw, re.M))
                    print('{}s {}'.format(round(sample['elapsed']), fields), flush=True)
            passed = any(re.search(r'^arena_state\s+LIVE$', x['serverinfo'], re.M) for x in samples)
        finally:
            alive = process.poll() is None
            if alive:
                udp.sendto(b'\xff\xff\xff\xffrcon x quit\n', ('127.0.0.1', args.port))
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()
            result = {'passed': passed and alive and process.returncode == 0,
                      'elapsed': round(time.monotonic() - start, 2),
                      'samples': len(samples), 'exit': process.returncode,
                      'stopped_by_test': alive, 'command': command}
            (BUILD / 'soak-result.json').write_text(json.dumps(result, indent=2))
            print(json.dumps(result), flush=True)
    return 0 if result['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
