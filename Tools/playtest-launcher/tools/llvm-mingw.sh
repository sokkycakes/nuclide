#!/bin/sh
# Makes sure a MinGW-w64 toolchain with C++20 is at hand for the Windows
# Bulwark build and prints the path of a CMake toolchain file for it.
# Ubuntu 22.04's gcc-mingw-w64 is too old for PanoramaEngine, so this fetches llvm-mingw (clang, libc++, UCRT; its
# programs need only Windows 10's own runtime) into .deps/ once.
#   LLVM_MINGW=/path/to/llvm-mingw  use that toolchain instead
# Usage: FILE=$(tools/llvm-mingw.sh)
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
VER=20251202
DEPS=$HERE/.deps
mkdir -p "$DEPS"
TC=${LLVM_MINGW:-$DEPS/llvm-mingw-$VER}
if [ ! -x "$TC/bin/x86_64-w64-mingw32-clang" ]; then
	[ -z "${LLVM_MINGW:-}" ] || { echo "no x86_64-w64-mingw32-clang in $TC/bin" >&2; exit 1; }
	curl -fsSL -o "$DEPS/llvm-mingw.tar.xz" \
		"https://github.com/mstorsjo/llvm-mingw/releases/download/$VER/llvm-mingw-$VER-ucrt-ubuntu-22.04-x86_64.tar.xz" >&2
	rm -rf "$DEPS/llvm-mingw-$VER-ucrt-ubuntu-22.04-x86_64"
	tar -C "$DEPS" -xJf "$DEPS/llvm-mingw.tar.xz" >&2
	mv "$DEPS/llvm-mingw-$VER-ucrt-ubuntu-22.04-x86_64" "$TC"
	rm -f "$DEPS/llvm-mingw.tar.xz"
fi
FILE=$DEPS/mingw-toolchain.cmake
cat > "$FILE" <<EOT
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
set(CMAKE_C_COMPILER $TC/bin/x86_64-w64-mingw32-clang)
set(CMAKE_CXX_COMPILER $TC/bin/x86_64-w64-mingw32-clang++)
set(CMAKE_RC_COMPILER $TC/bin/x86_64-w64-mingw32-windres)
set(CMAKE_FIND_ROOT_PATH $TC/x86_64-w64-mingw32 $DEPS/win-prefix)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
EOT
# static SDL2 (and FreeType, for Bulwark's text) built with this toolchain
PREFIX=$DEPS/win-prefix
SDL_VER=2.30.10
FT_VER=2.13.3
if [ ! -f "$PREFIX/lib/libSDL2.a" ]; then
	[ -d "$DEPS/SDL-src" ] || { curl -fsSL -o "$DEPS/sdl-src.tgz" "https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VER/SDL2-$SDL_VER.tar.gz" && tar -C "$DEPS" -xzf "$DEPS/sdl-src.tgz" && mv "$DEPS/SDL2-$SDL_VER" "$DEPS/SDL-src"; } >&2
	cmake -S "$DEPS/SDL-src" -B "$DEPS/sdl-win-build" -DCMAKE_TOOLCHAIN_FILE="$FILE" -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_INSTALL_PREFIX="$PREFIX" -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST=OFF >/dev/null
	cmake --build "$DEPS/sdl-win-build" -j"$(nproc)" >/dev/null
	cmake --install "$DEPS/sdl-win-build" >/dev/null
fi
if [ ! -f "$PREFIX/lib/libfreetype.a" ]; then
	[ -d "$DEPS/freetype-src" ] || { curl -fsSL -o "$DEPS/ft.tar.xz" "https://download.savannah.gnu.org/releases/freetype/freetype-$FT_VER.tar.xz" && tar -C "$DEPS" -xJf "$DEPS/ft.tar.xz" && mv "$DEPS/freetype-$FT_VER" "$DEPS/freetype-src"; } >&2
	cmake -S "$DEPS/freetype-src" -B "$DEPS/ft-win-build" -DCMAKE_TOOLCHAIN_FILE="$FILE" -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_INSTALL_PREFIX="$PREFIX" -DBUILD_SHARED_LIBS=OFF -DFT_DISABLE_ZLIB=ON -DFT_DISABLE_BZIP2=ON \
		-DFT_DISABLE_PNG=ON -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON >/dev/null
	cmake --build "$DEPS/ft-win-build" -j"$(nproc)" >/dev/null
	cmake --install "$DEPS/ft-win-build" >/dev/null
fi
echo "$FILE"
