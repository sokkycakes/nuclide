/* Exercise real defs, model sequences, gesture selection and the draw path. */
int mhpViewChecks;
bool mhpViewRan;
int mhpViewPreviewFrames;
static void MhpViewPreview(float w, float h) {
    entity model = spawn();
    setmodel(model, "models/v_skullaxe.mdl");
    model.renderflags = RF_DEPTHHACK | RF_FIRSTPERSON;
    model.alpha = 1;
    model.scale = 1;
    for (int row = 0; row < 2; row++) {
        string def = row ? "hero_archstiletto_melee" : "weapon_archstiletto";
        float start = stof(EntityDef_GetKeyValue(def, "melee_hit_delay"));
        float end = stof(EntityDef_GetKeyValue(def, "melee_active_end"));
        float duration = stof(EntityDef_GetKeyValue(def, "fireRate"));
        for (int col = 0; col < 6; col++) {
            float at = 0;
            switch (col) {
            case 1: at = start * 0.5; break;
            case 2: at = start; break;
            case 3: at = (start+end)*0.5; break;
            case 4: at = end; break;
            case 5: at = duration; break;
            }
            vector offset, rotation;
            model.frame1time = View_MeleePose(def, at, offset, rotation);
            model.frame = row ? 0 : 2;
            model.angles = rotation;
            model.origin = [offset[0],-offset[1],offset[2]];
            vector pos = [col*w/6, row*h/2];
            vector size = [w/6, h/2];
            drawfill(pos, size, [0.08,0.09,0.12], 1);
            clearscene();
            setproperty(VF_VIEWPORT, pos+[0,24], size-[2,26]);
            setproperty(VF_ORIGIN, [0,0,0]);
            setproperty(VF_ANGLES, [0,0,0]);
            setproperty(VF_FOV, [90,90]);
            setproperty(VF_DRAWWORLD, false);
            addentity(model);
            renderscene();
            drawstring(pos+[4,4], sprintf("%s %.3fs", row ? "Melee" : "Primary", at), [12,12], [1,1,1], 1, 0);
        }
    }
    remove(model);
    mhpViewPreviewFrames++;
    if (mhpViewPreviewFrames == 3) localcmd("screenshot mhp3_viewmodel_preview.png\n");
    if (mhpViewPreviewFrames == 8) localcmd("quit\n");
}
static void MhpViewExpect(bool result, string label) {
    if (!result) error(strcat("MHP3_VIEWMODEL_FAIL: ", label));
    mhpViewChecks++;
}
#include "mhp3_pose_blend.qc"
__wrap void CSQC_UpdateView(float w, float h, float focus) {
    if (mhpViewRan && cvar("mhp3_pose_preview")) {
        MhpPosePreview(w,h);
        return;
    }
    if (mhpViewRan && cvar("mhp3_viewmodel_preview")) {
        MhpViewPreview(w,h);
        return;
    }
    prior(w, h, focus);
    if (mhpViewRan) return;
    CSQC_UpdateSeat();
    mhpViewRan = true;
    MhpPoseTests();
    ncPlayer p = spawn(ncPlayer);
    ncWeapon weapon = spawn(ncWeapon);
    p.declclass = "hero_archstiletto";
    p.health = 20;
    MhpViewExpect(p.GetDefFloat("anim_blend_locomotion") > 0, "hero enables visual pose blending");
    weapon.declclass = "weapon_archstiletto";
    weapon._isWeapon = true;
    p.m_activeWeapon = weapon;
    setmodel(p, "models/player/mhp3_hunter.iqm");
    precache_model("models/v_skullaxe.mdl");
    float vm = getmodelindex("models/v_skullaxe.mdl");
    MhpViewExpect(frameforname(vm, "slash2") == 2, "actual shipped slash sequence");
    MhpViewExpect(fabs(frameduration(vm, 2)-2) < 0.001, "native slash length");
    MhpViewExpect(View_MeleeViewmodelEnabled(p), "Arch axe keeps viewmodel for ALT");
    p.anim_top = frameforname(p.modelindex,"Arch_WildSwing");
    p.anim_top_time = 0;
    p.anim_top_delay = 1.3;
    MhpViewExpect(View_MeleeAttackDef(p) == "weapon_archstiletto", "primary selects its own motion");
    vector offset, rotation;
    float mapped = View_MeleePose("weapon_archstiletto", 29.0/60.0, offset, rotation);
    MhpViewExpect(fabs(mapped-34.0/30.0) < 0.001, "slash starts at damage window");
    mapped = View_MeleePose("weapon_archstiletto", 40.0/60.0, offset, rotation);
    MhpViewExpect(fabs(mapped-45.0/30.0) < 0.001, "slash ends at damage window");
    mapped = View_MeleePose("weapon_archstiletto", 0.85, offset, rotation);
    MhpViewExpect(fabs(mapped-2) < 0.001, "slash returns to idle at recovery end");
    float previous = -1;
    bool monotonic = true;
    for (float elapsed = 0; elapsed <= 0.85; elapsed += 0.01) {
        mapped = View_MeleePose("weapon_archstiletto", elapsed, offset, rotation);
        if (mapped < previous || mapped > 2.001) monotonic = false;
        previous = mapped;
    }
    MhpViewExpect(monotonic, "slash playback never rewinds or loops");
    p.anim_top = frameforname(p.modelindex,"Arch_WildSwing_Chain_R");
    p.anim_top_time = 0;
    MhpViewExpect(View_MeleeAttackDef(p) == "weapon_archstiletto", "chained swing keeps the viewmodel slash");
    p.anim_top = frameforname(p.modelindex,"Arch_WildSwing_Chain_L");
    MhpViewExpect(View_MeleeAttackDef(p) == "weapon_archstiletto", "return swing keeps the viewmodel slash");
    p.m_heroMeleeHolster = 77.0/90.0;
    MhpViewExpect(View_MeleeAttackDef(p) == "", "predicted ALT does not repeat old primary");
    p.anim_top = frameforname(p.modelindex,"Arch_Claw");
    MhpViewExpect(View_MeleeAttackDef(p) == "hero_archstiletto_melee", "ALT selects claw despite holster lock");
    View_MeleePose("hero_archstiletto_melee", 0, offset, rotation);
    MhpViewExpect(vlen(offset) == 0 && vlen(rotation) == 0, "claw dip starts at rest");
    View_MeleePose("hero_archstiletto_melee", 16.0/90.0, offset, rotation);
    MhpViewExpect(offset[0] < 0, "claw dip winds backwards before hit window");
    View_MeleePose("hero_archstiletto_melee", 19.0/90.0, offset, rotation);
    MhpViewExpect(offset[1] > 4 && offset[2] < -4, "axe dips aside during contact");
    View_MeleePose("hero_archstiletto_melee", 77.0/90.0, offset, rotation);
    MhpViewExpect(vlen(offset) < 0.001 && vlen(rotation) < 0.001, "claw dip recovers fully");
    View_MeleePose("hero_archstiletto_melee", 20, offset, rotation);
    MhpViewExpect(vlen(offset) < 0.001, "late frame stays at rest");
    p.anim_top_delay = 0;
    MhpViewExpect(View_MeleeAttackDef(p) == "", "expired gesture stops viewmodel motion");
    p.anim_top_delay = 1;
    p.health = 0;
    MhpViewExpect(View_MeleeAttackDef(p) == "", "death cancels viewmodel motion");
    p.health = 20;
    p.m_heroGuardState = HERO_GUARD_HELD;
    MhpViewExpect(View_MeleeAttackDef(p) == "", "guard cancels viewmodel motion");
    p.m_heroGuardState = HERO_GUARD_OFF;
    weapon.declclass = "weapon_axe";
    MhpViewExpect(!View_MeleeViewmodelEnabled(p) && View_MeleeAttackDef(p) == "", "switch to generic axe retains normal holster");
    weapon.declclass = "weapon_archstiletto";
    p.declclass = "hero_vagrant";
    MhpViewExpect(!View_MeleeViewmodelEnabled(p), "other heroes remain unaffected");
    p.declclass = "hero_archstiletto";
    p.anim_top = 0;
    MhpViewExpect(View_MeleeAttackDef(p) == "", "unrelated gesture cannot trigger swing");

    /* Actual first-person render setup, including ALT's previous early return. */
    entity savedPlayer = pSeat->m_ePlayer;
    pSeat->m_ePlayer = p;
    pSeat->m_weaponModel = vm;
    pSeat->m_weaponClass = weapon.declclass;
    weapon.m_viewModel = vm;
    autocvar_r_showViewModels = true;
    autocvar_pm_thirdPerson = false;
    p.anim_top = 3;
    p.anim_top_time = 19.0/90.0;
    p.m_weaponAnimSequence = 0;
    View_DrawViewModel();
    MhpViewExpect(pSeat->m_eViewModel.modelindex == vm && pSeat->m_eViewModel.frame == 0,
        "ALT reaches draw path with held model");
    MhpViewExpect(fabs(pSeat->m_eViewModel.frame1time) < 0.001,
        "procedural jab uses stable idle pose");
    vector jabOrigin = pSeat->m_eViewModel.origin;
    p.anim_top_time = 0;
    View_DrawViewModel();
    MhpViewExpect(vlen(jabOrigin-pSeat->m_eViewModel.origin) > 8,
        "claw dip applies camera-local displacement to drawn model");
    p.m_heroMeleeHolster = 0;
    p.anim_top = 2;
    p.anim_top_time = 26.0/60.0;
    View_DrawViewModel();
    MhpViewExpect(pSeat->m_eViewModel.frame == 2 && fabs(pSeat->m_eViewModel.frame1time-34.0/30.0) < 0.001,
        "drawn primary uses synchronized native slash");

    /* Owner rendering after prediction rollback, with no new input packet.
     * Pose/frame are render fields, whereas angles and gesture clocks roll back. */
    autocvar_pm_thirdPerson = true;
    p.entnum = player_localentnum;
    p.predraw = ncPlayer::predraw;
    p.m_animBackend = ANIMATIONMODEL_SKELETAL;
    p.v_angle = [15,90,0];
    p.velocity = [240,0,0];
    for (float attack = 2; attack <= 3; attack++) {
        p.anim_top = attack;
        p.anim_top_time = 0.2;
        p.anim_top_delay = 1;
        p.angles = [0,30,0];
        p.predraw();
        MhpViewExpect(p.m_poseLastSkeleton > 0, "owner draw runs visual blend path");
        MhpViewExpect(vlen(p.angles-[0,90,0]) < 0.001,
            "owner attack faces aim without a new predicted input");
        MhpViewExpect(p.frame == attack && fabs(p.frame1time-(attack == 3 ? 0.3 : 0.2)) < 0.001,
            "owner refreshes pose from current gesture");
        MhpViewExpect(p.anim_top_time == 0.2 && p.anim_top_delay == 1,
            "render refresh never advances attack timers");
        p.v_angle[1] = 125;
        p.angles = [0,65,0];
        p.predraw();
        MhpViewExpect(fabs(p.angles[1]-125) < 0.001,
            "attack follows new aim instead of stale movement facing");
        p.v_angle[1] = 90;
    }
    p.anim_top_delay = 0;
    p.angles = [0,30,0];
    p.predraw();
    MhpViewExpect(p.angles[1] == 30, "normal movement facing resumes after attack");
    p.anim_top_delay = 1;
    p.AddVFlags(VFL_INCAPACITATED);
    p.predraw();
    MhpViewExpect(p.angles[1] == 30, "frozen pose remains untouched");
    p.RemoveVFlags(VFL_INCAPACITATED);
    p.declclass = "hero_vagrant";
    p.predraw();
    MhpViewExpect(p.angles[1] == 30, "other heroes retain their facing behavior");
    autocvar_pm_thirdPerson = false;
    pSeat->m_ePlayer = savedPlayer;
    p.Destroy();
    weapon.Destroy();
    pSeat = __NULL__;
    print(sprintf("MHP3_VIEWMODEL_PASS: %i native assertions\n", mhpViewChecks));
    if (!cvar("mhp3_viewmodel_preview") && !cvar("mhp3_pose_preview")) localcmd("quit\n");
}
