"""Verify a live LAN host reaches the native WebCore lobby-list bridge."""
import argparse
import json
from pathlib import Path
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--expect-host', required=True)
    parser.add_argument('--exe', default='fteqw-world.exe')
    parser.add_argument('--port', type=int, default=27501)
    args = parser.parse_args()
    out = ROOT/'worldsrc/build/lobby-network'/('live-discovery-'+Path(args.exe).stem)
    out.mkdir(parents=True, exist_ok=True)
    page = ROOT/'base/data/web/lobby-live-probe.html'
    cfg = ROOT/'base/lobby-live-probe.cfg'
    if page.exists() or cfg.exists():
        raise RuntimeError('Live discovery probe already present')
    process = None
    try:
        page.write_text('''<!doctype html><html><body><script>
requestAnimationFrame(function () {
  fte_query('hostcache_refresh');
  setInterval(function () { requestAnimationFrame(function () {
    var cache = JSON.parse(fte_query('gethostcache') || '[]');
    for (var i = 0; i < cache.length; i++) {
      if (cache[i].addr === EXPECT_HOST) fte_query('cbuf:quit');
    }
  }); }, 500);
});
</script></body></html>'''.replace('EXPECT_HOST', json.dumps(args.expect_host)))
        cfg.write_text('''cfg_save_auto 0
set webcore_menumap ""
set lobby_port LOBBY_PORT
set webcore_menu_url "fte://data/web/lobby-live-probe.html"
in 2 menu_webcore
'''.replace('LOBBY_PORT', str(args.port)))
        with (out/'stdout.log').open('w') as log:
            process = subprocess.Popen([str(ROOT/args.exe), '-basedir', str(ROOT),
                '-nohome', '-noupdates', '-nosound', '-nojoy', '-window', '-width', '320', '-height', '240',
                '+set', 'cfg_save_auto', '0', '+exec', cfg.name], cwd=out, stdout=log,
                stderr=subprocess.STDOUT, creationflags=subprocess.CREATE_NO_WINDOW)
            deadline = time.monotonic()+12
            while process.poll() is None and time.monotonic() < deadline:
                time.sleep(.1)
        # Only the matched cache entry issues quit; failure stays open until cleanup.
        assert process.poll() == 0, 'Expected host was not found by the WebCore bridge'
        print('PASS: native WebCore LAN list contains', args.expect_host)
    finally:
        if process and process.poll() is None:
            process.kill(); process.wait()
        page.unlink(missing_ok=True)
        cfg.unlink(missing_ok=True)

if __name__ == '__main__':
    main()
