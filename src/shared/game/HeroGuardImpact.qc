/* A confirmed guard contact, including partial blocks and zero-damage parries.
 * Sent from Player::Damage after all damage eligibility checks. */
#ifdef SERVER
void
HeroGuardImpact_Send(ncPlayer victim, entity attacker, vector damageDirection, vector hitLocation)
{
    // Guard uses the attacker for its facing test. Some projectile callers pass
    // normalized Euler angles as damageDirection, so do not prefer that value.
    vector outward = '0 0 0';
    if (attacker && attacker != victim)
        outward = attacker.origin - victim.origin;
    if (vlen(outward) < 0.001) outward = -damageDirection;
    if (vlen(outward) < 0.001) outward = anglesToForward(victim.v_angle);
    outward = normalize(outward);
    // This is a body-sized guard surface. Center it on the current hull rather
    // than enlarging a head/foot impact around that off-center hit location.
    vector center = victim.origin + (victim.mins+victim.maxs)*0.5;
    float bodyHeight = victim.maxs[2]-victim.mins[2];
    if (bodyHeight <= 1) bodyHeight = 72;
    bodyHeight = bound(24,bodyHeight,256);
    vector extent = (victim.maxs-victim.mins)*0.5;
    float surfaceDistance = fabs(outward[0])*extent[0]
        + fabs(outward[1])*extent[1] + fabs(outward[2])*extent[2];
    vector contact = center + outward*(max(16,surfaceDistance)+10);

    WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
    WriteByte(MSG_MULTICAST, EV_GUARD_IMPACT);
    WriteCoord(MSG_MULTICAST, contact[0]);
    WriteCoord(MSG_MULTICAST, contact[1]);
    WriteCoord(MSG_MULTICAST, contact[2]);
    WriteFloat(MSG_MULTICAST, outward[0]);
    WriteFloat(MSG_MULTICAST, outward[1]);
    WriteFloat(MSG_MULTICAST, outward[2]);
    WriteFloat(MSG_MULTICAST, bodyHeight);
    // The shared multicast wrapper derives the Parallel Play arena from self.
    entity previousSelf = self;
    self = victim;
    multicast(center, MULTICAST_PVS_R);
    self = previousSelf;
}
#endif
