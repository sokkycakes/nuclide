/* Render the real replicated hook and client rope in both viewing modes. */
float grapplePreviewStart;
int grapplePreviewStage;
bool grapplePreviewPolygon;
int grapplePreviewVertices;
vector grapplePreviewPoints[4];
__wrap void R_BeginPolygon(string material, optional float flags, optional float is2d)
{
    grapplePreviewPolygon = material == "textures/grapple/rope";
    prior(material,flags,is2d);
}
__wrap void R_PolygonVertex(vector position, vector uv, vector color, float alpha)
{
    if (grapplePreviewPolygon) {
        if (grapplePreviewVertices < 4) grapplePreviewPoints[grapplePreviewVertices] = position;
        grapplePreviewVertices++;
    }
    prior(position,uv,color,alpha);
}
void GrapplePreviewCheckCable(vector start, vector end)
{
    if (grapplePreviewVertices != 4
        || vlen((grapplePreviewPoints[0]+grapplePreviewPoints[1])*0.5-start) > 0.01
        || vlen((grapplePreviewPoints[2]+grapplePreviewPoints[3])*0.5-end) > 0.01)
        error("GRAPPLE_PREVIEW cable is not one straight ribbon between endpoints");
}
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w,h,focus);
    if (!grapplePreviewStart) { grapplePreviewStart = cltime; localcmd("togglemenu 0\n"); }
    drawfill([0,0], [w,h], [0.11,0.13,0.16], 1, DRAWFLAG_NORMAL);
    clearscene();
    setproperty(VF_MIN, [0,0]); setproperty(VF_SIZE, [w,h]);
    setproperty(VF_DRAWWORLD, 0.0); setproperty(VF_VIEWENTITY, 0.0);
    vector eye = [120,-260,1138], target = [165,0,1038];
    if (grapplePreviewStage == 2) {
        eye = [4,2,1044]; target = [324,2,1044];
        setproperty(VF_VIEWENTITY, stof(serverkey("grapple_owner")));
    }
    setproperty(VF_ORIGIN, eye);
    setproperty(VF_ANGLES, vectoangles(target-eye));
    setproperty(VF_AFOV, 65.0);
    setproperty(VF_ACTIVESEAT, 0.0);
    CSQC_UpdateSeat();
    ncPlayer ownerPlayer = (ncPlayer)findfloat(world, entnum, stof(serverkey("grapple_owner")));
    float savedMask = ownerPlayer.drawmask;
    if (grapplePreviewStage == 2 && ownerPlayer) ownerPlayer.drawmask = 0;
    addentities(MASK_ENGINE);
    if (ownerPlayer) ownerPlayer.drawmask = savedMask;
    entity savedViewer = pSeat->m_ePlayer;
    bool savedDrawPlayer = g_view.m_bDrawLocalPlayer;
    if (grapplePreviewStage == 2) {
        pSeat->m_ePlayer = ownerPlayer;
        g_view.m_bDrawLocalPlayer = false;
        if (vlen(GrappleRope_Start(ownerPlayer,ownerPlayer.entnum)-[20,-14,1036]) > 0.01)
            error("GRAPPLE_PREVIEW first-person rope did not follow the camera");
    }
    grapplePreviewVertices = 0;
    renderscene();
    if (grapplePreviewStage == 2) GrapplePreviewCheckCable([20,-14,1036],[320,0,1044]);
    pSeat->m_ePlayer = savedViewer;
    g_view.m_bDrawLocalPlayer = savedDrawPlayer;
    float elapsed = cltime - grapplePreviewStart;
    entity rope = find(world, classname, "stiletto_grapple_rope");
    if (elapsed > 3 && grapplePreviewStage == 0) {
        float hookNumber = stof(serverkey("grapple_hook"));
        if (!(float)getentity(hookNumber, GE_ACTIVE)) error("GRAPPLE_PREVIEW missing hook snapshot");
        if (!rope || rope.grappleHookNum != hookNumber || !rope.grappleLatched)
            error("GRAPPLE_PREVIEW missing rendered latched rope");
        vector start = GrappleRope_Start(ownerPlayer, rope.grappleOwnerNum);
        vector end = getentity(hookNumber, GE_ORIGIN);
        if (vlen(start-[16,-16,1036]) > 1 || vlen(end-[320,0,1044]) > 1)
            error("GRAPPLE_PREVIEW incorrect rendered endpoints");
        GrapplePreviewCheckCable(start,end);
        print(sprintf("GRAPPLE_PREVIEW_ROPE straight cable start=%v end=%v\n", start,end));
        localcmd("screenshot collier_grapple_preview.png\n"); grapplePreviewStage = 1;
    }
    if (elapsed > 3.3 && grapplePreviewStage == 1) grapplePreviewStage = 2;
    if (elapsed > 4 && grapplePreviewStage == 2) {
        localcmd("screenshot collier_grapple_firstperson.png\nset grapple_preview_phase 2\n"); grapplePreviewStage = 3;
    }
    if (elapsed > 5 && grapplePreviewStage == 3) {
        if (!rope || rope.grappleLatched) error("GRAPPLE_PREVIEW missing flying cable");
        GrapplePreviewCheckCable([16,-16,1036],[320,0,1044]);
        localcmd("screenshot collier_grapple_flying.png\n"); grapplePreviewStage = 4;
    }
    if (elapsed > 5.3 && grapplePreviewStage == 4) {
        localcmd("set grapple_preview_phase 3\n"); grapplePreviewStage = 5;
    }
    if (elapsed > 6 && grapplePreviewStage == 5) {
        if (!rope || grapplePreviewVertices != 0)
            error("GRAPPLE_PREVIEW close-range cable was not hidden");
        if (!(float)getentity(rope.grappleHookNum, GE_ACTIVE))
            error("GRAPPLE_PREVIEW close-range hiding removed the hook");
        localcmd("set grapple_preview_phase 4\n"); grapplePreviewStage = 6;
    }
    if (elapsed > 6.7 && grapplePreviewStage == 6) {
        if (rope) error("GRAPPLE_PREVIEW release left a rope behind");
        print("GRAPPLE_PREVIEW_PASS straight attached/flying cable, camera attachment, close-range hiding, release cleanup\n");
        localcmd("quit\n"); grapplePreviewStage = 7;
    }
}
