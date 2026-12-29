"""Restore the released Linux and Windows engine for a game-only playtest update."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import urllib.request
import zlib


def check(data, digest):
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError("release checksum mismatch")


def restore(url, revision, destination):
    def read(name):
        with urllib.request.urlopen(f"{url}/{name}", timeout=60) as response:
            return response.read()

    manifest = json.loads(read("manifest.json"))
    previous = manifest["commit"]
    if not re.fullmatch("[0-9a-f]{40}", previous):
        raise ValueError("invalid release commit")
    subprocess.run(["git", "merge-base", "--is-ancestor", previous, "HEAD"], check=True)
    subprocess.run(["git", "diff", "--quiet", previous, "HEAD", "--",
                    "Tools/playtest-launcher/build.sh",
                    "Tools/playtest-launcher/tools/build_bulwark.sh",
                    "Tools/playtest-launcher/tools/build_bulwark_windows.sh",
                    "Tools/playtest-launcher/tools/llvm-mingw.sh"], check=True)
    files = {f["path"]: f for f in manifest["files"] if f["path"].startswith("bulwark/")}
    for required in ("bulwark/bulwark", "bulwark/bulwark-ded", "bulwark/bulwark.exe",
                     "bulwark/bulwark-ded.exe", "bulwark/VERSION.txt"):
        if required not in files:
            raise ValueError(f"missing {required}")
    check((revision + "\n").encode(), files["bulwark/VERSION.txt"]["sha256"])
    for index in sorted({f["pack"] for f in files.values()}):
        name = manifest["packs"][index]["name"]
        if not re.fullmatch(r"pack-[0-9a-f]{20}\.bin", name):
            raise ValueError("invalid pack name")
        pack = read(name)
        for path, entry in files.items():
            if entry["pack"] != index:
                continue
            if ".." in Path(path).parts:
                raise ValueError("invalid engine path")
            start = entry["offset"]
            data = pack[start:start + entry["length"]]
            if entry["z"]:
                data = zlib.decompress(data)
            check(data, entry["sha256"])
            out = destination / path
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_bytes(data)
            if entry.get("x"):
                out.chmod(0o755)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=".") as staging:
        restore(sys.argv[1], sys.argv[2], Path(staging))
        (Path(staging) / "bulwark").rename("bulwark")
