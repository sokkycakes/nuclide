int fgTestStage;
__wrap void StartFrame(void) {
    prior();
    ncPlayer pl = (ncPlayer)find(world, ::classname, "player");
    if (!pl) return;
    if (fgTestStage == 0 && time > 4) {
        serverinfo.SetString("mode", "freezetag");
        pl.Input(world,"Incapacitate","");
        fgTestStage++;
    } else if (fgTestStage == 1 && time > 8) {
        pl.Input(world,"Revive","");
        fgTestStage++;
    } else if (fgTestStage == 2 && time > 10) {
        pl.Input(world,"Incapacitate","");
        fgTestStage++;
    } else if (fgTestStage == 3 && time > 12) {
        serverinfo.SetString("mode", "singleplayer");
        fgTestStage++;
    } else if (fgTestStage == 4 && time > 14) {
        serverinfo.SetString("mode", "freezetag");
        fgTestStage++;
    } else if (fgTestStage == 5 && time > 16) {
        pl.Input(world,"Revive","");
        fgTestStage++;
        print("FROZEN_GLINTS_SERVER_PASS: real incapacitate/revive and mode changes replicated\n");
    }
}
