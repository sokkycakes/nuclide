#!/bin/sh
# Rebuild the Guard Break stun clips (Stun_Begin / Stun_Loop / Stun_End) on the
# common Clazy rig and retarget them onto the heroes that use Clazy clips.
#   Tools/build_stun_clips.sh            (run from the nuclide root)
# Run it again after Tools/build_collier_iqm.sh, which rebuilds collier.iqm
# without them. Clips that already exist in a hero model are skipped.
set -e
cd "$(dirname "$0")/.."
P=base/models/player
python3 Tools/make_stun_clips.py --src $P/clazy_runner.iqm --out $P/clazy_runner.iqm
for hero in collier damus joker; do
	python3 Tools/retarget_iqm.py --profile $hero --src $P/clazy_runner.iqm \
		--dst $P/$hero.iqm --out $P/$hero.iqm \
		--clips Stun_Begin Stun_Loop Stun_End
done
