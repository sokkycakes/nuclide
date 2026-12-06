entity cbPreview;
int cbPreviewStage;
__wrap void CSQC_UpdateView(float w, float h, float focus) {
    prior(w,h,focus);
    if (!cbPreview) {
        cbPreview=spawn();
        setmodel(cbPreview,"models/projectiles/collier_bullet.iqm");
        cbPreview.scale=1; cbPreview.alpha=1;
    }
    drawfill('0 0 0',[w,h],'0.055 0.07 0.10',1,DRAWFLAG_NORMAL);
    clearscene(); setproperty(VF_MIN,'0 0 0'); setproperty(VF_SIZE,[w,h]);
    setproperty(VF_DRAWWORLD,0.0); setproperty(VF_VIEWENTITY,0.0);
    setproperty(VF_ORIGIN,'95 -170 90');
    setproperty(VF_ANGLES,vectoangles('20 0 0'-'95 -170 90'));
    setproperty(VF_AFOV,55.0);
    addentity(cbPreview);
    renderscene();
    if (cltime>3 && !cbPreviewStage) {
        localcmd("screenshot collier_bullet_preview.png\n"); cbPreviewStage=1;
    }
    if (cltime>4 && cbPreviewStage==1) {
        print("COLLIER_BULLET_PREVIEW_PASS\n"); localcmd("quit\n"); cbPreviewStage=2;
    }
}
