/* Dedicated SSQC must reclaim deferred deletes without a CSQC/menu frame. */
int skeletonTestStage, skeletonTestCount, skeletonTestModel;
float skeletonTestHeld[1024];

__wrap void StartFrame(void)
{
    prior();
    if (time < 2) return;
    if (!skeletonTestModel) {
        precache_model("models/player/joker.iqm");
        skeletonTestModel = getmodelindex("models/player/joker.iqm");
        if (!skeletonTestModel) error("DEDICATED_SKELETONS_FAIL: missing model");
    }
    if (cvar("skeleton_test_capacity") && !skeletonTestStage) {
        int count = 0;
        for (int i = 0; i < 1024; i++) {
            float handle = skel_create(skeletonTestModel);
            if (!handle) break;
            skeletonTestHeld[count++] = handle;
        }
        if (!count || skel_create(skeletonTestModel) != 0)
            error("DEDICATED_SKELETONS_FAIL: exhausted pool must return zero");
        print(sprintf("DEDICATED_SKELETONS_CAPACITY: %i held; overflow rejected\n", count));
        for (int i = 0; i < count; i++) skel_delete(skeletonTestHeld[i]);
        skeletonTestStage = 1;
        return; /* Let the engine finish the frame and reclaim pending slots. */
    }
    for (int i = 0; i < 64; i++) {
        float handle = skel_create(skeletonTestModel);
        if (!handle) error("DEDICATED_SKELETONS_FAIL: deleted slots were not reclaimed");
        skel_delete(handle);
        skeletonTestCount++;
    }
    if (skeletonTestCount >= 8192) {
        print(sprintf("DEDICATED_SKELETONS_PASS: %i allocations/deletes across frames\n", skeletonTestCount));
        localcmd("quit\n");
    }
}
