/* Inject wheel events at the UI boundary, then inspect the replicated camera. */
var int cycleLastStep;
var float cycleCheckAt;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w, h, focus);
    int step = (int)cvar("cycle_step");
    if (step && step != cycleLastStep) {
        cycleLastStep = step;
        cycleCheckAt = time + 1;
        if (step <= 10) {
            bool accepted = CSQC_InputEvent(IE_KEYDOWN, step <= 5 ? K_MWHEELUP : K_MWHEELDOWN, 0, 0);
            print(sprintf("CYCLE_WHEEL %s step=%i\n", accepted ? "PASS" : "FAIL", step));
        }
    }
    if (!cycleCheckAt || time < cycleCheckAt) return;
    cycleCheckAt = 0;
    ncSpectator spec = (ncSpectator)Spectator_EntityForPlayerSlot(player_localnum + 1);
    if (!spec) {
        print(sprintf("CYCLE_CLIENT FAIL step=%i missing_local_entity\n", step));
        return;
    }
    entity target = Spectator_EntityForPlayerSlot(spec.m_spectatingEntity);
    bool geometry = !serverinfo.GetInteger("parallel_play");
    for (entity e = world; (e = nextent(e));)
        if (e.modelindex && vlen(e.origin - spec.origin) < 1800 && e.solid == SOLID_BSP) geometry = true;
    bool valid = Spectator_HasChaseTargetEntity(spec, target) && geometry
        && ArenaViewInfo_String("arena_name1") == getplayerkeyvalue(spec.m_spectatingEntity - 1, "*pp_arena_name1")
        && ArenaInfo_String("arena_state") == getplayerkeyvalue(player_localnum, "*pp_arena_state")
        && spec.m_spectatingMode != SPECMODE_FREE && vlen(spec.origin - target.origin) < 64;
    print(sprintf("CYCLE_CLIENT %s step=%i target=%s slot=%g geometry=%i origin=%v\n",
        valid ? "PASS" : "FAIL", step, getplayerkeyvalue(spec.m_spectatingEntity - 1, "name"),
        spec.m_spectatingEntity, (int)geometry, spec.origin));
}
