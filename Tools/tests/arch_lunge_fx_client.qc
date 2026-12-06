int lungeFXChecks;
bool lungeFXRan;
ncPlayer lungeFXModel;
float lungeFXStart;
int lungeFXShot;
void LungeFXExpect(bool result, string label) {
    if (!result) error(strcat("ARCH_LUNGE_FX_FAIL: ", label));
    lungeFXChecks++;
}
void LungeFXTests(void) {
    ncPlayer pl = spawn(ncPlayer);
    pl.declclass = "hero_archstiletto";
    pl.health = 8;
    LungeFXExpect(ArchLungeFX_Opacity(pl, 0) == 0, "idle has no charge tint");
    pl.m_stilettoLungeCharging = 1;
    float low = ArchLungeFX_Opacity(pl, 0.1);
    pl.m_stilettoLungeCharge = STILETTO_LUNGE_CHARGE_TIME * 0.5;
    float half = ArchLungeFX_Opacity(pl, 0.1);
    pl.m_stilettoLungeCharge = STILETTO_LUNGE_CHARGE_TIME * 0.9;
    float high = ArchLungeFX_Opacity(pl, 0.1);
    LungeFXExpect(low > 0 && half > low && high > half, "brightness increases with charge");
    LungeFXExpect(ArchLungeFX_Opacity(pl, 0.1) == ArchLungeFX_Opacity(pl, 0.02), "partial charge is steady");
    pl.m_stilettoLungeCharge = STILETTO_LUNGE_CHARGE_TIME;
    LungeFXExpect(ArchLungeFX_Opacity(pl, 0.1) > ArchLungeFX_Opacity(pl, 0.02), "full charge gently pulses bright and dim");
    pl.m_stilettoLungeCharging = 0;
    LungeFXExpect(ArchLungeFX_Opacity(pl, 0.1) == 0, "release immediately ends tint");
    pl.m_stilettoLungeCharging = 1;
    pl.health = 0;
    LungeFXExpect(ArchLungeFX_Opacity(pl, 0.1) == 0, "dead character does not glow");
    pl.health = 8;
    pl.AddVFlags(VFL_FAKESPEC);
    LungeFXExpect(ArchLungeFX_Opacity(pl, 0.1) == 0, "spectator does not glow");
    pl.RemoveVFlags(VFL_FAKESPEC);
    setmodel(pl, "models/player/mhp3_hunter.iqm");
    pl.alpha = 0.72;
    pl.colormod = '0.7 0.5 0.3';
    pl.effects = EF_FULLBRIGHT;
    pl.forceshader = 0;
    ArchLungeFX_DrawModel(pl);
    LungeFXExpect(pl.alpha == 0.72f && pl.colormod == '0.7 0.5 0.3'
        && pl.effects == EF_FULLBRIGHT && pl.forceshader == 0, "render pass restores original appearance state");
    remove(pl);
    print(sprintf("ARCH_LUNGE_FX_PASS: %i native assertions\n", lungeFXChecks));
}
__wrap void CSQC_UpdateView(float w, float h, float focus) {
    if (!lungeFXRan) {
        prior(w,h,focus);
        lungeFXRan = true;
        LungeFXTests();
        lungeFXModel = spawn(ncPlayer);
        setmodel(lungeFXModel, "models/player/mhp3_hunter.iqm");
        lungeFXModel.declclass = "hero_archstiletto";
        lungeFXModel.scale = 1;
        lungeFXModel.health = 8;
        lungeFXModel.alpha = 1;
        lungeFXModel.colormod = '1 1 1';
        lungeFXModel.effects = EF_FULLBRIGHT;
        lungeFXModel.frame = 0;
        lungeFXModel.frame1time = 0.1;
        lungeFXModel.skeletonindex = skel_create(lungeFXModel.modelindex);
        skel_build(lungeFXModel.skeletonindex, lungeFXModel, lungeFXModel.modelindex, 0, 0, 0, 1);
        lungeFXStart = cltime;
    }
    int stage = (int)min(3, floor((cltime - lungeFXStart) / 1.5));
    clearscene();
    setproperty(VF_DRAWWORLD, 0);
    setproperty(VF_DRAWENGINESBAR, 0);
    setproperty(VF_MIN, [0,0,0]);
    setproperty(VF_SIZE, [w,h,0]);
    setproperty(VF_ORIGIN, [120,-160,40]);
    setproperty(VF_ANGLES, [8,126.87,0]);
    setproperty(VF_FOV, [50,32,0]);
    lungeFXModel.m_stilettoLungeCharging = stage > 0;
    lungeFXModel.m_stilettoLungeCharge = stage == 1 ? STILETTO_LUNGE_CHARGE_TIME * 0.5 : STILETTO_LUNGE_CHARGE_TIME;
    addentity(lungeFXModel);
    float savedTime = cltime;
    cltime = stage == 3 ? 0.5 : (1.0 / 6.0);
    ArchLungeFX_DrawModel(lungeFXModel);
    cltime = savedTime;
    renderscene();
    if (cltime - lungeFXStart > (float)stage * 1.5 + 0.7 && lungeFXShot == stage) {
        string suffix = stage == 0 ? "idle" : (stage == 1 ? "half" : (stage == 2 ? "full" : "dim"));
        localcmd(strcat("screenshot arch_lunge_", suffix, "_test.png\n"));
        lungeFXShot++;
    }
    if (cltime - lungeFXStart > 6) localcmd("quit\n");
}
