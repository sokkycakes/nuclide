"""Exercise retries, late failures, and cached downloads with the real updater."""
import argparse
from collections import Counter
import hashlib
import http.server
import json
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import threading


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("launcher", type=Path)
    args = parser.parse_args()
    manifest = {}
    requests = Counter()
    modes = {}
    payload = b"texture fixture\n" * 4096

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            requests[self.path] += 1
            mode = modes.get(self.path)
            first = requests[self.path] == 1
            if mode == "missing" or (mode == "busy" and first):
                self.send_response(404 if mode == "missing" else 503)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            body = json.dumps(manifest).encode() if self.path == "/manifest.json" else payload
            if mode == "corrupt" and first:
                body = b"!" * len(body)
            if mode == "short":
                body = body[:20]
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if mode == "disconnect" and first:
                self.wfile.write(body[:20])
                self.wfile.flush()
                self.connection.shutdown(socket.SHUT_RDWR)
                self.connection.close()
            else:
                self.wfile.write(body)

        def log_message(self, *args):
            pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    base = "http://127.0.0.1:" + str(server.server_port)

    def setup(directory, count=1):
        root = Path(directory)
        shutil.copy2(args.launcher, root / "NuclideLauncher.exe")
        (root / "app").mkdir()
        (root / "app/config.json").write_text(json.dumps({"manifestURL": base + "/manifest.json"}))
        (root / "game/base/textures").mkdir(parents=True)
        (root / "game/version.txt").write_text("old-version")
        manifest.clear()
        manifest.update(version="recovery-test", files=[{
            "path": "base/textures/%d.tga" % i,
            "url": base + "/%d.tga" % i,
            "sha256": hashlib.sha256(payload).hexdigest(),
            "size": len(payload),
        } for i in range(count)])
        requests.clear()
        modes.clear()
        return root

    def run(root, expected=0, skip=False):
        result = subprocess.run([str(root / "NuclideLauncher.exe"), "--apply"] +
                                (["--skip-checksums"] if skip else []),
                                cwd=root, timeout=40, creationflags=subprocess.CREATE_NO_WINDOW)
        status = json.loads((root / "apply-status.json").read_text())
        assert result.returncode == expected, (result.returncode, status)
        assert status["phase"] == ("done" if expected == 0 else "error"), status
        assert (root / "game/version.txt").read_text() == ("old-version" if expected else "recovery-test")
        return status

    try:
        for mode in ("busy", "disconnect", "corrupt"):
            with tempfile.TemporaryDirectory(prefix="updater-retry-") as directory:
                root = setup(directory)
                modes["/0.tga"] = mode
                run(root)
                assert requests["/0.tga"] == 2, requests
                assert (root / "game/base/textures/0.tga").read_bytes() == payload
                print("PASS: automatic recovery from", mode)

        for skip in (False, True):
            with tempfile.TemporaryDirectory(prefix="updater-resume-") as directory:
                root = setup(directory, 24)
                target = root / "game/base/textures/23.tga"
                target.write_bytes(b"old texture")
                modes["/23.tga"] = "missing"
                status = run(root, expected=8, skip=skip)
                assert "HTTP 404" in status["message"] and "23.tga" in status["message"], status
                assert "press Retry" in status["message"], status
                assert requests["/23.tga"] == 3, requests
                assert target.read_bytes() == b"old texture"
                # More than 95% of files completed, but none of this game phase
                # may replace the current install until all downloads succeed.
                for i in range(23):
                    path = root / ("game/base/textures/%d.tga" % i)
                    assert not path.exists(), path
                    assert Path(str(path) + ".partial").read_bytes() == payload
                assert not Path(str(target) + ".partial").exists()
                # Even with fresh-download checksums off, a corrupted cache
                # must be discarded. Simulate a damaged cached texture.
                (root / "game/base/textures/0.tga.partial").write_bytes(b"!" * len(payload))
                modes.clear()
                requests.clear()
                run(root, skip=skip)
                assert requests == Counter({"/manifest.json": 1, "/0.tga": 1, "/23.tga": 1}), requests
                for i in range(24):
                    path = root / ("game/base/textures/%d.tga" % i)
                    assert path.read_bytes() == payload
                    assert not Path(str(path) + ".partial").exists()
                print("PASS: late failure preserves downloads; restart fetches only missing/damaged files; skip =", skip)

        with tempfile.TemporaryDirectory(prefix="updater-size-") as directory:
            root = setup(directory)
            modes["/0.tga"] = "short"
            status = run(root, expected=8, skip=True)
            assert "size does not match" in status["message"], status
            assert requests["/0.tga"] == 3, requests
            assert not (root / "game/base/textures/0.tga").exists()
            assert not (root / "game/base/textures/0.tga.partial").exists()
            print("PASS: incomplete payload rejected even with checksums off")

        with tempfile.TemporaryDirectory(prefix="updater-cache-") as directory:
            root = setup(directory)
            manifest["files"][0].pop("sha256")
            (root / "game/base/textures/0.tga.partial").write_bytes(b"!" * len(payload))
            run(root)
            assert requests["/0.tga"] == 1, requests
            assert (root / "game/base/textures/0.tga").read_bytes() == payload
            print("PASS: cache without manifest hash is never reused")

        with tempfile.TemporaryDirectory(prefix="updater-disk-") as directory:
            root = setup(directory)
            # A directory at the download path produces a real Windows file
            # creation failure without requiring an elevated process.
            (root / "game/base/textures/0.tga.partial").mkdir()
            status = run(root, expected=8)
            assert "Creating download file (Windows error" in status["message"], status
            assert "0.tga" in status["message"], status
            print("PASS: file-write failures include the Windows error and filename")
    finally:
        server.shutdown()
        server.server_close()
        thread.join()


if __name__ == "__main__":
    main()
