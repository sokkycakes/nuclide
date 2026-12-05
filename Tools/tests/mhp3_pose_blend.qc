/* Real IQM skeleton comparisons, including prediction replay and interruptions. */
static float MhpPoseDifference(float a, float b) {
    float difference = 0;
    for (float bone = 1; bone <= skel_get_numbones(a); bone++) {
        vector pos = skel_get_bonerel(a, bone);
        vector forward = v_forward, right = v_right, up = v_up;
        difference += vlen(pos - skel_get_bonerel(b, bone));
        difference += vlen(forward-v_forward)+vlen(right-v_right)+vlen(up-v_up);
    }
    return difference;
}
static void MhpPoseTests(void) {
    MhpViewExpect(PlayerPose_TransitionWeight(-1) == 0 && PlayerPose_TransitionWeight(0) == 0
        && PlayerPose_TransitionWeight(1) == 1 && PlayerPose_TransitionWeight(2) == 1,
        "exponential transition has exact clamped endpoints");
    MhpViewExpect(PlayerPose_TransitionWeight(0.25) > 0.55
        && PlayerPose_TransitionWeight(0.5) > 0.8,
        "transition moves most of the way immediately rather than starting slowly");
    float previousWeight = 0, previousStep = 1;
    bool settles = true;
    for (float sample = 1; sample <= 16; sample++) {
        float weight = PlayerPose_TransitionWeight(sample / 16);
        float step = weight - previousWeight;
        if (step <= 0 || step >= previousStep) settles = false;
        previousStep = step;
        previousWeight = weight;
    }
    MhpViewExpect(settles, "equal time steps make progressively smaller movements until completion");
    float savedClock = cltime;
    cltime = 10;
    ncPlayer p = spawn(ncPlayer);
    p.declclass = "hero_archstiletto";
    p.health = 8;
    p.m_animBackend = ANIMATIONMODEL_SKELETAL;
    float locomotionDuration = p.GetDefFloat("anim_blend_locomotion");
    float attackDuration = p.GetDefFloat("anim_blend_attack");
    float recoveryDuration = p.GetDefFloat("anim_blend_recovery");
    MhpViewExpect(attackDuration < stof(EntityDef_GetKeyValue("weapon_archstiletto", "melee_hit_delay"))
        && attackDuration < stof(EntityDef_GetKeyValue("hero_archstiletto_melee", "melee_hit_delay")),
        "attack entry completes before either actual damage window");
    setmodel(p, "models/player/mhp3_hunter.iqm");
    float source = skel_create(p.modelindex);
    float target = skel_create(p.modelindex);
    /* A half-turn must rotate through 90 degrees without collapsing the axe. */
    skel_set_bone(source,1,[0,0,0],[1,0,0],[0,-1,0],[0,0,1]);
    skel_set_bone(target,1,[10,0,0],[-1,0,0],[0,1,0],[0,0,1]);
    PlayerPose_Blend(target,source,0.5);
    vector middle = skel_get_bonerel(target,1);
    MhpViewExpect(vlen(middle-[5,0,0]) < 0.001, "bone translations interpolate independently");
    MhpViewExpect(vlen(v_forward-[0,1,0]) < 0.001 && vlen(v_right-[1,0,0]) < 0.001
        && vlen(v_up-[0,0,1]) < 0.001, "half-turn midpoint preserves rigid bone axes");
    p.anim_bottom = 0;
    p.anim_bottom_time = 0.3;
    p.RenderPoseBlend();
    MhpViewExpect(p.m_poseLastSkeleton > 0, "render creates blend history");
    skel_copybones(source, p.skeletonindex, 0, 0);
    p.anim_bottom = 1;
    p.anim_bottom_time = 0.2;
    p.UpdatePlayerAnimation_Skeletal(0);
    skel_copybones(target, p.skeletonindex, 0, 0);
    MhpViewExpect(MhpPoseDifference(source, target) > 1, "idle/run have distinct real poses");
    p.RenderPoseBlend();
    MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001, "idle/run starts at displayed idle");
    cltime += locomotionDuration / 4;
    p.RenderPoseBlend();
    float quarter = MhpPoseDifference(p.skeletonindex, source);
    MhpViewExpect(quarter > 0.01 && MhpPoseDifference(p.skeletonindex, target) > 0.01,
        "idle/run displays an intermediate skeleton");
    /* A reversed input snapshots the displayed blend, not either raw clip. */
    skel_copybones(source, p.skeletonindex, 0, 0);
    p.anim_bottom = 0;
    p.RenderPoseBlend();
    MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001, "interrupted transition is continuous");
    cltime += locomotionDuration + 0.01;
    p.RenderPoseBlend();
    p.UpdatePlayerAnimation_Skeletal(0);
    MhpViewExpect(MhpPoseDifference(p.skeletonindex, p.m_poseLastSkeleton) < 0.001,
        "recovery reaches exact destination, without persistent lag");

    for (float attack = 2; attack <= 3; attack++) {
        skel_copybones(source, p.skeletonindex, 0, 0);
        p.anim_top = attack;
        p.anim_top_time = 0;
        p.anim_top_delay = frameduration(p.modelindex, attack);
        float delay = p.anim_top_delay;
        p.RenderPoseBlend();
        MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
            "attack entry starts at displayed pose");
        cltime += 0.04;
        p.anim_top_time = 0.04;
        p.RenderPoseBlend();
        MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) > 0.01,
            "attack entry progresses visually");
        skel_copybones(source, p.skeletonindex, 0, 0);
        p.UpdatePlayerAnimation_Skeletal(0.01);
        p.RenderPoseBlend();
        MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
            "prediction rebuild and duplicate draw cannot advance blending");
        MhpViewExpect(p.anim_top_time == 0.04 && p.anim_top_delay == delay,
            "blending leaves authoritative attack clocks untouched");
        cltime += attackDuration - 0.04 + 0.01;
        p.anim_top_time = attackDuration + 0.01;
        p.RenderPoseBlend();
        skel_copybones(source, p.skeletonindex, 0, 0);
        p.UpdatePlayerAnimation_Skeletal(0);
        MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
            "attack is exact before either damage window");
        p.anim_top_time = 0.5;
        cltime += 0.1;
        p.RenderPoseBlend();
        skel_copybones(source, p.skeletonindex, 0, 0);
        p.anim_top_time = 0;
        p.RenderPoseBlend();
        MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
            "same attack restarting blends instead of snapping");
        cltime += 0.1;
        p.anim_top_time = 0.1;
        p.RenderPoseBlend();
        skel_copybones(source, p.skeletonindex, 0, 0);
        p.anim_top_delay = 0;
        p.anim_bottom = attack == 2 ? 1 : 0;
        p.RenderPoseBlend();
        MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
            "attack exit starts at displayed attack pose");
        cltime += recoveryDuration + 0.01;
        p.RenderPoseBlend();
        skel_copybones(source, p.skeletonindex, 0, 0);
        p.UpdatePlayerAnimation_Skeletal(0);
        MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
            "attack exit reaches idle or run exactly");
    }
    /* The same elapsed time must produce the same pose at different draw rates. */
    p.anim_top_delay = 0;
    for (float rate = 30; rate <= 120; rate *= 2) {
        p.ClearPoseBlend();
        cltime = 20;
        p.anim_bottom = 0;
        p.anim_bottom_time = 0.3;
        p.RenderPoseBlend();
        p.anim_bottom = 1;
        p.anim_bottom_time = 0.2;
        p.RenderPoseBlend();
        for (float step = 1; step <= rate / 10; step++) {
            cltime = 20 + step / rate;
            p.RenderPoseBlend();
        }
        if (rate == 30) skel_copybones(source, p.skeletonindex, 0, 0);
        else MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
            "30/60/120 FPS produce identical transition poses at 100ms");
    }
    p.anim_top = 3;
    p.anim_top_delay = 1;
    p.anim_top_time = 0.3;
    p.RenderPoseBlend();
    skel_copybones(source, p.skeletonindex, 0, 0);
    p.UpdatePlayerAnimation_Skeletal(0);
    MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001,
        "late remote attack is not blended across contact");
    p.AddVFlags(VFL_INCAPACITATED);
    cltime += 0.1;
    p.RenderPoseBlend();
    MhpViewExpect(MhpPoseDifference(p.skeletonindex, source) < 0.001, "freeze holds displayed pose");
    p.RemoveVFlags(VFL_INCAPACITATED);
    p.health = 0;
    p.RenderPoseBlend();
    MhpViewExpect(!p.m_poseLastSkeleton && !p.m_poseFromSkeleton, "death releases blend history");
    p.health = 8;
    p.RenderPoseBlend();
    p.declclass = "hero_vagrant";
    p.RenderPoseBlend();
    MhpViewExpect(!p.m_poseLastSkeleton, "other heroes are not opted in");
    p.declclass = "hero_archstiletto";
    p.RenderPoseBlend();
    cltime += 1;
    p.anim_top_delay = 0;
    p.RenderPoseBlend();
    MhpViewExpect(p.m_poseBlendDuration == 0, "long visibility gap discards stale poses");
    p.ClearPoseBlend();
    MhpViewExpect(!p.m_poseLastSkeleton && !p.m_poseFromSkeleton, "model replacement frees both cached skeletons");
    p.Destroy();
    skel_delete(source);
    skel_delete(target);
    cltime = savedClock;
}

static void MhpPosePreview(float w, float h) {
    float savedClock = cltime;
    for (int row = 0; row < 4; row++) {
        ncPlayer p = spawn(ncPlayer);
        p.declclass = "hero_archstiletto";
        p.health = 8;
        p.m_animBackend = ANIMATIONMODEL_SKELETAL;
        setmodel(p, "models/player/mhp3_hunter.iqm");
        p.effects = EF_FULLBRIGHT;
        p.v_angle = [0,25,0];
        p.anim_bottom = row == 1 ? 1 : 0;
        p.anim_bottom_time = 0.25;
        if (row >= 2) {
            p.anim_top = row;
            p.anim_top_time = 0.7;
            p.anim_top_delay = 1;
        }
        cltime = 30;
        p.RenderPoseBlend();
        p.anim_top_delay = 0;
        p.anim_bottom = row == 0 || row == 2 ? 1 : 0;
        p.anim_bottom_time = 0.1;
        float duration = p.GetDefFloat(row >= 2 ? "anim_blend_recovery" : "anim_blend_locomotion");
        for (int col = 0; col < 5; col++) {
            cltime = 30 + duration * col / 4;
            p.RenderPoseBlend();
            vector pos = [col*w/5, row*h/4];
            vector size = [w/5,h/4];
            drawfill(pos,size,[0.08,0.09,0.12],1);
            clearscene();
            setproperty(VF_VIEWPORT,pos+[0,25],size-[2,27]);
            setproperty(VF_ORIGIN,[150,-190,60]);
            setproperty(VF_ANGLES,[12,128,0]);
            setproperty(VF_FOV,[40,40]);
            setproperty(VF_DRAWWORLD,false);
            addentity(p);
            renderscene();
            string label = row == 0 ? "Idle > run" : row == 1 ? "Run > idle" : row == 2 ? "Slash > run" : "Jab > idle";
            drawstring(pos+[4,4],sprintf("%s %ims",label,(int)(duration*col*250)),[10,10],[1,1,1],1,0);
        }
        p.Destroy();
    }
    cltime = savedClock;
    mhpViewPreviewFrames++;
    if (mhpViewPreviewFrames == 3) localcmd("screenshot mhp3_pose_blend_preview.png\n");
    if (mhpViewPreviewFrames == 8) localcmd("quit\n");
}
