/* Only the accepted-damage paths call this, before death can remove a target. */
#ifdef SERVER
void MeleeImpact_Send(entity victim, vector contact, vector direction, float variant)
{
    if (variant < 1) return;
    if (vlen(direction) < 0.001) direction = '1 0 0';
    direction = normalize(direction);
    WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
    WriteByte(MSG_MULTICAST, EV_MELEE_IMPACT);
    WriteCoord(MSG_MULTICAST, contact[0]);
    WriteCoord(MSG_MULTICAST, contact[1]);
    WriteCoord(MSG_MULTICAST, contact[2]);
    WriteFloat(MSG_MULTICAST, direction[0]);
    WriteFloat(MSG_MULTICAST, direction[1]);
    WriteFloat(MSG_MULTICAST, direction[2]);
    WriteByte(MSG_MULTICAST, bound(0, variant-1, 1));
    // Parallel Play scopes multicast using self; retain the victim's arena.
    entity previousSelf = self;
    self = victim;
    multicast(contact, MULTICAST_PVS_R);
    self = previousSelf;
}

/* Guard Break shatter: one burst at the victim's chest, facing where the
 * victim looks. Sent from Stiletto_Combat_GuardBreak. */
void GuardBreakShatter_Send(entity victim)
{
    vector center = victim.origin + (victim.mins+victim.maxs)*0.5;
    center[2] = victim.origin[2] + victim.mins[2] + (victim.maxs[2]-victim.mins[2])*0.68;
    makevectors([0, victim.v_angle[1], 0]);
    vector outward = v_forward;
    center += outward*12;
    WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
    WriteByte(MSG_MULTICAST, EV_GUARDBREAK_SHATTER);
    WriteCoord(MSG_MULTICAST, center[0]);
    WriteCoord(MSG_MULTICAST, center[1]);
    WriteCoord(MSG_MULTICAST, center[2]);
    WriteFloat(MSG_MULTICAST, outward[0]);
    WriteFloat(MSG_MULTICAST, outward[1]);
    WriteFloat(MSG_MULTICAST, outward[2]);
    entity previousSelf = self;
    self = victim;
    multicast(center, MULTICAST_PVS_R);
    self = previousSelf;
}
#endif
