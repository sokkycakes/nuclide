/* Juliet's ball, on the cannon while charging and in flight. It is drawn fresh
 * into each scene as one object: a solid body whose edge is the ball's radius,
 * with an aura, arcs and a starburst that reach past it. No particles make up
 * the ball itself, so it can't lag behind the projectile. */
var float autocvar_cg_julietChargeViewSize = 5;
var float autocvar_cg_julietChargeWorldSize = 20;
vector julietChargeCenters[128];
float julietChargeSizes[128];
bool julietChargeViews[128];
float julietChargeSeeds[128];
float julietChargeFlying[128];
int julietChargeCount;
/* The edge in body.png sits at 0.8 of the picture. */
#define JULIET_BALL_EDGE		0.8f
/* Preview sizes are the old glow's half width; its visible ball was half that. */
#define JULIET_PREVIEW_RADIUS	0.55f
/* ncProjectile: radius to draw, looked up when the entityDef arrives. */
.float julietBallRadius;
.int julietBallDef;
.float julietChargeBoundsModel;
.vector julietChargeBoundsMin;
.vector julietChargeBoundsMax;

bool JulietChargeFX_Active(ncPlayer pl)
{
    return pl && pl.declclass == "hero_juliet" && pl.health > 0
        && pl.m_julietCharging && !pl.HasVFlags(VFL_FAKESPEC)
        && pl.GetRenderMode() != RM_DONTRENDER;
}

float JulietChargeFX_Size(float level, bool firstPerson)
{
    float maximum = firstPerson ? autocvar_cg_julietChargeViewSize
        : autocvar_cg_julietChargeWorldSize;
    // Apply to every first-person charge level, including saved custom sizes.
    if (firstPerson) maximum *= 1.3;
    return max(0, maximum) * (0.2 + 0.8 * bound(0, level, 1));
}

void JulietChargeFX_Queue(ncPlayer pl, entity model, vector drawOrigin, bool firstPerson, bool visible)
{
    if (!visible || !JulietChargeFX_Active(pl) || !model.modelindex
        || julietChargeCount >= 128) return;
    float tag = gettagindex(model, firstPerson ? "nozzle_SDK" : "HandR");
    if (tag <= 0) return;
    vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
    vector savedOrigin = model.origin;
    model.origin = drawOrigin;
    vector center = gettaginfo(model, tag);
    if (firstPerson) {
        // Source c_power.qc muzzle attachment, in nozzle bone coordinates.
        center += v_forward * 0.01 - v_right * 26.12 - v_up * 2.51;
    } else {
        // Extend the animated cannon arm beyond the right-hand socket.
        float arm = gettagindex(model, "ArmR");
        if (arm > 0) {
            vector elbow = gettaginfo(model, arm);
            center += normalize(center - elbow) * 18;
        }
    }
    float modelScale = model.scale == 0 ? 1 : model.scale;
    center = drawOrigin + (center - drawOrigin) * modelScale;
    /* gettaginfo omits FTE's Hexen2 scale pivot. RenderFXPass resets drawflags
     * to center scaling; at the shipped scale 1.5 the gun moves up but an
     * origin-scaled socket did not. Match R_RotateForEntity, not collision mins. */
    if (modelScale != 1 && (model.drawflags & 96) != 96) {
        if (model.julietChargeBoundsModel != model.modelindex) {
            entity boundsProbe = spawn();
            setmodel(boundsProbe, modelnameforindex(model.modelindex));
            model.julietChargeBoundsMin = boundsProbe.mins;
            model.julietChargeBoundsMax = boundsProbe.maxs;
            model.julietChargeBoundsModel = model.modelindex;
            remove(boundsProbe);
        }
        float pivotShift = 0;
        switch ((int)model.drawflags & 96) {
        case 0:
            pivotShift = (model.julietChargeBoundsMin[2] + model.julietChargeBoundsMax[2])
                * (1-modelScale) * 0.5;
            break;
        case 32: pivotShift = model.julietChargeBoundsMin[2] * (1-modelScale); break;
        case 64: pivotShift = -model.julietChargeBoundsMax[2]; break;
        }
        // Tag zero supplies the entity axes (including FTE mesh pitch/roll).
        gettaginfo(model, 0);
        center += v_up * pivotShift;
    }
    model.origin = savedOrigin;
    v_forward = savedForward; v_right = savedRight; v_up = savedUp;
    julietChargeCenters[julietChargeCount] = center;
    julietChargeSizes[julietChargeCount] = JulietChargeFX_Size(pl.m_julietChargeLevel, firstPerson);
    julietChargeViews[julietChargeCount] = firstPerson;
    julietChargeSeeds[julietChargeCount] = 0;
    julietChargeFlying[julietChargeCount] = false;
    julietChargeCount++;
}

/* A charged ball in flight. Its drawn edge is its hit radius against players
 * ("actor_hit_radius" in juliet_charge.def). */
void JulietChargeFX_QueueProjectile(ncProjectile pr)
{
    if (pr.julietBallDef != pr.entityDefID) {
        string defName = EntityDef_NameFromNetID(pr.entityDefID);
        pr.julietBallDef = pr.entityDefID;
        pr.julietBallRadius = (substring(defName, 0, 18) == "projectile_juliet_")
            ? stof(EntityDef_GetKeyValue(defName, "actor_hit_radius")) : 0;
    }
    if (pr.julietBallRadius <= 0 || julietChargeCount >= 128) return;
    julietChargeCenters[julietChargeCount] = pr.origin;
    julietChargeSizes[julietChargeCount] = pr.julietBallRadius / JULIET_PREVIEW_RADIUS;
    julietChargeViews[julietChargeCount] = false;
    julietChargeSeeds[julietChargeCount] = pr.entnum * 1.7;
    julietChargeFlying[julietChargeCount] = true;
    julietChargeCount++;
}

void JulietChargeFX_Quad(entity quad, string material, vector center, vector right, vector up, vector color, float opacity)
{
    /* Polygons cannot carry RF_DEPTHHACK. Use a scene entity so the orb and
     * gun share the SAME depth range, retaining real occlusion between them. */
    quad.origin = center;
    quad.colormod = color;
    quad.alpha = opacity;
    quad.forceshader = shaderforname(material);
    // iqmtool's OBJ importer maps the source YZ quad into the IQM XZ plane.
    v_forward = right;
    v_right = normalize(crossproduct(right, up));
    v_up = up;
    addentity(quad);
}

/* A square facing the viewer, turned by spin radians. Balls in flight pass no
 * quad entity and are polygons: Bulwark ignores RF_USEAXIS, which the cannon
 * preview's entities need for their size. */
void JulietChargeFX_Layer(entity quad, string material, vector center, vector right, vector up,
    float halfWidth, float spin, vector color, float opacity)
{
    vector r = (right*cos(spin) + up*sin(spin)) * halfWidth;
    vector u = (up*cos(spin) - right*sin(spin)) * halfWidth;
    if (quad) {
        JulietChargeFX_Quad(quad, material, center, r, u, color, opacity);
        return;
    }
    R_BeginPolygon(material, 0, 0);
    R_PolygonVertex(center - r - u, [0,1], color, opacity);
    R_PolygonVertex(center - r + u, [0,0], color, opacity);
    R_PolygonVertex(center + r + u, [1,0], color, opacity);
    R_PolygonVertex(center + r - u, [1,1], color, opacity);
    R_EndPolygon();
}

void JulietChargeFX_Render(void)
{
    if (!julietChargeCount) return;
    vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
    makevectors(getproperty(VF_ANGLES));
    vector eye = getproperty(VF_ORIGIN);
    vector right = v_right, up = v_up, toViewer = v_forward * -1;
    entity previewQuad = spawn();
    setmodel(previewQuad, "models/effects/juliet_charge_quad.iqm");
    previewQuad.effects = EF_NOSHADOW;
    for (int i = 0; i < julietChargeCount; i++) {
        vector center = julietChargeCenters[i];
        float radius = julietChargeSizes[i] * JULIET_PREVIEW_RADIUS;
        float opacity = 1;
        /* see through a ball that reaches the camera, so it can't blind you */
        if (julietChargeFlying[i])
            opacity = bound(0.15, vlen(center - eye) / radius - 0.8, 1);
        float t = cltime + julietChargeSeeds[i];
        /* translucent entities sort far to near, so nudge each layer forward */
        vector lift = toViewer * (radius * 0.01);
        /* the aura breathes; the body never changes size, it is the hitbox */
        float pulse = 1 + 0.08*sin(t*9) + 0.05*sin(t*23);
        /* arcs and starburst hold a pose for a moment, then jump */
        float arcStep = floor(t*14);
        float burstStep = floor(t*20);
        float arcTurn = arcStep*2.4, burstTurn = burstStep*1.9;
        float flicker = 0.75 + 0.25*sin(burstStep*2.7);
        string arcA = sprintf("juliet_orb/arcs%d", 1 + (arcStep % 3));
        string arcB = sprintf("juliet_orb/arcs%d", 1 + ((arcStep + 1) % 3));

        entity quad = julietChargeFlying[i] ? __NULL__ : previewQuad;
        previewQuad.renderflags = RF_USEAXIS;
        if (julietChargeViews[i]) previewQuad.renderflags |= RF_DEPTHHACK | RF_FIRSTPERSON;
        JulietChargeFX_Layer(quad, "juliet_orb/aura", center, right, up,
            radius*1.75*pulse, t*0.6, [0.1,0.45,1], 0.8*opacity);
        JulietChargeFX_Layer(quad, "juliet_orb/body", center + lift, right, up,
            radius/JULIET_BALL_EDGE, t*-2.2, [1,1,1], 0.94*opacity);
        JulietChargeFX_Layer(quad, arcA, center + lift*2, right, up,
            radius*1.4, arcTurn, [0.45,0.95,1], 0.9*opacity);
        JulietChargeFX_Layer(quad, arcB, center + lift*3, right, up,
            radius*0.95, arcTurn*-1.3, [0.75,0.95,1], 0.8*opacity);
        JulietChargeFX_Layer(quad, "juliet_orb/burst", center + lift*4, right, up,
            radius*(0.85 + 0.35*flicker), burstTurn, [0.85,0.97,1], (0.55 + 0.45*flicker)*opacity);
    }
    remove(previewQuad);
    v_forward = savedForward; v_right = savedRight; v_up = savedUp;
    julietChargeCount = 0;
}

__wrap void clearscene(void) { julietChargeCount = 0; prior(); }
__wrap void renderscene(void) { JulietChargeFX_Render(); prior(); }
