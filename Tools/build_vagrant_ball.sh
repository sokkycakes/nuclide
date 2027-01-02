#!/bin/sh
# Vagrant's warpknife cling-dash ball spin: retarget Clazy's air roll
# (Jmp_FrontAir_Roll_Start / _Loop / _End) onto joker.iqm, then lower the
# clips so the ball sits on Vagrant's hull instead of a body height above it
# (Clazy's roll keeps the ball at standing-pelvis height).
#   Tools/build_vagrant_ball.sh          (run from the nuclide root)
# Clips that already exist in joker.iqm are skipped by the retarget, so run
# it on a joker.iqm without them (git checkout the file first to redo it).
set -e
cd "$(dirname "$0")/.."
P=base/models/player
TMP=$(mktemp /tmp/joker_ball.XXXXXX.iqm)
python3 Tools/retarget_iqm.py --profile joker --src $P/clazy_runner.iqm \
	--dst $P/joker.iqm --out "$TMP" \
	--clips Jmp_FrontAir_Roll_Start Jmp_FrontAir_Roll_Loop Jmp_FrontAir_Roll_End
python3 Tools/stiletto/shift_iqm_clip_root.py --src "$TMP" --out $P/joker.iqm \
	--clip Jmp_FrontAir_Roll_Start --dz-from 0 --dz -50 \
	--clip Jmp_FrontAir_Roll_Loop --dz -50 \
	--clip Jmp_FrontAir_Roll_End --dz-from -50 --dz 0 --ramp 10
rm -f "$TMP"
