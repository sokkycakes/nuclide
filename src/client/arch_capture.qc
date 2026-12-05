/* World-space, depth-tested hologram; checker cells use vertex alpha so
 * the pale-yellow wall fades continuously to zero at its upper edge. */
void ArchCapture_Render(void)
{
    if (serverkey("mode") != "archstiletto") return;
    string originText = serverkey("arch_capture_origin");
    if (originText == "") return;
    vector center = stov(originText);
    float opacity = stof(serverkey("arch_capture_open")) ? 0.65 : 0.2;
    shaderforname("arch_capture_hologram", "{\ncull disable\nsurfaceparm trans\n{\nmap $whiteimage\nblendfunc GL_SRC_ALPHA GL_ONE_MINUS_SRC_ALPHA\nrgbGen vertex\nalphaGen vertex\n}\n}");
    vector color = [1, 0.94, 0.58];
    for (int side = 0; side < 4; side++) {
        vector start, along;
        if (side == 0) { start = [-112,-112,1]; along = [1,0,0]; }
        else if (side == 1) { start = [112,-112,1]; along = [0,1,0]; }
        else if (side == 2) { start = [112,112,1]; along = [-1,0,0]; }
        else { start = [-112,112,1]; along = [0,-1,0]; }
        for (int x = 0; x < 14; x++) {
            for (int z = 0; z < 6; z++) {
                float checker = ((x + z) & 1) ? 1 : 0.16;
                float bottomAlpha = opacity * checker * (1 - (float)z / 6);
                float topAlpha = opacity * checker * (1 - (float)(z + 1) / 6);
                vector a = center + start + along * (x * 16) + [0,0,z*16];
                vector b = a + along * 16;
                R_BeginPolygon("arch_capture_hologram", 0, 0);
                R_PolygonVertex(a, [0,0], color, bottomAlpha);
                R_PolygonVertex(b, [0,0], color, bottomAlpha);
                R_PolygonVertex(b + [0,0,16], [0,0], color, topAlpha);
                R_PolygonVertex(a + [0,0,16], [0,0], color, topAlpha);
                R_EndPolygon();
            }
        }
    }
}
__wrap void renderscene(void) { ArchCapture_Render(); prior(); }
