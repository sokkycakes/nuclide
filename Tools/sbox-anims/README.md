# s&box clips onto the common rig (sample tools)

Retargets s&box `citizen_human` animation FBX files onto `base/models/player/clazy_runner.iqm`
with the same world-delta method as `Tools/retarget_iqm.py`. Sample only: nothing here changes
the playtest model or its animgraphs, and no s&box mesh or FBX is stored in this repo.

FBX files come from Facepunch's artifact store (manifest
`https://artifacts.sbox.game/manifests/<sbox-public commit>.json`, file
`https://artifacts.sbox.game/artifacts/<sha256>`). The source bind pose is
`models/citizen_human/citizen_human_male_REF.fbx`; animation-only FBX files have their first
frame as rest, so they can't serve as the bind. Never commit or ship the citizen/human meshes.

Needs `pip install bpy` (Blender as a module, tested 5.3.1 on Python 3.13) and numpy.

    python export_sbox.py -- REF.fbx poses.json rust@crouch_n.fbx human@pistol_2h_pose_standing_01.fbx ...
    python sbox_to_clazy.py --poses poses.json --dst ../../base/models/player/clazy_runner.iqm \
        --out /tmp/clazy_runner_sbox.iqm --clip sbox_crouch_n=rust@crouch_n \
        --clip sbox_pistol_hold=human@pistol_2h_pose_standing_01:1
    python skin_clazy.py /tmp/clazy_runner_sbox.iqm poses.npz --pose cw0=sbox_crouch_n:0
    python render_compare.py -- job.json      # s&box REF mesh vs skinned clazy, same camera
    python sheet.py out.png "title" "label:a.png,b.png" ...

`clip:N` keeps only the first N frames (s&box "pose" clips are 31 identical frames).
Bone map: spine/neck/head by world delta; clavicle, arms, hands, fingers, legs and feet with
two-axis alignment to the child bone; s&box meta finger bones, twist and IK bones are unmapped.
clazy_runner.iqm has no per-frame bounds, so the output keeps ofs_bounds = 0
(retarget_iqm.py would otherwise write bounds for the new frames only).
