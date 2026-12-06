"""Exercise the native updater against a local HTTP fixture (no Qt required)."""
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
    payload = b"new update contents\n"
    manifest = {}

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            body = json.dumps(manifest).encode() if self.path == "/manifest.json" else payload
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
        # Each case starts with an existing install: failures must not replace it.
        cases = [
            ("verified-good", "1", True, False, True),
            ("verified-mismatch", "1", False, False, False),
            ("skip-mismatch", "skip-checksums", False, False, True),
            ("unknown-request", "unknown", False, False, False),
            ("empty-request", "", False, False, False),
            ("near-match-request", "skip-checksums!", False, False, False),
            ("direct-apply", None, False, True, False),
            ("direct-ignores-skip", "skip-checksums", False, True, False),
        ]
        for name, request, matching_hash, direct, succeeds in cases:
            with tempfile.TemporaryDirectory(prefix="stiletto-checksum-") as directory:
                root = Path(directory)
                exe = root / "NuclideLauncher.exe"
                shutil.copy2(args.launcher, exe)
                (root / "app").mkdir()
                (root / "game/base/gfx").mkdir(parents=True)
                (root / "game/base/gfx/test.dat").write_bytes(b"old install")
                (root / "game/version.txt").write_text("old-version")
                (root / "app/config.json").write_text(json.dumps({"manifestURL": base + "/manifest.json"}))
                if request is not None:
                    (root / "apply.request").write_text(request)
                manifest.clear()
                manifest.update(version="test-version", files=[{
                    "path": "base/gfx/test.dat", "url": base + "/test.dat",
                    "sha256": hashlib.sha256(payload).hexdigest() if matching_hash else "0" * 64,
                }])
                result = subprocess.run([str(exe)] + (["--apply"] if direct else []),
                                        cwd=root, timeout=30, creationflags=subprocess.CREATE_NO_WINDOW)
                status = json.loads((root / "apply-status.json").read_text())
                assert result.returncode == (0 if succeeds else 9), (name, result.returncode, status)
                assert status["phase"] == ("done" if succeeds else "error"), (name, status)
                if not succeeds:
                    assert "SHA256 mismatch" in status["message"], (name, status)
                assert (root / "game/base/gfx/test.dat").read_bytes() == (payload if succeeds else b"old install"), name
                assert (root / "game/version.txt").read_text().strip() == ("test-version" if succeeds else "old-version"), name
                assert not (root / "game/base/gfx/test.dat.partial").exists(), name
                if not direct:
                    assert not (root / "apply.request").exists(), name
                print("PASS:", name)
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    main()
