// Generated from original section-4 sequence 577a4a203bb4508f4b4b988a0036e8646737d7493c60c156508d40aeae761728
// Include once in CSQC after the R_* polygon declarations.
// Call each render frame before renderscene. basis_right / basis_up
// include the desired world scale per raw authored coordinate unit.
// age_ticks is source age, not seconds. No implicit loop or emitter.
void DirgeSparkle_Draw(vector center, vector basis_right, vector basis_up, float age_ticks)
{
    if (age_ticks < 0 || age_ticks >= 32) return;
    if (age_ticks < 2)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-268) - basis_up * (-23), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (277) - basis_up * (-23), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (277) - basis_up * (24), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-268) - basis_up * (24), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-120) - basis_up * (-120), '0.0078125 0.00390625 0', '0.501960784 0.419607843 0.37254902', 0.501960784);
        R_PolygonVertex(center + basis_right * (124) - basis_up * (-120), '0.24609375 0.00390625 0', '0.501960784 0.419607843 0.37254902', 0.501960784);
        R_PolygonVertex(center + basis_right * (124) - basis_up * (124), '0.24609375 0.123046875 0', '0.501960784 0.419607843 0.37254902', 0.501960784);
        R_PolygonVertex(center + basis_right * (-120) - basis_up * (124), '0.0078125 0.123046875 0', '0.501960784 0.419607843 0.37254902', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-291) - basis_up * (-291), '0.265625 0.0078125 0', '0.466666667 0.490196078 0.498039216', 0.349019608);
        R_PolygonVertex(center + basis_right * (291) - basis_up * (-291), '0.484375 0.0078125 0', '0.466666667 0.490196078 0.498039216', 0.349019608);
        R_PolygonVertex(center + basis_right * (291) - basis_up * (291), '0.484375 0.1171875 0', '0.466666667 0.490196078 0.498039216', 0.349019608);
        R_PolygonVertex(center + basis_right * (-291) - basis_up * (291), '0.265625 0.1171875 0', '0.466666667 0.490196078 0.498039216', 0.349019608);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 4)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-772) - basis_up * (-57), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (798) - basis_up * (-57), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (798) - basis_up * (59), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-772) - basis_up * (59), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (57) - basis_up * (-772), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (57) - basis_up * (798), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-59) - basis_up * (798), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-59) - basis_up * (-772), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-206) - basis_up * (-206), '0.0078125 0.00390625 0', '0.501960784 0.419607843 0.356862745', 0.501960784);
        R_PolygonVertex(center + basis_right * (213) - basis_up * (-206), '0.24609375 0.00390625 0', '0.501960784 0.419607843 0.356862745', 0.501960784);
        R_PolygonVertex(center + basis_right * (213) - basis_up * (213), '0.24609375 0.123046875 0', '0.501960784 0.419607843 0.356862745', 0.501960784);
        R_PolygonVertex(center + basis_right * (-206) - basis_up * (213), '0.0078125 0.123046875 0', '0.501960784 0.419607843 0.356862745', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-621) - basis_up * (-621), '0.265625 0.0078125 0', '0.435294118 0.482352941 0.498039216', 0.4);
        R_PolygonVertex(center + basis_right * (621) - basis_up * (-621), '0.484375 0.0078125 0', '0.435294118 0.482352941 0.498039216', 0.4);
        R_PolygonVertex(center + basis_right * (621) - basis_up * (621), '0.484375 0.1171875 0', '0.435294118 0.482352941 0.498039216', 0.4);
        R_PolygonVertex(center + basis_right * (-621) - basis_up * (621), '0.265625 0.1171875 0', '0.435294118 0.482352941 0.498039216', 0.4);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 6)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1281) - basis_up * (-86), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.17254902);
        R_PolygonVertex(center + basis_right * (1324) - basis_up * (-86), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.17254902);
        R_PolygonVertex(center + basis_right * (1324) - basis_up * (89), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.17254902);
        R_PolygonVertex(center + basis_right * (-1281) - basis_up * (89), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.17254902);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (86) - basis_up * (-983), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (86) - basis_up * (1016), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-89) - basis_up * (1016), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-89) - basis_up * (-983), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-355) - basis_up * (-355), '0.0078125 0.00390625 0', '0.501960784 0.419607843 0.341176471', 0.501960784);
        R_PolygonVertex(center + basis_right * (367) - basis_up * (-355), '0.24609375 0.00390625 0', '0.501960784 0.419607843 0.341176471', 0.501960784);
        R_PolygonVertex(center + basis_right * (367) - basis_up * (367), '0.24609375 0.123046875 0', '0.501960784 0.419607843 0.341176471', 0.501960784);
        R_PolygonVertex(center + basis_right * (-355) - basis_up * (367), '0.0078125 0.123046875 0', '0.501960784 0.419607843 0.341176471', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-949) - basis_up * (-949), '0.265625 0.0078125 0', '0.403921569 0.474509804 0.498039216', 0.450980392);
        R_PolygonVertex(center + basis_right * (949) - basis_up * (-949), '0.484375 0.0078125 0', '0.403921569 0.474509804 0.498039216', 0.450980392);
        R_PolygonVertex(center + basis_right * (949) - basis_up * (949), '0.484375 0.1171875 0', '0.403921569 0.474509804 0.498039216', 0.450980392);
        R_PolygonVertex(center + basis_right * (-949) - basis_up * (949), '0.265625 0.1171875 0', '0.403921569 0.474509804 0.498039216', 0.450980392);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 8)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1440) - basis_up * (-95), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.184313725);
        R_PolygonVertex(center + basis_right * (1488) - basis_up * (-95), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.184313725);
        R_PolygonVertex(center + basis_right * (1488) - basis_up * (99), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.184313725);
        R_PolygonVertex(center + basis_right * (-1440) - basis_up * (99), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.184313725);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (121) - basis_up * (-1199), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (118) - basis_up * (1240), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-125) - basis_up * (1239), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-122) - basis_up * (-1200), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-600) - basis_up * (-600), '0.0078125 0.00390625 0', '0.501960784 0.419607843 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (620) - basis_up * (-600), '0.24609375 0.00390625 0', '0.501960784 0.419607843 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (620) - basis_up * (620), '0.24609375 0.123046875 0', '0.501960784 0.419607843 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (-600) - basis_up * (620), '0.0078125 0.123046875 0', '0.501960784 0.419607843 0.325490196', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1281) - basis_up * (-1281), '0.265625 0.0078125 0', '0.37254902 0.466666667 0.498039216', 0.501960784);
        R_PolygonVertex(center + basis_right * (1281) - basis_up * (-1281), '0.484375 0.0078125 0', '0.37254902 0.466666667 0.498039216', 0.501960784);
        R_PolygonVertex(center + basis_right * (1281) - basis_up * (1281), '0.484375 0.1171875 0', '0.37254902 0.466666667 0.498039216', 0.501960784);
        R_PolygonVertex(center + basis_right * (-1281) - basis_up * (1281), '0.265625 0.1171875 0', '0.37254902 0.466666667 0.498039216', 0.501960784);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 10)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1319) - basis_up * (-57), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.176470588);
        R_PolygonVertex(center + basis_right * (1363) - basis_up * (-57), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.176470588);
        R_PolygonVertex(center + basis_right * (1363) - basis_up * (59), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.176470588);
        R_PolygonVertex(center + basis_right * (-1319) - basis_up * (59), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.176470588);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (57) - basis_up * (-1079), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (57) - basis_up * (1115), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-59) - basis_up * (1115), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-59) - basis_up * (-1079), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-460) - basis_up * (-460), '0.0078125 0.00390625 0', '0.501960784 0.431372549 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (476) - basis_up * (-460), '0.24609375 0.00390625 0', '0.501960784 0.431372549 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (476) - basis_up * (476), '0.24609375 0.123046875 0', '0.501960784 0.431372549 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (-460) - basis_up * (476), '0.0078125 0.123046875 0', '0.501960784 0.431372549 0.325490196', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1146) - basis_up * (-1146), '0.265625 0.0078125 0', '0.376470588 0.466666667 0.48627451', 0.462745098);
        R_PolygonVertex(center + basis_right * (1146) - basis_up * (-1146), '0.484375 0.0078125 0', '0.376470588 0.466666667 0.48627451', 0.462745098);
        R_PolygonVertex(center + basis_right * (1146) - basis_up * (1146), '0.484375 0.1171875 0', '0.376470588 0.466666667 0.48627451', 0.462745098);
        R_PolygonVertex(center + basis_right * (-1146) - basis_up * (1146), '0.265625 0.1171875 0', '0.376470588 0.466666667 0.48627451', 0.462745098);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 12)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1200) - basis_up * (-47), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.168627451);
        R_PolygonVertex(center + basis_right * (1240) - basis_up * (-47), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.168627451);
        R_PolygonVertex(center + basis_right * (1240) - basis_up * (49), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.168627451);
        R_PolygonVertex(center + basis_right * (-1200) - basis_up * (49), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.168627451);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (47) - basis_up * (-959), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (47) - basis_up * (991), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-49) - basis_up * (991), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-49) - basis_up * (-959), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-369) - basis_up * (-369), '0.0078125 0.00390625 0', '0.501960784 0.443137255 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (381) - basis_up * (-369), '0.24609375 0.00390625 0', '0.501960784 0.443137255 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (381) - basis_up * (381), '0.24609375 0.123046875 0', '0.501960784 0.443137255 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (-369) - basis_up * (381), '0.0078125 0.123046875 0', '0.501960784 0.443137255 0.325490196', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1014) - basis_up * (-1014), '0.265625 0.0078125 0', '0.384313725 0.470588235 0.478431373', 0.42745098);
        R_PolygonVertex(center + basis_right * (1014) - basis_up * (-1014), '0.484375 0.0078125 0', '0.384313725 0.470588235 0.478431373', 0.42745098);
        R_PolygonVertex(center + basis_right * (1014) - basis_up * (1014), '0.484375 0.1171875 0', '0.384313725 0.470588235 0.478431373', 0.42745098);
        R_PolygonVertex(center + basis_right * (-1014) - basis_up * (1014), '0.265625 0.1171875 0', '0.384313725 0.470588235 0.478431373', 0.42745098);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 14)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-1079) - basis_up * (-33), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (1115) - basis_up * (-33), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (1115) - basis_up * (34), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-1079) - basis_up * (34), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (33) - basis_up * (-839), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (33) - basis_up * (867), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-34) - basis_up * (867), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-34) - basis_up * (-839), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-283) - basis_up * (-283), '0.0078125 0.00390625 0', '0.501960784 0.454901961 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (292) - basis_up * (-283), '0.24609375 0.00390625 0', '0.501960784 0.454901961 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (292) - basis_up * (292), '0.24609375 0.123046875 0', '0.501960784 0.454901961 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (-283) - basis_up * (292), '0.0078125 0.123046875 0', '0.501960784 0.454901961 0.325490196', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-881) - basis_up * (-881), '0.265625 0.0078125 0', '0.388235294 0.474509804 0.470588235', 0.392156863);
        R_PolygonVertex(center + basis_right * (881) - basis_up * (-881), '0.484375 0.0078125 0', '0.388235294 0.474509804 0.470588235', 0.392156863);
        R_PolygonVertex(center + basis_right * (881) - basis_up * (881), '0.484375 0.1171875 0', '0.388235294 0.474509804 0.470588235', 0.392156863);
        R_PolygonVertex(center + basis_right * (-881) - basis_up * (881), '0.265625 0.1171875 0', '0.388235294 0.474509804 0.470588235', 0.392156863);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 16)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-892) - basis_up * (-23), '0.0078125 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (922) - basis_up * (-23), '0.24609375 0.00390625 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (922) - basis_up * (24), '0.24609375 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_PolygonVertex(center + basis_right * (-892) - basis_up * (24), '0.0078125 0.123046875 0', '0.419607843 0.501960784 0.37254902', 0.164705882);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-191) - basis_up * (-191), '0.0078125 0.00390625 0', '0.501960784 0.466666667 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (198) - basis_up * (-191), '0.24609375 0.00390625 0', '0.501960784 0.466666667 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (198) - basis_up * (198), '0.24609375 0.123046875 0', '0.501960784 0.466666667 0.325490196', 0.501960784);
        R_PolygonVertex(center + basis_right * (-191) - basis_up * (198), '0.0078125 0.123046875 0', '0.501960784 0.466666667 0.325490196', 0.501960784);
        R_EndPolygon();
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-748) - basis_up * (-748), '0.265625 0.0078125 0', '0.396078431 0.478431373 0.462745098', 0.356862745);
        R_PolygonVertex(center + basis_right * (748) - basis_up * (-748), '0.484375 0.0078125 0', '0.396078431 0.478431373 0.462745098', 0.356862745);
        R_PolygonVertex(center + basis_right * (748) - basis_up * (748), '0.484375 0.1171875 0', '0.396078431 0.478431373 0.462745098', 0.356862745);
        R_PolygonVertex(center + basis_right * (-748) - basis_up * (748), '0.265625 0.1171875 0', '0.396078431 0.478431373 0.462745098', 0.356862745);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 18)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-676) - basis_up * (-676), '0.265625 0.0078125 0', '0.4 0.482352941 0.454901961', 0.321568627);
        R_PolygonVertex(center + basis_right * (676) - basis_up * (-676), '0.484375 0.0078125 0', '0.4 0.482352941 0.454901961', 0.321568627);
        R_PolygonVertex(center + basis_right * (676) - basis_up * (676), '0.484375 0.1171875 0', '0.4 0.482352941 0.454901961', 0.321568627);
        R_PolygonVertex(center + basis_right * (-676) - basis_up * (676), '0.265625 0.1171875 0', '0.4 0.482352941 0.454901961', 0.321568627);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 20)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-602) - basis_up * (-602), '0.265625 0.0078125 0', '0.407843137 0.48627451 0.447058824', 0.28627451);
        R_PolygonVertex(center + basis_right * (602) - basis_up * (-602), '0.484375 0.0078125 0', '0.407843137 0.48627451 0.447058824', 0.28627451);
        R_PolygonVertex(center + basis_right * (602) - basis_up * (602), '0.484375 0.1171875 0', '0.407843137 0.48627451 0.447058824', 0.28627451);
        R_PolygonVertex(center + basis_right * (-602) - basis_up * (602), '0.265625 0.1171875 0', '0.407843137 0.48627451 0.447058824', 0.28627451);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 22)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-530) - basis_up * (-530), '0.265625 0.0078125 0', '0.411764706 0.490196078 0.435294118', 0.247058824);
        R_PolygonVertex(center + basis_right * (530) - basis_up * (-530), '0.484375 0.0078125 0', '0.411764706 0.490196078 0.435294118', 0.247058824);
        R_PolygonVertex(center + basis_right * (530) - basis_up * (530), '0.484375 0.1171875 0', '0.411764706 0.490196078 0.435294118', 0.247058824);
        R_PolygonVertex(center + basis_right * (-530) - basis_up * (530), '0.265625 0.1171875 0', '0.411764706 0.490196078 0.435294118', 0.247058824);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 24)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-457) - basis_up * (-457), '0.265625 0.0078125 0', '0.419607843 0.494117647 0.42745098', 0.211764706);
        R_PolygonVertex(center + basis_right * (457) - basis_up * (-457), '0.484375 0.0078125 0', '0.419607843 0.494117647 0.42745098', 0.211764706);
        R_PolygonVertex(center + basis_right * (457) - basis_up * (457), '0.484375 0.1171875 0', '0.419607843 0.494117647 0.42745098', 0.211764706);
        R_PolygonVertex(center + basis_right * (-457) - basis_up * (457), '0.265625 0.1171875 0', '0.419607843 0.494117647 0.42745098', 0.211764706);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 26)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-384) - basis_up * (-384), '0.265625 0.0078125 0', '0.423529412 0.498039216 0.419607843', 0.176470588);
        R_PolygonVertex(center + basis_right * (384) - basis_up * (-384), '0.484375 0.0078125 0', '0.423529412 0.498039216 0.419607843', 0.176470588);
        R_PolygonVertex(center + basis_right * (384) - basis_up * (384), '0.484375 0.1171875 0', '0.423529412 0.498039216 0.419607843', 0.176470588);
        R_PolygonVertex(center + basis_right * (-384) - basis_up * (384), '0.265625 0.1171875 0', '0.423529412 0.498039216 0.419607843', 0.176470588);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 28)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-312) - basis_up * (-312), '0.265625 0.0078125 0', '0.431372549 0.501960784 0.411764706', 0.141176471);
        R_PolygonVertex(center + basis_right * (312) - basis_up * (-312), '0.484375 0.0078125 0', '0.431372549 0.501960784 0.411764706', 0.141176471);
        R_PolygonVertex(center + basis_right * (312) - basis_up * (312), '0.484375 0.1171875 0', '0.431372549 0.501960784 0.411764706', 0.141176471);
        R_PolygonVertex(center + basis_right * (-312) - basis_up * (312), '0.265625 0.1171875 0', '0.431372549 0.501960784 0.411764706', 0.141176471);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 30)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-239) - basis_up * (-239), '0.265625 0.0078125 0', '0.435294118 0.505882353 0.403921569', 0.105882353);
        R_PolygonVertex(center + basis_right * (239) - basis_up * (-239), '0.484375 0.0078125 0', '0.435294118 0.505882353 0.403921569', 0.105882353);
        R_PolygonVertex(center + basis_right * (239) - basis_up * (239), '0.484375 0.1171875 0', '0.435294118 0.505882353 0.403921569', 0.105882353);
        R_PolygonVertex(center + basis_right * (-239) - basis_up * (239), '0.265625 0.1171875 0', '0.435294118 0.505882353 0.403921569', 0.105882353);
        R_EndPolygon();
        return;
    }
    if (age_ticks < 32)
    {
        R_BeginPolygon("textures/dirge/sparkle_atlas", 0, 0);
        R_PolygonVertex(center + basis_right * (-165) - basis_up * (-165), '0.265625 0.0078125 0', '0.443137255 0.509803922 0.396078431', 0.0705882353);
        R_PolygonVertex(center + basis_right * (165) - basis_up * (-165), '0.484375 0.0078125 0', '0.443137255 0.509803922 0.396078431', 0.0705882353);
        R_PolygonVertex(center + basis_right * (165) - basis_up * (165), '0.484375 0.1171875 0', '0.443137255 0.509803922 0.396078431', 0.0705882353);
        R_PolygonVertex(center + basis_right * (-165) - basis_up * (165), '0.265625 0.1171875 0', '0.443137255 0.509803922 0.396078431', 0.0705882353);
        R_EndPolygon();
        return;
    }
}
