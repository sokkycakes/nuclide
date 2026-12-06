/* Visual fixture: show both replicated opacity states without waiting 80s. */
bool capturePreviewActive;
__wrap string serverkey(string key)
{
    if (key == "arch_capture_open" && capturePreviewActive) return "1";
    return prior(key);
}
float capturePreviewStart;
int capturePreviewStage;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w,h,focus);
    if (!capturePreviewStart) { capturePreviewStart = cltime; localcmd("togglemenu 0\n"); }
    clearscene();
    setproperty(VF_MIN, [0,0]); setproperty(VF_SIZE, [w,h]);
    setproperty(VF_DRAWWORLD, 1.0); setproperty(VF_VIEWENTITY, 0.0);
    vector eye = [-330,-320,-170];
    setproperty(VF_ORIGIN, eye);
    setproperty(VF_ANGLES, vectoangles([16,48,-340] - eye));
    setproperty(VF_AFOV, 65.0);
    renderscene();
    if (cltime - capturePreviewStart > 3 && capturePreviewStage == 0) {
        print(strcat("CAPTURE_PREVIEW_ORIGIN ", serverkey("arch_capture_origin"), "\n"));
        localcmd("screenshot arch_capture_locked.png\n"); capturePreviewStage = 1;
    }
    if (cltime - capturePreviewStart > 4 && capturePreviewStage == 1) {
        capturePreviewActive = true; capturePreviewStage = 2;
    }
    if (cltime - capturePreviewStart > 5 && capturePreviewStage == 2) {
        localcmd("screenshot arch_capture_preview.png\n"); capturePreviewStage = 3;
    }
    if (cltime - capturePreviewStart > 6 && capturePreviewStage == 3) {
        print("ARCH_CAPTURE_PREVIEW_DONE\n"); localcmd("quit\n"); capturePreviewStage = 4;
    }
}
