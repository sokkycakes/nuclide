/* Dirge a0033.fed slot 6 BARIA_01_HIT_01A, all three non-null FED units.
 * Geometry, UV scroll and tint animation are sampled from the source operations.
 * 30 ticks/second is the reference preview clock, pending retail timing capture. */
#include "dirge_barrier_data.qc"
var float autocvar_cg_guardImpact = 1;
var float autocvar_cg_guardImpact_scale = 1;
var float autocvar_cg_guardImpact_tickRate = 30;
var float autocvar_cg_guardImpact_debug = 0;
.float guardImpactStart;
.float guardImpactRate;
.vector guardImpactX;
.vector guardImpactY;
.vector guardImpactZ;

void GuardImpact_Precache(void)
{
    for (int i = 0; i < 4; i++) shaderforname(sprintf("textures/dirge_barrier/batch_%i", i));
}

void GuardImpact_Destroy(void) { remove(self); }

float GuardImpact_Draw(void)
{
    float tick = (cltime - self.guardImpactStart) * self.guardImpactRate;
    if (tick >= 30) return PREDRAW_NEXT;
    if (autocvar_cg_guardImpact)
        DirgeBarrier_Draw(DIRGE_BARRIER_HIT, tick, self.origin,
            self.guardImpactX, self.guardImpactY, self.guardImpactZ);
    return PREDRAW_NEXT;
}

void GuardImpact_Spawn(vector contact, vector outward, float bodyHeight)
{
    if (!autocvar_cg_guardImpact) return;
    // Bounded transient entities; rapid/multi-pellet hits can overlap.
    entity cursor = world;
    entity oldest = world;
    int count = 0;
    while ((cursor = find(cursor, ::classname, "dirge_guard_impact"))) {
        count++;
        if (!oldest || cursor.guardImpactStart < oldest.guardImpactStart) oldest = cursor;
    }
    if (count >= 32 && oldest) remove(oldest);
    if (vlen(outward) < 0.001) outward = '1 0 0';
    outward = normalize(outward);
    // The authored front is local -Z. Turn the whole basis 180 degrees (not a
    // mirror) so that side faces the attacker and the depth curves back inward.
    vector axisZ = -outward;
    vector up = fabs(axisZ[2]) > 0.99 ? '0 1 0' : '0 0 1';
    vector right = normalize(crossproduct(up, axisZ));
    up = normalize(crossproduct(axisZ, right));
    // FED mesh 27 spans 55.43104 units at its authored active scale. Match its
    // diameter to the server's current player height, including crouching.
    float scale = bound(24,bodyHeight,256)/55.43104
        * bound(0.05, autocvar_cg_guardImpact_scale, 4);
    entity fx = spawn();
    fx.classname = "dirge_guard_impact";
    fx.guardImpactStart = cltime;
    fx.guardImpactRate = bound(1, autocvar_cg_guardImpact_tickRate, 120);
    fx.guardImpactX = right * scale;
    fx.guardImpactY = up * scale;
    fx.guardImpactZ = axisZ * scale;
    fx.predraw = GuardImpact_Draw;
    fx.drawmask = MASK_ENGINE;
    fx.solid = SOLID_NOT;
    fx.think = GuardImpact_Destroy;
    fx.nextthink = time + 30/fx.guardImpactRate;
    setsize(fx, '-64 -64 -64' * scale, '64 64 64' * scale);
    setorigin(fx, contact);
    if (autocvar_cg_guardImpact_debug)
        print(sprintf("GUARD_IMPACT: origin=%v outward=%v height=%g scale=%g rate=%g\n", contact, outward, bodyHeight, scale, fx.guardImpactRate));
}

void GuardImpact_Parse(void)
{
    vector contact, outward;
    contact[0] = readcoord(); contact[1] = readcoord(); contact[2] = readcoord();
    outward[0] = readfloat(); outward[1] = readfloat(); outward[2] = readfloat();
    float bodyHeight = readfloat();
    GuardImpact_Spawn(contact, outward, bodyHeight);
}
