#!/bin/sh
# Builds the Bulwark engine for the Windows playtest build, beside the Linux
# one that tools/build_bulwark.sh lays out:
#   OUT/bulwark.exe        the client (everything linked in; needs Windows 10)
#   OUT/bulwark-ded.exe    the dedicated server (host-server.cmd runs it)
#   OUT/bwplug_*.dll       engine plugins (loaded from next to the exe)
#   OUT/libcurl-x64.dll    curl.se's libcurl, for https (Bulwark Live, the hub)
#   OUT/curl-ca-bundle.crt the certificates it checks servers against
#   OUT/data/              engine data, shared with Linux
# Usage: tools/build_bulwark_windows.sh /path/to/bulwark-engine OUT
# The toolchain, SDL2 and FreeType come from tools/llvm-mingw.sh.
set -eu
SRC=$(cd "$1" && pwd)
OUT=$2
HERE=$(cd "$(dirname "$0")/.." && pwd)
TOOLCHAIN=$("$HERE/tools/llvm-mingw.sh")
TC_BIN=$(dirname "$(sed -n 's/^set(CMAKE_C_COMPILER \(.*\))$/\1/p' "$TOOLCHAIN")")
BUILD=$HERE/.deps/bulwark-win-build
cmake -S "$SRC" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release -DCMAKE_TOOLCHAIN_FILE="$TOOLCHAIN" \
	-DCMAKE_PREFIX_PATH="$HERE/.deps/win-prefix" \
	-DCMAKE_EXE_LINKER_FLAGS="-static" -DCMAKE_SHARED_LINKER_FLAGS="-static" >/dev/null
cmake --build "$BUILD" -j"$(nproc)" --target bulwark bulwark-ded
for t in $(cd "$BUILD" && make help 2>/dev/null | sed -n 's/^\.\.\. \(bwplug_[A-Za-z0-9_]*\)$/\1/p'); do
	cmake --build "$BUILD" -j"$(nproc)" --target "$t"
done
mkdir -p "$OUT"
for f in "$BUILD"/bulwark.exe "$BUILD"/bulwark-ded.exe "$BUILD"/bwplug_*.dll; do
	[ -f "$f" ] || continue
	cp "$f" "$OUT/"
	"$TC_BIN/llvm-strip" "$OUT/$(basename "$f")"
done
[ -d "$OUT/data" ] || cp -r "$SRC/data" "$OUT/data"
[ -f "$OUT/VERSION.txt" ] || (cd "$SRC" && git rev-parse HEAD 2>/dev/null) > "$OUT/VERSION.txt" || true
# libcurl for https: Windows has curl.exe but no libcurl to load
CURL=$HERE/.deps/curl-win
if [ ! -f "$CURL/bin/libcurl-x64.dll" ]; then
	rm -rf "$CURL" "$HERE/.deps/curl-win.zip"
	curl -fsSL -o "$HERE/.deps/curl-win.zip" "https://curl.se/windows/latest.cgi?p=win64-mingw.zip"
	mkdir -p "$CURL.tmp"
	(cd "$CURL.tmp" && unzip -q "$HERE/.deps/curl-win.zip")
	mv "$CURL.tmp"/curl-*-win64-mingw "$CURL"
	rm -rf "$CURL.tmp" "$HERE/.deps/curl-win.zip"
fi
cp "$CURL/bin/libcurl-x64.dll" "$OUT/"
[ -f "$CURL/bin/curl-ca-bundle.crt" ] && cp "$CURL/bin/curl-ca-bundle.crt" "$OUT/"
mkdir -p "$OUT/licenses"
cp "$CURL/COPYING.txt" "$OUT/licenses/curl-COPYING.txt"
echo "built Windows Bulwark in $OUT"
# anything beyond Windows' own DLLs would have to be on every tester's PC
for exe in bulwark.exe bulwark-ded.exe; do
	"$TC_BIN/llvm-objdump" -p "$OUT/$exe" | sed -n 's/.*DLL Name: //p' |
		grep -v -i -E '^(api-ms-win-crt-|kernel32|user32|gdi32|shell32|ole32|oleaut32|advapi32|ws2_32|winmm|imm32|version|setupapi|cfgmgr32|winhttp)' |
		sed "s/^/warning: $exe needs /" >&2 || true
done
