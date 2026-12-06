entity cbPreview;
int cbPreviewStage;
__wrap void CSQC_UpdateView(float w, float h, float focus) {
    prior(w,h,focus);
    if (!cbPreview) {
        cbPreview=spawn();
        setmodel(cbPreview,"models/weapons/juliet_armcannon/v_armcannon.iqm");
        cbPreview.scale=1; cbPreview.alpha=1;
        ncPlayer p = spawn(ncPlayer);
        ncWeapon weapon = spawn(ncWeapon);
        weapon.declclass = "weapon_juliet_charge";
        weapon.SetOwner(p);
        weapon.m_viewModel = cbPreview.modelindex;
        p.m_activeWeapon = weapon;
        if (weapon.GetDefString("model_view") != cbPreview.model)
            error("Juliet viewmodel definition mismatch");
        if (frameforname(cbPreview.modelindex,"fire") != 1
            || frameforname(cbPreview.modelindex,"charge_fire") != 5)
            error("Arm cannon animation mapping mismatch");
        weapon.PrimaryAttack();
        if (!p.m_julietCharging || p.m_weaponAnimSequence != 0)
            error("Starting charge incorrectly plays recoil");
        p.gflags = 0;
        weapon.PrimaryAttack();
        if (p.m_julietCharging || p.m_weaponAnimSequence != 1
            || fabs(p.m_timeUntilNextAttack-0.5) > 0.001)
            error("Uncharged shot animation or attack timing incorrect");
        p.gflags = 0;
        p.m_timeUntilNextAttack = 0;
        p.m_julietCharging = 1;
        p.m_julietChargeLevel = 1;
        weapon.PrimaryAttack();
        if (p.m_weaponAnimSequence != 5
            || fabs(p.m_timeUntilNextAttack-1.7) > 0.001)
            error("Charged shot animation or attack timing incorrect");
        p.m_timeUntilNextIdle = 0;
        weapon.Idle();
        if (p.m_weaponAnimSequence != 0)
            error("Arm cannon did not return to idle");
        remove(weapon); remove(p);
    }
    drawfill('0 0 0',[w,h],'0.055 0.07 0.10',1,DRAWFLAG_NORMAL);
    clearscene(); setproperty(VF_MIN,'0 0 0'); setproperty(VF_SIZE,[w,h]);
    setproperty(VF_DRAWWORLD,0.0); setproperty(VF_VIEWENTITY,0.0);
    setproperty(VF_ORIGIN,'0 0 0');
    setproperty(VF_ANGLES,'0 0 0');
    setproperty(VF_AFOV,90.0);
    addentity(cbPreview);
    renderscene();
    if (cltime>3 && !cbPreviewStage) {
        localcmd("screenshot juliet_armcannon_preview.png\n"); cbPreviewStage=1;
    }
    if (cltime>4 && cbPreviewStage==1) {
        print("JULIET_ARMCANNON_PREVIEW_PASS\n"); localcmd("quit\n"); cbPreviewStage=2;
    }
}


