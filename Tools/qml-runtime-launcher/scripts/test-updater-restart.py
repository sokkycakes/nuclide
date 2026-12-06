"""Apply installs a new launcher exe, then that exe downloads the remaining files."""
import argparse
import hashlib
import http.server
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("launcher", type=Path)
    args = parser.parse_args()
    clean = args.launcher.read_bytes()
    payload = b"game payload\n"
    manifest = {}
    requested = []

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            requested.append(self.path)
            if self.path == "/manifest.json":
                body = json.dumps(manifest).encode()
            elif self.path == "/self":
                body = clean
            else:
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
        with tempfile.TemporaryDirectory(prefix="stiletto-restart-") as directory:
            root = Path(directory)
            exe = root / "NuclideLauncher.exe"
            shutil.copy2(args.launcher, exe)
            # Trailing bytes keep the PE runnable while changing the on-disk hash.
            with exe.open("ab") as handle:
                handle.write(b"installed-overlay")
            (root / "app").mkdir()
            (root / "app/config.json").write_text(json.dumps({"manifestURL": base + "/manifest.json"}))
            (root / "apply.request").write_text("1")
            manifest.update(version="restart-test", files=[
                {
                    "path": "base/gfx/payload.dat",
                    "url": base + "/payload",
                    "sha256": hashlib.sha256(payload).hexdigest(),
                    "size": len(payload),
                },
                {
                    "path": "launcher/NuclideLauncher.exe",
                    "url": base + "/self",
                    "sha256": hashlib.sha256(clean).hexdigest(),
                    "size": len(clean),
                },
            ])
            result = subprocess.run([str(exe)], cwd=root, timeout=30,
                                    creationflags=subprocess.CREATE_NO_WINDOW)
            status = json.loads((root / "apply-status.json").read_text())
            manifests = [i for i, path in enumerate(requested) if path == "/manifest.json"]
            assert result.returncode == 0, (result.returncode, status, requested)
            assert status["phase"] == "done", status
            assert len(manifests) >= 2, requested
            assert requested.index("/self") < manifests[1], requested
            assert requested.index("/payload") > manifests[1], requested
            assert exe.read_bytes() == clean
            assert (root / "game/base/gfx/payload.dat").read_bytes() == payload
            assert (root / "game/version.txt").read_text().strip() == "restart-test"
            print("PASS: updater replaced itself before downloading the game file")
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    main()
