"""Capture real LAN discovery from the WebCore bridge, without legacy browser init."""
import argparse
from pathlib import Path
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--exe', default='fteqw-world.exe')
    parser.add_argument('--require-source', help='Require discovery through this local adapter address')
    args = parser.parse_args()
    out = ROOT / 'worldsrc/build/lobby-network' / Path(args.exe).stem
    out.mkdir(parents=True, exist_ok=True)
    page = ROOT / 'base/data/web/lobby-network-probe.html'
    cfg = ROOT / 'base/lobby-network-probe.cfg'
    if page.exists() or cfg.exists():
        raise RuntimeError('A discovery probe is already present')
    udp = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    udp.bind(('', 29091))
    udp.settimeout(.2)
    process = None
    sources = []
    try:
        page.write_text('''<!doctype html><html><body>LAN probe<script>
requestAnimationFrame(function () { fte_query('hostcache_refresh'); });
</script></body></html>''', encoding='utf-8')
        cfg.write_text('''cfg_save_auto 0
set webcore_menumap ""
set lobby_port 29091
set webcore_menu_url "fte://data/web/lobby-network-probe.html"
in 2 menu_webcore
in 7 quit
''', encoding='ascii')
        with (out/'stdout.log').open('w') as stdout, (out/'stderr.log').open('w') as stderr:
            process = subprocess.Popen([str(ROOT/args.exe), '-basedir', str(ROOT),
                '-nohome', '-noupdates', '-nosound', '-nojoy', '-window', '-width', '320', '-height', '240',
                '+set', 'cfg_save_auto', '0', '+exec', cfg.name], cwd=str(out),
                stdout=stdout, stderr=stderr, creationflags=subprocess.CREATE_NO_WINDOW)
            deadline = time.monotonic()+20
            while time.monotonic()<deadline and process.poll() is None:
                try:
                    data, peer = udp.recvfrom(2048)
                    if data.startswith(b'\xff\xff\xff\xffgetinfo'):
                        sources.append(peer[0])
                except socket.timeout:
                    pass
            if process.poll() is None:
                raise RuntimeError('Discovery probe timed out')
        assert process.returncode == 0, process.returncode
        assert any(ip != '127.0.0.1' for ip in sources), 'Only localhost discovery: '+repr(sources)
        if args.require_source:
            assert args.require_source in sources, 'Missing required adapter '+args.require_source+': '+repr(sources)
        print('PASS: WebCore discovery emitted a LAN broadcast; observed sources:', sorted(set(sources)))
    finally:
        if process and process.poll() is None:
            process.kill(); process.wait()
        udp.close()
        page.unlink(missing_ok=True)
        cfg.unlink(missing_ok=True)

if __name__ == '__main__':
    main()
