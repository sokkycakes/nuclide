"""Run in a Visual Studio developer shell; launches a tiny probe, not the game."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("launcher", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="stiletto play ") as directory:
        root = Path(directory)
        source = root / "probe.c"
        source.write_text(r'''
#include <windows.h>
#include <stdio.h>
int WINAPI wWinMain(HINSTANCE a, HINSTANCE b, PWSTR c, int d) {
    wchar_t cwd[MAX_PATH], exe[MAX_PATH];
    FILE *out;
    GetCurrentDirectoryW(MAX_PATH, cwd);
    GetModuleFileNameW(NULL, exe, MAX_PATH);
    if (_wfopen_s(&out, L"launch-probe.txt", L"w") != 0) return 1;
    fwprintf(out, L"%ls\n%ls\n", cwd, exe);
    fclose(out);
    return 0;
}
''')
        probe = root / "probe.exe"
        subprocess.run(["cl", "/nologo", "/MT", "/DUNICODE", "/D_UNICODE", str(source),
                        "/Fe:" + str(probe), "/Fo:" + str(root / "probe.obj"),
                        "/link", "/SUBSYSTEM:WINDOWS"], check=True, cwd=root, capture_output=True)
        for name, primary, use_request in [
            ("preferred-executable", True, True),
            ("fallback-executable", False, True),
            ("direct-play", True, False),
        ]:
            install = root / name
            game = install / "game"
            game.mkdir(parents=True)
            exe = install / "NuclideLauncher.exe"
            shutil.copy2(args.launcher, exe)
            shutil.copy2(probe, game / "fteqw64.exe")
            if primary:
                shutil.copy2(probe, game / "stiletto.exe")
            if use_request:
                (install / "apply.request").write_text("play")
            result = subprocess.run([str(exe)] + ([] if use_request else ["--play"]),
                                    cwd=root, timeout=10, creationflags=subprocess.CREATE_NO_WINDOW)
            assert result.returncode == 0, name
            output = game / "launch-probe.txt"
            for attempt in range(100):
                if output.exists() and len(output.read_text().splitlines()) == 2:
                    break
                time.sleep(0.05)
            cwd, launched = output.read_text().splitlines()
            assert Path(cwd) == game, (name, cwd)
            assert Path(launched) == game / ("stiletto.exe" if primary else "fteqw64.exe"), (name, launched)
            assert not (install / "apply.request").exists(), name
            print("PASS:", name, "and game working directory (path contains spaces)")


if __name__ == "__main__":
    main()
