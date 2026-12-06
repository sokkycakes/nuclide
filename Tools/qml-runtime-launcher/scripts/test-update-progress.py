"""Check live progress while a local server pauses between nested-path files."""
import argparse
import hashlib
import http.server
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("launcher", type=Path)
    args = parser.parse_args()
    payload = b"progress fixture\n" * 8192
    kept = b"already installed\n"
    manifest = {}
    reached = [threading.Event(), threading.Event()]
    resume = [threading.Event(), threading.Event()]
    requested = []

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            requested.append(self.path)
            if self.path == "/manifest.json":
                body = json.dumps(manifest).encode()
            elif self.path == "/skip":
                body = b"should-not-download"
            else:
                index = int(self.path[1:])
                reached[index].set()
                if not resume[index].wait(15):
                    return
                body = payload
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    base = "http://127.0.0.1:" + str(server.server_port)
    try:
        with tempfile.TemporaryDirectory(prefix="stiletto-progress-") as directory:
            root = Path(directory)
            exe = root / "NuclideLauncher.exe"
            shutil.copy2(args.launcher, exe)
            (root / "app").mkdir()
            (root / "app/config.json").write_text(json.dumps({"manifestURL": base + "/manifest.json"}))
            (root / "game/base/gfx").mkdir(parents=True)
            (root / "game/base/gfx/keep.dat").write_bytes(kept)
            manifest.update(version="progress-test", files=[{
                "path": "base/gfx/file%d.dat" % i, "url": base + "/" + str(i),
                "sha256": hashlib.sha256(payload).hexdigest(),
                "size": len(payload),
            } for i in range(2)] + [{
                "path": "base/gfx/keep.dat", "url": base + "/skip",
                "sha256": hashlib.sha256(kept).hexdigest(),
                "size": len(kept),
            }])
            for verify in (True, False):
                for event in reached + resume:
                    event.clear()
                requested.clear()
                for i in range(2):
                    installed = root / ("game/base/gfx/file%d.dat" % i)
                    if installed.exists():
                        installed.unlink()
                (root / "apply.request").write_text("1" if verify else "skip-checksums")
                process = subprocess.Popen([str(exe)], cwd=root, creationflags=subprocess.CREATE_NO_WINDOW)
                try:
                    # Both files must be requested before either body is released.
                    for i in range(2):
                        assert reached[i].wait(10), "Updater never requested file %d" % i
                    for attempt in range(20):
                        try:
                            status = json.loads((root / "apply-status.json").read_text())
                            break
                        except (OSError, json.JSONDecodeError):
                            time.sleep(0.01)
                    else:
                        raise AssertionError("status was not readable")
                    assert status["phase"] == "download", status
                    assert status["message"].startswith("Downloading "), status
                    assert 0 <= status["progress"] < 0.95, status
                    for event in resume:
                        event.set()
                    assert process.wait(timeout=10) == 0
                    status = json.loads((root / "apply-status.json").read_text())
                    assert status["phase"] == "done" and status["progress"] == 1.0, status
                    for i in range(2):
                        assert (root / ("game/base/gfx/file%d.dat" % i)).read_bytes() == payload
                    assert (root / "game/base/gfx/keep.dat").read_bytes() == kept
                    assert "/skip" not in requested, requested
                    print("PASS: parallel download, skipped unchanged file, live progress; verify =", verify)
                finally:
                    for event in resume:
                        event.set()
                    if process.poll() is None:
                        process.kill()
                        process.wait()
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    main()
