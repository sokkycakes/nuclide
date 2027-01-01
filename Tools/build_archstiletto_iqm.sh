#!/bin/sh
# Rebuild base/models/player/mhp3_hunter.iqm for ArchStiletto's animgraph:
# his four native MHP3 clips (idle, run, primary swing, ALT thrust) plus the
# Clazy shared base clips retargeted with profile 'mhp3' (torso, head and legs
# follow Clazy; arms keep the native two-handed Switch Axe grip) and the air
# stall twirls from Tools/stiletto/make_arch_twirl.py, the left-hand claw and
# the Wild Swing primary (Tools/stiletto/make_wild_swing.py).
#   Tools/build_archstiletto_iqm.sh       (run from the nuclide root)
# Starts from the committed 4-clip model (git show 412425cc:...), so it can
# be rerun after changing the clip list or the profile.
set -e
cd "$(dirname "$0")/.."
P=base/models/player
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

git show 412425cc:$P/mhp3_hunter.iqm > "$TMP/native.iqm"

python3 Tools/retarget_iqm.py --profile mhp3 \
	--src $P/clazy_runner.iqm --dst "$TMP/native.iqm" --out "$TMP/retarget.iqm" \
	--clips \
	Idle_Wait_C Land_Base_Wait \
	Mvm_Walk_Front Mvm_Walk_Front_L45 Mvm_Walk_Front_L Mvm_Walk_Front_R45 \
	Mvm_Walk_Front_R Mvm_Walk_Back Mvm_Walk_Back_L45 Mvm_Walk_Back_R45 \
	Mvm_Jog Mvm_Jog_Front_L45 Mvm_Jog_Front_L Mvm_Jog_Front_R45 \
	Mvm_Jog_Front_R Mvm_Jog_Back Mvm_Jog_Back_L45 Mvm_Jog_Back_R45 \
	Mvm_Dash Mvm_Dash_Front_L45 Mvm_Dash_Front_L Mvm_Dash_Front_R45 \
	Mvm_Dash_Front_R Mvm_Dash_Back Mvm_Dash_Back_L45 Mvm_Dash_Back_R45 \
	Mvm_Boost Mvm_Boost_Front_L45 Mvm_Boost_Front_L Mvm_Boost_Front_R45 \
	Mvm_Boost_Front_R Mvm_Boost_Back Mvm_Boost_Back_L45 Mvm_Boost_Back_R45 \
	Esc_Slide_Start Esc_Slide_Loop Esc_Slide_End \
	Jmp_Base_A_Start Jump_Up_A_Loop Jump_Down_A_Loop \
	LoWall_LDash_Loop LoWall_LBoost_Loop LoWall_RDash_Loop LoWall_RBoost_Loop \
	Wall_Vertical_Dash_Loop Wall_Climb_Hold \
	Jmp_Move_Left_Keep Jmp_Move_Right_Keep Jmp_SideAir_C_Keep \
	Esc_BoostDash_Air_Front Esc_BoostDash_Air_Front_L45 Esc_BoostDash_Air_Front_R45 \
	Esc_BoostDash_Air_Back Esc_BoostDash_Air_Back_L45 Esc_BoostDash_Air_Back_R45 \
	Esc_BoostDash_Down_Fwd Esc_BoostDash_Down \
	Dam_Stand_Stumble Dam_FlyDie_Left \
	Stun_Begin Stun_Loop Stun_End \
	Jmp_FrontAir_Roll_Start Jmp_FrontAir_Roll_Loop Jmp_FrontAir_Roll_End

python3 Tools/stiletto/make_arch_twirl.py --iqm "$TMP/retarget.iqm" --out "$TMP/twirl.iqm"

# Left-hand claw melee: free the hand from the axe, then author the clip.
python3 Tools/stiletto/add_axe_bone.py --iqm "$TMP/twirl.iqm" --out "$TMP/axe.iqm"
python3 Tools/stiletto/make_claw_clips.py --hero arch --iqm "$TMP/axe.iqm" --out "$TMP/claw.iqm"

# Primary attack: Wild Swing style axe sweep (replaces weapon_11_015 in play).
python3 Tools/stiletto/make_wild_swing.py --iqm "$TMP/claw.iqm" --out "$TMP/swing.iqm"

# Charge stance, thrust, circular swing, flurry, shoulder charge, stumbles, grab.
python3 Tools/stiletto/make_charge_moves.py --iqm "$TMP/swing.iqm" --out $P/mhp3_hunter.iqm
