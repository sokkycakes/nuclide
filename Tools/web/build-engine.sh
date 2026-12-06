#!/usr/bin/env bash
set -euo pipefail
export EMSDK_QUIET=1
# Called from the staged engine directory with EMSDK in the environment.
if command -v cygpath >/dev/null; then
  EMSDK=$(cygpath -u "$EMSDK")
  export EMSDK_PYTHON="$EMSDK/python/3.9.2-nuget_64bit/python.exe"
fi
source "$EMSDK/emsdk_env.sh"
make -j"${WEB_JOBS:-8}" gl-rel FTE_TARGET=web HAVE_SLINT_UI= \
  CC=emcc AR=emar LTO= \
  FTE_CONFIG_EXTRA='-DNO_SPEEX -DNO_OPUS' \
  CFLAGS='-sUSE_ZLIB=1 -Wno-error=incompatible-function-pointer-types -Wno-error=implicit-function-declaration' \
  BASELDFLAGS='-sUSE_ZLIB=1' \
  EMCC_LDFLAGS='-DFTE_TARGET_WEB --js-library web/ftejslib.js --pre-js web/prejs.js -sFILESYSTEM=0 -sALLOW_MEMORY_GROWTH=1 -sMAX_WEBGL_VERSION=2 -sSTACK_SIZE=5242880 -sEXPORTED_FUNCTIONS=_main,_malloc,_free -sEXPORTED_RUNTIME_METHODS=ccall,UTF8ToString -sERROR_ON_UNDEFINED_SYMBOLS=1'
