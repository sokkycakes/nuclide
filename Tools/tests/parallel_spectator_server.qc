/* Test-only instrumentation: run the real network input and command handlers. */
void Cycle_Check(ncSpectator spec, string source)
{
    entity target = edict_num(spec.m_spectatingEntity);
    bool valid = Spectator_IsValidChaseTarget(spec, target)
        && spec.pp_instance == 0 && userinfo.GetInteger(spec, "*arena_id") == 0
        && (!g_ppInitialized || (spec.dimension_see == target.dimension_seen
            && spec.dimension_solid == 1 && !PP_Compatible(spec, target)));
    print(sprintf("CYCLE_SERVER %s name=%s source=%s target=%s arena=%i view=%g home=%i\n",
        valid ? "PASS" : "FAIL", spec.netname, source, target.netname,
        target.pp_instance, spec.dimension_see, spec.pp_instance));
}

__wrap void SV_RunClientCommand(void)
{
    float impulse = input_impulse;
    prior();
    if (impulse == IMPULSE_SPEC_NEXT || impulse == IMPULSE_SPEC_PREV)
        Cycle_Check((ncSpectator)self, impulse == IMPULSE_SPEC_NEXT ? "next" : "prev");
}

__wrap float Cmd_ParseClientCommand(ncClient sender, string cmd, int argc)
{
    bool targetCommand = substring(cmd, 0, 10) == "specTarget";
    float result = prior(sender, cmd, argc);
    if (targetCommand) Cycle_Check((ncSpectator)sender, "list");
    return result;
}
