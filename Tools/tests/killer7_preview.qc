entity k7Models[4];
int k7Stage;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w, h, focus);
    if (!k7Models[0]) {
        string paths[4] = {"models/player/jennifer2/jennifer2.mdl",
            "models/player/joker.iqm", "models/player/mhp3_hunter.iqm",
            "models/player/damus.iqm"};
        for (int i = 0; i < 4; i++) {
            k7Models[i] = spawn();
            /* Mirror networked players: only modelindex, .model left empty. */
            precache_model(paths[i]);
            k7Models[i].modelindex = getmodelindex(paths[i]);
            setsize(k7Models[i], '-16 -16 -36', '16 16 36');
            k7Models[i].alpha = 1;
            k7Models[i].origin = '0 0 0';
            k7Models[i].angles = [0, -15, 0];
            k7Models[i].frame = i < 2 ? 1 : (i == 3 ? 2 : 0);
        }
    }
    drawfill('0 0 0', [w,h], '0.18 0.20 0.24', 1, DRAWFLAG_NORMAL);
    for (int i = 0; i < 4; i++) {
        clearscene();
        setproperty(VF_MIN, [i*w/4, 0]); setproperty(VF_SIZE, [w/4,h]);
        setproperty(VF_DRAWWORLD, 0.0); setproperty(VF_VIEWENTITY, 0.0);
        setproperty(VF_ORIGIN, '215 0 28');
        setproperty(VF_ANGLES, vectoangles('0 0 4' - '215 0 28'));
        setproperty(VF_AFOV, 30.0);
        k7Models[i].frame1time = 0.5;
        HeroCel_AddEntity(k7Models[i]);
        if (k7Models[i].forceshader != 0) error("K7 shader state leaked");
        renderscene();
        string labels[4] = {"COLLIER", "VAGRANT", "ARCHSTILETTO", "JULIET"};
        drawstring([i*w/4+20, h-38], labels[i], '14 14', '1 1 1', 1, DRAWFLAG_NORMAL);
    }
    if (cltime > 3 && k7Stage == 0) {
        localcmd("screenshot killer7_preview.png\n"); k7Stage = 1;
    }
    if (cltime > 4 && k7Stage == 1) {
        localcmd("cg_killer7Cel 0\n"); k7Stage = 2;
    }
    if (cltime > 5 && k7Stage == 2) {
        localcmd("screenshot killer7_stock.png\n"); k7Stage = 3;
    }
    if (cltime > 6 && k7Stage == 3) {
        print("KILLER7_PREVIEW_PASS\n"); localcmd("quit\n"); k7Stage = 4;
    }
}
