/* Juliet Quick Reload body flash: sequence detection, decay, and a render
 * of the world body and first-person arm cannon across the flash. */
ncPlayer jrPlayer;
entity jrGun;
int jrStage;
void JrExpect(bool ok, string label) { if (!ok) error(strcat("JULIET_RELOAD_PREVIEW_FAIL: ", label)); }
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w,h,focus);
    if (!jrPlayer) {
        jrPlayer = spawn(ncPlayer);
        jrPlayer.declclass = "hero_juliet";
        jrPlayer.health = 4;
        setmodel(jrPlayer, "models/player/damus.iqm");
        jrPlayer.frame = frameforname(jrPlayer.modelindex,"a00wait1.nuanmb.001");
        jrPlayer.alpha = jrPlayer.scale = 1;
        jrGun = spawn();
        setmodel(jrGun,"models/weapons/juliet_armcannon/v_armcannon.iqm");
        jrGun.alpha = 1;
        jrGun.scale = cvar("cg_viewmodelScale");
        jrGun.renderflags = RF_DEPTHHACK | RF_FIRSTPERSON;
        jrGun.origin=[cvar("cg_gunX")+cvar("cl_gunx"),
            -cvar("cg_gunY")-cvar("cl_guny"),cvar("cg_gunZ")+cvar("cl_gunz")];

        jrPlayer.m_julietReloadSequence = 5i;
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 10) == 0, "first sight adopts the count without flashing");
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 10.1) == 0, "no flash without a new reload");
        jrPlayer.m_julietReloadSequence = 6i;
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 20) > 0.6, "a new reload flashes at full strength");
        jrPlayer.m_julietReloadSequence = 5i;
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 20.05) > 0, "prediction rollback does not cancel the flash");
        jrPlayer.m_julietReloadSequence = 6i;
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 20.1) < JulietReloadFX_Opacity(jrPlayer, 20.05),
            "flash decays");
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 20.1) > 0, "replayed count does not restart the flash");
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 20.301) == 0, "flash ends after 0.3 seconds");
        jrPlayer.m_julietReloadSequence = 7i;
        jrPlayer.health = 0;
        JrExpect(JulietReloadFX_Opacity(jrPlayer, 30) == 0, "dead players do not flash");
        jrPlayer.health = 4;
    }
    drawfill('0 0 0',[w,h],[0.055,0.07,0.10],1);
    float ages[4] = { -1, 0, 0.1, 0.2 };
    for (int row=0; row<2; row++) {
        for (int col=0; col<4; col++) {
            clearscene();
            vector pos=[col*w/4,row*h/2];
            setproperty(VF_VIEWPORT,pos+[0,22],[w/4-2,(w/4-2)*1.3]);
            setproperty(VF_DRAWWORLD,0);
            setproperty(VF_VIEWENTITY,0);
            jrPlayer.m_julietReloadFlashStart = ages[col] < 0 ? 0 : cltime - ages[col];
            if (!row) {
                vector camera='90 -60 30';
                setproperty(VF_AFOV,55);
                setproperty(VF_ORIGIN,camera);
                setproperty(VF_ANGLES,vectoangles('0 0 4'-camera));
                addentity(jrPlayer);
                JulietReloadFX_DrawModel(jrPlayer, jrPlayer);
            } else {
                setproperty(VF_AFOV,cvar("fov"));
                setproperty(VF_ORIGIN,'0 0 0');
                setproperty(VF_ANGLES,'0 0 0');
                addentity(jrGun);
                JulietReloadFX_DrawModel(jrPlayer, jrGun);
            }
            renderscene();
            drawstring(pos+[6,3],ages[col] < 0 ? "no flash" : sprintf("+%gs", ages[col]),[12,12],[1,1,1],1,0);
        }
    }
    if (cltime>3 && !jrStage) {
        localcmd("screenshot juliet_reload_preview.png\n"); jrStage=1;
    }
    if (cltime>4 && jrStage==1) {
        print("JULIET_RELOAD_PREVIEW_PASS\n"); localcmd("quit\n"); jrStage=2;
    }
}
