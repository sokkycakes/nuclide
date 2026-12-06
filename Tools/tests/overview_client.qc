/* Verify the final rendered camera, after prediction and spectator handling. */
var float overviewNextReport;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w,h,focus);
    string phase = getplayerkeyvalue(player_localnum,"*overview_phase");
    if (STRING_SET(phase) && time > overviewNextReport && g_view) {
        overviewNextReport = time + 1;
        print(sprintf("OVERVIEW_RENDER %s origin=%v angles=%v\n", phase, g_view.GetCameraOrigin(), g_view.GetCameraAngle()));
    }
}
