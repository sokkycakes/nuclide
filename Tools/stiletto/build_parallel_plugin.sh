#!/usr/bin/env bash
set -eu
export PATH="/c/msys64/mingw64/bin:/c/msys64/usr/bin:$PATH"
TASK_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PLUGIN_ROOT="$TASK_ROOT/../workspace/fteqw/_worktrees/webcore-cpu-renderer/plugins"
OUT="$TASK_ROOT/worldsrc/build/parallel/plugin"
mkdir -p "$OUT"
make -C "$PLUGIN_ROOT" webcore webcore-tests FTE_TARGET=win64 CC=gcc \
    BASE_CFLAGS="-I../engine/common -I../engine/client -I../engine/server -I../engine/gl -I../engine" \
    OUT_DIR="$OUT" WEBCORE_HOST_DLL="$TASK_ROOT/ftewebcore.dll" \
    > "$TASK_ROOT/worldsrc/build/parallel/plugin-build.log" 2>&1
echo "Built and tested Parallel Play WebCore bridge."
