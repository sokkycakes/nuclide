/* Paige / Bookworm Plot Armor visual port. Guard gameplay stays authoritative
 * in HeroActions; the replicated m_heroGuardState drives every client's view.
 * The ring shows guard state; one orbiting shield represents each guard HP.
 */
#ifdef CLIENT
var float autocvar_cg_guardFX = 1;
var float autocvar_cg_guardFX_debug = 0;
// Thin red silhouette identifies the boss independently of guard cosmetics.
var float autocvar_cg_archBossOutline = 1;

void
HeroGuardFX_UpdateState(ncPlayer pl, vector drawOrigin)
{
    bool active = HeroActions_IsGuardActive(pl);
    if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC) || !autocvar_cg_guardFX) {
        pl.m_guardFXActive = false;
        pl.m_guardFXEnd = 0;
        return;
    }
    if (active != pl.m_guardFXActive) {
        if (active) {
            pl.m_guardFXStart = cltime;
            pl.m_guardFXEnd = 0;
        } else {
            pl.m_guardFXEnd = cltime + 0.25;
        }
        pl.m_guardFXActive = active;
        if (autocvar_cg_guardFX_debug)
            print(sprintf("GUARD_FX: ent=%g active=%g origin=%v mins=%v maxs=%v guard=%g hp=%g\n", pl.entnum, (float)active, drawOrigin, pl.mins, pl.maxs, (float)pl.m_heroGuardState, (float)pl.m_heroGuardHP));
    }
}

// RenderFXPass resets drawflags. Apply this AFTER that pass, so FTE scales
// around the same entity origin as the animated eye sockets, not model bounds.
void ArchBoss_ApplyRenderScale(ncPlayer pl)
{
    if (pl.declclass == "hero_archstiletto_boss")
        pl.drawflags = (pl.drawflags & ~96) | 96;
}

// Boss silhouette reuses the depth-tested shell shader, without guard tint.
// The animated pose, scale, first-person visibility and render state are kept.
void ArchBoss_DrawOutline(ncPlayer pl)
{
    if (!autocvar_cg_archBossOutline || pl.declclass != "hero_archstiletto_boss" || !pl.modelindex
        || pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)) return;
    float savedShader = pl.forceshader;
    float savedFatness = pl.fatness;
    float savedAlpha = pl.alpha;
    float savedEffects = pl.effects;
    vector savedColor = pl.colormod;
    pl.forceshader = g_guardOutlineShader;
    pl.fatness = savedFatness + 0.6;
    pl.alpha = 0.95;
    pl.colormod = [1.0, 0.0, 0.0];
    pl.effects = (pl.effects & ~EF_ADDITIVE) | EF_NOSHADOW;
    addentity(pl);
    pl.forceshader = savedShader;
    pl.fatness = savedFatness;
    pl.alpha = savedAlpha;
    pl.effects = savedEffects;
    pl.colormod = savedColor;
}

// A depth-tested additive wash lights the existing body without replacing
// its texture. Full charge pulses locally, so no extra network events accrue.
float
ArchLungeFX_Opacity(ncPlayer pl, float now)
{
    if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC) || pl.HasVFlags(VFL_INCAPACITATED)) return 0;
    if (ArchCharge_ShowsArmor(pl)) return 0.24 + 0.06 * sin(now * (2 * MATH_PI * 2));
    if (!pl.m_stilettoLungeCharging) return 0;
    if (pl.declclass != "hero_archstiletto" && pl.declclass != "hero_archstiletto_boss") return 0;
    float charge = bound(0, pl.m_stilettoLungeCharge / STILETTO_LUNGE_CHARGE_TIME, 1);
    if (charge >= 1) return 0.35 + 0.03 * sin(now * (2 * MATH_PI * 1.5));
    return 0.06 + charge * 0.32;
}

void
ArchLungeFX_DrawModel(ncPlayer pl)
{
    float opacity = ArchLungeFX_Opacity(pl, cltime);
    if (opacity <= 0 || !pl.modelindex) return;
    float savedShader = pl.forceshader;
    float savedAlpha = pl.alpha;
    float savedEffects = pl.effects;
    vector savedColor = pl.colormod;
    pl.forceshader = g_lungeTintShader;
    pl.alpha = opacity * (savedAlpha == 0 ? 1 : savedAlpha);
    pl.colormod = [0.88, 0.94, 1];
    // Armor is gold; the grab being ready turns it red for everyone to see.
    if (ArchCharge_ShowsArmor(pl))
        pl.colormod = (pl.m_archMove == ARCHMOVE_CHARGE && ArchCharge_GrabReady(pl)) ? [1, 0.25, 0.2] : [1, 0.72, 0.25];
    pl.effects = (pl.effects & ~EF_ADDITIVE) | EF_NOSHADOW;
    addentity(pl);
    pl.forceshader = savedShader;
    pl.alpha = savedAlpha;
    pl.effects = savedEffects;
    pl.colormod = savedColor;
}

// Juliet Quick Reload: a short blue additive flash over the lunge wash shader.
#define JULIET_RELOAD_FLASH_TIME 0.3
float
JulietReloadFX_Opacity(ncPlayer pl, float now)
{
    // First sight (new to PVS, reconnect) adopts the count without flashing.
    if (!pl.m_julietReloadSeenValid) {
        pl.m_julietReloadSeenSequence = pl.m_julietReloadSequence;
        pl.m_julietReloadSeenValid = true;
        return 0;
    }
    // High-water mark survives prediction rollback and repeated view draws.
    if (pl.m_julietReloadSequence > pl.m_julietReloadSeenSequence) {
        pl.m_julietReloadSeenSequence = pl.m_julietReloadSequence;
        pl.m_julietReloadFlashStart = now;
    }
    if (pl.m_julietReloadFlashStart <= 0 || pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC))
        return 0;
    float t = (now - pl.m_julietReloadFlashStart) / JULIET_RELOAD_FLASH_TIME;
    if (t < 0 || t >= 1) return 0;
    return 0.65 * (1 - t) * (1 - t);
}

void
JulietReloadFX_DrawModel(ncPlayer pl, entity target)
{
    float opacity = JulietReloadFX_Opacity(pl, cltime);
    if (opacity <= 0 || !target || !target.modelindex) return;
    float savedShader = target.forceshader;
    float savedAlpha = target.alpha;
    float savedEffects = target.effects;
    vector savedColor = target.colormod;
    target.forceshader = g_lungeTintShader;
    target.alpha = opacity * (savedAlpha == 0 ? 1 : savedAlpha);
    target.colormod = [0.55, 0.88, 1];
    target.effects = (target.effects & ~EF_ADDITIVE) | EF_NOSHADOW;
    addentity(target);
    target.forceshader = savedShader;
    target.alpha = savedAlpha;
    target.effects = savedEffects;
    target.colormod = savedColor;
}

// Shared highlight passes for the animated player and first-person weapons.
// Preserve the target pose, first-person depth flags, and every changed field.
void
HeroGuardFX_DrawModel(ncPlayer pl, entity target)
{
    HeroGuardFX_UpdateState(pl, pl.origin);
    if (!target || !target.modelindex) return;
    bool frozen = pl.HasVFlags(VFL_INCAPACITATED);
    if (!frozen && autocvar_cg_guardFX_style == 1) return;
    if ((!frozen && (!autocvar_cg_guardFX || pl.health <= 0)) || pl.HasVFlags(VFL_FAKESPEC))
        return;
    bool active = frozen || HeroActions_IsGuardActive(pl);
    if (!active && cltime >= pl.m_guardFXEnd) return;
    float opacity = frozen ? 1 : (active ? bound(0, (cltime-pl.m_guardFXStart)/0.12, 1) : bound(0, (pl.m_guardFXEnd-cltime)/0.25, 1));
    if (opacity <= 0) return;

    float savedShader = target.forceshader;
    float savedFatness = target.fatness;
    float savedAlpha = target.alpha;
    float savedEffects = target.effects;
    vector savedColor = target.colormod;
    float visibility = savedAlpha == 0 ? 1 : savedAlpha;
    // Empty guard halves both highlight passes without changing the body or ring.
    if (!frozen && pl.m_heroGuardHP <= 0) opacity *= 0.5;
    target.effects = (target.effects & ~EF_ADDITIVE) | EF_NOSHADOW;

    // The expanded back faces draw only around the visible silhouette.
    target.forceshader = g_guardOutlineShader;
    // Viewmodels sit close to the camera; use a finer shell for a similar edge.
    target.fatness = savedFatness + ((target.renderflags & RF_FIRSTPERSON) ? 0.2 : 1.5);
    // Frozen bodies reuse the depth-tested guard silhouette, at twice its width.
    if (frozen) target.fatness = savedFatness + ((target.renderflags & RF_FIRSTPERSON) ? 0.4 : 3.0);
    // Empty guard uses 30% HSV saturation, preserving hue and value (1.0).
    target.colormod = pl.m_heroGuardHP > 0 ? [0.12, 1.0, 0.28] : [0.7, 1.0, 0.754545];
    if (frozen) target.colormod = [0.9, 0.95, 1.0];
    target.alpha = opacity * visibility * 0.9;
    addentity(target);

    // A faint additive wash preserves the original skin's texture and shading.
    target.forceshader = g_guardTintShader;
    target.fatness = savedFatness;
    target.colormod = pl.m_heroGuardHP > 0 ? [0.08, 1.0, 0.22] : [0.7, 1.0, 0.745652];
    if (frozen) target.colormod = [0.72, 0.76, 0.8];
    target.alpha = opacity * visibility * 0.3;
    addentity(target);

    target.forceshader = savedShader;
    target.fatness = savedFatness;
    target.alpha = savedAlpha;
    target.effects = savedEffects;
    target.colormod = savedColor;
}

void
HeroGuardFX_DrawRing(vector center, float innerRadius, float outerRadius, vector color, float opacity)
{
    // A depth-tested, two-sided band follows the feet, including in midair.
    // Explicit world polygons do not depend on a scratch entity's BSP bounds.
    for (int i = 0; i < 64; i++) {
        float a = (float)i * (2 * MATH_PI / 64);
        float b = (float)(i + 1) * (2 * MATH_PI / 64);
        vector dirA = [cos(a), sin(a), 0];
        vector dirB = [cos(b), sin(b), 0];
        R_BeginPolygon("textures/vfx/paige_plot_armor/guard_ring", 0, 0);
        R_PolygonVertex(center + dirA * innerRadius, [0,0], color, opacity);
        R_PolygonVertex(center + dirA * outerRadius, [0,1], color, opacity);
        R_PolygonVertex(center + dirB * outerRadius, [1,1], color, opacity);
        R_PolygonVertex(center + dirB * innerRadius, [1,0], color, opacity);
        R_EndPolygon();
    }
}

void
HeroGuardFX_Draw(ncPlayer pl, vector drawOrigin)
{
    // Rescue range is gameplay information, independent of cosmetic guard FX.
    // The server publishes zero when thawing is unavailable (e.g. sudden death).
    if (pl.HasVFlags(VFL_INCAPACITATED) && !pl.HasVFlags(VFL_FAKESPEC)) {
        SenkoGuardFX_Reset(pl);
        float radius = serverinfo.GetFloat("ft_thawRadius");
        if (radius > 0)
            HeroGuardFX_DrawRing(drawOrigin + [0,0,pl.mins[2]+2],
                max(0, radius - 4), radius, [0.9, 0.95, 1.0], 0.8);
        return;
    }
    bool active = HeroActions_IsGuardActive(pl);
    HeroGuardFX_UpdateState(pl, drawOrigin);
    if (autocvar_cg_guardFX_style == 1) {
        if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC) || !autocvar_cg_guardFX) {
            SenkoGuardFX_Reset(pl);
            return;
        }
        SenkoGuardFX_Draw(pl, drawOrigin, active);
        return;
    }
    SenkoGuardFX_Reset(pl);
    if (pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC) || !autocvar_cg_guardFX) return;
    if (!active && cltime >= pl.m_guardFXEnd) return;
    float opacity = active ? bound(0, (cltime-pl.m_guardFXStart)/0.12, 1) : bound(0, (pl.m_guardFXEnd-cltime)/0.25, 1);
    // FTE treats entity alpha zero as its default opaque value.
    if (opacity <= 0) return;
    HeroGuardFX_DrawRing(drawOrigin + [0,0,pl.mins[2]+2], 35, 38, [0.2, 1.0, 0.35], opacity * 0.85);
    int shieldCount = (int)bound(0, pl.m_heroGuardHP, pl.m_heroGuardHPMax);
    if (shieldCount != pl.m_guardFXShieldCount) {
        pl.m_guardFXShieldCount = shieldCount;
        if (autocvar_cg_guardFX_debug)
            print(sprintf("GUARD_FX_SHIELDS: ent=%g guard=%g shields=%i\n",
                pl.entnum, (float)active, shieldCount));
    }
    // Depletion removes every shield immediately, while the state ring remains.
    if (shieldCount <= 0) return;
    if (!pl.m_guardFXModel) {
        pl.m_guardFXModel = spawn();
        setmodel(pl.m_guardFXModel, "models/vfx/paige_plot_armor.iqm");
        pl.m_guardFXModel.drawmask = 0;
        pl.m_guardFXModel.solid = SOLID_NOT;
    }
    entity shield = pl.m_guardFXModel;
    shield.frame = 0;
    shield.scale = 0.7;
    shield.alpha = opacity * 0.8;
    shield.colormod = [0.635294,1.0,0.45098];
    shield.effects = EF_FULLBRIGHT | EF_NOSHADOW;
    shield.renderflags = 0;
    shield.entnum = 0;
    // Keep evenly spaced slots based on capacity, so losing HP removes a
    // shield without snapping the survivors to new angles.
    // Nuclide's standing eye height is 64: anchor 14 below the current eyes
    // so this also follows crouching and centered-origin player models.
    vector center = drawOrigin + [0,0,pl.view_ofs[2]-14];
    for (int i = 0; i < shieldCount; i++) {
        float angle = time*45 + (float)i*(360 / (float)pl.m_heroGuardHPMax);
        float rad = angle * (MATH_PI/180);
        // Relink the owned effect for BSP visibility. Assigning origin alone
        // leaves its cached bounds/leaves at world zero and hides it on ai.
        setorigin(shield, center + [cos(rad)*30, sin(rad)*30, 0]);
        shield.angles = [0,angle,0];
        addentity(shield);
    }
    // Native replacement for the unavailable glow07 texture. Short lived
    // emissions avoid long trails and advance only once across extra views.
    if (active && cltime >= pl.m_guardFXNextGlow) {
        pointparticles(particleeffectnum("paige_plot_armor.body"), center-[0,0,12], [0,0,0], 1);
        pl.m_guardFXNextGlow = cltime + 0.06;
    }
}
#endif
