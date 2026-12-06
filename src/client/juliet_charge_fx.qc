/* Scene-local charge previews: no persistent particles or prediction-side spawns. */
var float autocvar_cg_julietChargeViewSize = 5;
var float autocvar_cg_julietChargeWorldSize = 20;
vector julietChargeCenters[128];
float julietChargeSizes[128];
bool julietChargeViews[128];
int julietChargeCount;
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

void JulietChargeFX_Render(void)
{
    if (!julietChargeCount) return;
    vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
    makevectors(getproperty(VF_ANGLES));
    vector right = v_right, up = v_up;
    entity quad = spawn();
    setmodel(quad, "models/effects/juliet_charge_quad.iqm");
    quad.effects = EF_NOSHADOW;
    for (int i = 0; i < julietChargeCount; i++) {
        vector center = julietChargeCenters[i];
        float size = julietChargeSizes[i];
        quad.renderflags = RF_USEAXIS;
        if (julietChargeViews[i]) quad.renderflags |= RF_DEPTHHACK | RF_FIRSTPERSON;
        string glow = julietChargeViews[i] ? "juliet_charge/view_glow" : "juliet_charge/world_glow";
        string ring = julietChargeViews[i] ? "juliet_charge/view_ring" : "juliet_charge/world_ring";
        JulietChargeFX_Quad(quad, glow, center, right*size*1.7, up*size*1.7, [0.04,0.25,1], 0.35);
        JulietChargeFX_Quad(quad, glow, center, right*size, up*size, [0.55,0.88,1], 0.9);
        float spin = cltime*2;
        vector ringRight = (right*cos(spin)+up*sin(spin))*size*1.1;
        vector ringUp = (up*cos(spin)-right*sin(spin))*size*1.1;
        JulietChargeFX_Quad(quad, ring, center, ringRight, ringUp, [0.12,0.75,1], 0.35);
    }
    remove(quad);
    v_forward = savedForward; v_right = savedRight; v_up = savedUp;
    julietChargeCount = 0;
}

__wrap void clearscene(void) { julietChargeCount = 0; prior(); }
__wrap void renderscene(void) { JulietChargeFX_Render(); prior(); }




