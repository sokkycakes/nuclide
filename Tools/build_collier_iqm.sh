#!/bin/sh
# Rebuild base/models/player/collier.iqm: Collier's CSO jennifer2.mdl (+ .seq
# banks) converted to IQM with the native clips her animgraph and the act_*
# fallbacks use, then the Clazy shared base clips retargeted onto it.
#   Tools/build_collier_iqm.sh            (run from the nuclide root)
set -e
cd "$(dirname "$0")/.."
P=base/models/player
J=$P/jennifer2
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

python3 Tools/mdl_to_iqm.py --mdl $J/jennifer2.mdl \
	--seq $J/jennifer21.seq $J/jennifer22.seq $J/jennifer23.seq \
	      $J/jennifer24.seq $J/jennifer25.seq $J/jennifer26.seq \
	--material 0=models/player/hero_colors/collier \
	--lower crouch=18 \
	--out "$TMP/collier_native.iqm" \
	--sequences idle1 crouch_idle walk run crouchrun jump longjump \
		death1 death2 death3 head gutshot left back right forward crouch_die \
		gut_flinch head_flinch \
		ref_aim_onehanded ref_shoot_onehanded ref_reload_onehanded \
		crouch_aim_onehanded crouch_shoot_onehanded crouch_reload_onehanded \
		ref_aim_knife ref_shoot_knife crouch_aim_knife crouch_shoot_knife

python3 Tools/retarget_iqm.py --profile collier \
	--src $P/clazy_runner.iqm --dst "$TMP/collier_native.iqm" --out $P/collier.iqm

# The Guard Break stun clips live outside the default retarget set.
sh Tools/build_stun_clips.sh

# Left-hand claw melee.
python3 Tools/stiletto/make_claw_clips.py --hero collier --iqm $P/collier.iqm --out "$TMP/collier_claw.iqm"
cp "$TMP/collier_claw.iqm" $P/collier.iqm
