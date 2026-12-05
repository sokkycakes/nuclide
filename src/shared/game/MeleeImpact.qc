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
#endif
