/* Render-only pose history. Never allocate effects during replayed physics. */
#ifdef CLIENT
var float autocvar_cg_onionFX = 1;
var float autocvar_cg_onionFX_debug = 0;
.float onionBorn;
.float onionKind;
.float onionFatness;

void
StilettoOnionFX_Clear(ncPlayer pl)
{
    for (int i = 0; i < 6; i++) {
        entity ghost = pl.m_onionGhosts[i];
        if (!ghost) continue;
        if (ghost.skeletonindex) skel_delete(ghost.skeletonindex);
        remove(ghost);
        pl.m_onionGhosts[i] = __NULL__;
    }
    pl.m_onionCursor = 0;
    pl.m_onionEmitUntil = 0;
    pl.m_onionNextSample = 0;
}

void
StilettoOnionFX_Capture(ncPlayer pl, vector drawOrigin)
{
    int slot = pl.m_onionCursor;
    entity ghost = pl.m_onionGhosts[slot];
    if (!ghost) {
        ghost = spawn();
        pl.m_onionGhosts[slot] = ghost;
    }
    if (ghost.modelindex != pl.modelindex && ghost.skeletonindex) {
        skel_delete(ghost.skeletonindex);
        ghost.skeletonindex = 0;
    }
    ghost.modelindex = pl.modelindex;
    // Relink the owned render copy so BSP/PVS bounds follow the saved pose.
    // Never relink or move the authoritative player for this effect.
    setsize(ghost, pl.mins - [16,16,16], pl.maxs + [16,16,16]);
    setorigin(ghost, drawOrigin);
    ghost.angles = pl.angles;
    ghost.scale = pl.scale;
    ghost.skin = pl.skin;
    ghost.frame = pl.frame;
    ghost.frame2 = pl.frame2;
    ghost.frame1time = pl.frame1time;
    ghost.frame2time = pl.frame2time;
    ghost.lerpfrac = pl.lerpfrac;
    ghost.subblendfrac = pl.subblendfrac;
    ghost.subblend2frac = pl.subblend2frac;
    ghost.basebone = pl.basebone;
    ghost.baseframe = pl.baseframe;
    ghost.baseframe2 = pl.baseframe2;
    ghost.baseframe1time = pl.baseframe1time;
    ghost.baseframe2time = pl.baseframe2time;
    ghost.baselerpfrac = pl.baselerpfrac;
    ghost.bonecontrol1 = pl.bonecontrol1;
    ghost.bonecontrol2 = pl.bonecontrol2;
    ghost.bonecontrol3 = pl.bonecontrol3;
    ghost.bonecontrol4 = pl.bonecontrol4;
    ghost.bonecontrol5 = pl.bonecontrol5;
    if (pl.skeletonindex) {
        if (!ghost.skeletonindex) ghost.skeletonindex = skel_create(pl.modelindex);
        skel_copybones(ghost.skeletonindex, pl.skeletonindex, 0, 0);
    } else if (ghost.skeletonindex) {
        skel_delete(ghost.skeletonindex);
        ghost.skeletonindex = 0;
    }
    // No collision, think, networking, live attachment, or inherited player FX.
    ghost.effects = EF_NOSHADOW;
    ghost.renderflags = 0;
    ghost.drawmask = 0;
    ghost.onionBorn = cltime;
    ghost.onionKind = pl.m_onionKind;
    ghost.onionFatness = pl.fatness;
    pl.m_onionCursor = (slot + 1) % 6;
}

void
StilettoOnionFX_Draw(ncPlayer pl, vector drawOrigin, bool visible)
{
    // Missing views, teleports and model changes must not join unrelated poses.
    bool discontinuity = pl.m_onionInitialized &&
        (cltime < pl.m_onionLastDraw || cltime - pl.m_onionLastDraw > 0.5 ||
         (pl.m_heroWarpTime <= 0 && vlen(drawOrigin - pl.m_onionLastOrigin) > 128));
    pl.m_onionLastDraw = cltime;
    pl.m_onionLastOrigin = drawOrigin;
    if (!pl.m_onionInitialized || discontinuity || !autocvar_cg_onionFX ||
        pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC) || !pl.modelindex ||
        pl.GetRenderMode() == RM_DONTRENDER) {
        StilettoOnionFX_Clear(pl);
        pl.m_onionSeenSequence = pl.m_stilettoEchoSequence;
        pl.m_onionInitialized = true;
        return;
    }
    // High-water mark survives prediction rollback and repeated view draws.
    if (pl.m_stilettoEchoSequence > pl.m_onionSeenSequence) {
        pl.m_onionSeenSequence = pl.m_stilettoEchoSequence;
        pl.m_onionKind = pl.m_stilettoEchoKind;
        pl.m_onionNextSample = cltime;
        pl.m_onionEmitUntil = cltime + 0.18;
        if (autocvar_cg_onionFX_debug)
            print(sprintf("ONION_FX: ent=%g sequence=%i kind=%i\n", pl.entnum,
                pl.m_onionSeenSequence, pl.m_onionKind));
        if (pl.m_onionKind == 2) {
            StilettoOnionFX_Capture(pl, drawOrigin);
            pl.m_onionEmitUntil = 0; // one frozen stall pose, three shell passes
        }
    }
    if (pl.m_heroWarpTime > 0) {
        pl.m_onionKind = 3;
        pl.m_onionEmitUntil = cltime + 0.06;
    }
    if (cltime < pl.m_onionEmitUntil && cltime >= pl.m_onionNextSample) {
        StilettoOnionFX_Capture(pl, drawOrigin);
        // Never backfill a slow frame with identical overlapping snapshots.
        pl.m_onionNextSample = cltime + 0.03;
    }
    for (int i = 0; i < 6; i++) {
        entity ghost = pl.m_onionGhosts[i];
        if (!ghost) continue;
        float age = cltime - ghost.onionBorn;
        float lifetime = ghost.onionKind == 2 ? 0.3 : 0.22;
        if (age < 0 || age >= lifetime) continue;
        // The owner and first-person spectated target never obscure the camera.
        if (!visible) continue;
        float fade = 1 - age / lifetime;
        ghost.alpha = 0.38 * fade * fade;
        ghost.colormod = ghost.onionKind == 2 ? [0.72, 0.5, 1] : [0.25, 0.8, 1];
        ghost.fatness = ghost.onionFatness;
        ghost.forceshader = shaderforname("textures/vfx/stiletto/onion");
        addentity(ghost);
        if (ghost.onionKind == 2) {
            ghost.forceshader = shaderforname("textures/vfx/stiletto/onion_shell");
            for (int shell = 1; shell <= 3; shell++) {
                ghost.fatness = ghost.onionFatness + (float)shell * (1.5 + age * 12);
                ghost.alpha = 0.2 * fade * fade / (float)shell;
                addentity(ghost);
            }
        }
    }
}
#endif
