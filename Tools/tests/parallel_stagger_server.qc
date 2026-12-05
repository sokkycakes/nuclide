/* Test-only: arena reset must preserve each connected player's input helpers. */
__wrap void SVPF_parallel_Reset(int instance)
{
    entity saved[64];
    int count = 0;
    for (entity e = world; (e = nextent(e));) {
        if ((e.classname == "NSXRSpace" || e.classname == "NSXRInput")
            && e.owner && is.Client(e.owner) && count < 64) saved[count++] = e;
    }
    prior(instance);
    bool valid = true;
    for (int n = 0; n < count; n++)
        if (wasfreed(saved[n]) || !saved[n].owner) valid = false;
    for (entity e = world; (e = nextent(e));) {
        if (!is.Client(e) || !e._isPlayer) continue;
        ncClient pl = (ncClient)e;
        valid = valid && pl.m_xrSpace && pl.m_xrSpace.owner == pl
            && pl.m_xrInputHead && pl.m_xrInputHead.owner == pl
            && pl.m_xrInputLeft && pl.m_xrInputLeft.owner == pl
            && pl.m_xrInputRight && pl.m_xrInputRight.owner == pl
            && pl.m_xrInputHead != pl.m_xrInputLeft && pl.m_xrInputLeft != pl.m_xrInputRight
            && pl.m_xrInputHead.InputFrame && pl.m_xrInputLeft.InputFrame && pl.m_xrInputRight.InputFrame;
    }
    print(sprintf("STAGGER_INPUT %s arena=%i retained=%i\n", valid ? "PASS" : "FAIL", instance, count));
}
