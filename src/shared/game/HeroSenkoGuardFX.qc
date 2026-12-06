/* Senko no Ronde SP (GDL-0038) barrier, recovered from SH-4 code.
 * Geometry: 8c09c1f8; update: 8c09be54; draw: 8c09bf24.
 * Original atlas is preserved byte-for-byte. See senko_guard/README.txt.
 */
#ifdef CLIENT
// 1 = recovered Senko barrier; 0 = retained Paige guard.
var float autocvar_cg_guardFX_style = 1;
.float senkoGuardSeen;
.float senkoGuardTick;
.float senkoGuardScale;
.float senkoGuardAlpha;

void SenkoGuardFX_Reset(entity pl)
{
    pl.senkoGuardSeen = 0;
    pl.senkoGuardScale = 0;
    pl.senkoGuardAlpha = 0;
}

void SenkoGuardFX_UpdateState(entity pl, bool active, float now)
{
    float tick = floor(now * 60);
    if (!pl.senkoGuardSeen || tick < pl.senkoGuardTick) {
        SenkoGuardFX_Reset(pl);
        pl.senkoGuardSeen = 1;
        pl.senkoGuardTick = tick - 1;
    }
    // Original update runs once per 60 Hz game tick, also when hidden.
    // Repeated scene/view submissions must not advance the animation.
    float steps = bound(0, tick - pl.senkoGuardTick, 16);
    float direction = active ? 1 : -1;
    pl.senkoGuardScale = bound(0, pl.senkoGuardScale + direction * steps / 16, 1);
    pl.senkoGuardAlpha = bound(0, pl.senkoGuardAlpha + direction * steps * 16, 255);
    pl.senkoGuardTick = tick;
}

vector SenkoGuardFX_Point(vector center, vector forward, vector side,
    vector up, float radius, float latitude, float azimuth)
{
    // Original hemisphere is +X: radius * (cos(theta), sin(theta)*sin(phi),
    // sin(theta)*cos(phi)). Eight latitude bands and eight radial segments.
    return center + forward * (radius * cos(latitude))
        + side * (radius * sin(latitude) * sin(azimuth))
        + up * (radius * sin(latitude) * cos(azimuth));
}

vector SenkoGuardFX_Color(float poleWeight)
{
    // Original P1 edge 0x4080ff interpolated toward white, truncated per byte.
    return [floor(64 + 191 * poleWeight), floor(128 + 127 * poleWeight), 255] / 255;
}

void SenkoGuardFX_DrawPlayer(ncPlayer pl, vector drawOrigin)
{
    entity state = pl;
    if (state.senkoGuardAlpha <= 0 || state.senkoGuardScale <= 0) return;
    float smoothTick = cltime * 60;
    float scroll = smoothTick - floor(smoothTick / 19) * 19;
    // Keep the barrier orientation locked (no spin) so the 8-sided dome never
    // strobes between orientations.
    float spin = 0;
    float yaw = pl.v_angle[1] * (MATH_PI / 180);
    vector forward = [cos(yaw), sin(yaw), 0];
    vector side = [-sin(yaw), cos(yaw), 0];
    vector up = [0,0,1];
    vector center = drawOrigin + [0,0,pl.view_ofs[2]-14];
    // Original radius 5, mapped at 8 Nuclide units per Senko unit.
    float radius = 40 * state.senkoGuardScale;
    // FTE's VF_VIEWENTITY is write-only. Use the current seat and final eye
    // position, which also distinguish chase/free cameras from eye views.
    ncPlayer viewer = __NULL__;
    if (pSeat) viewer = (ncPlayer)pSeat->m_ePlayer;
    bool firstPerson = false;
    if (viewer == pl && g_view) firstPerson = !g_view.m_bDrawLocalPlayer;
    // This also covers the first-person inset while the main view is chasing.
    if (!firstPerson && viewer && Client_IsSpectator(viewer)) {
        ncSpectator spec = (ncSpectator)viewer;
        firstPerson = spec.m_spectatingEntity == pl.entnum;
    }
    firstPerson = firstPerson && vlen(getproperty(VF_ORIGIN) - (drawOrigin + pl.view_ofs)) < 24;
    if (firstPerson) {
        vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
        makevectors(getproperty(VF_ANGLES));
        forward = v_forward;
        side = -v_right;
        up = v_up;
        // Keep the dome by the left hand and below the reticle, including zoom,
        // pitch/roll and wide viewports. World geometry/animation stays intact.
        // AFOV is resolved lazily by FTE; VF_FOV can still be zero here.
        // Unproject uses the resolved frustum, including zoom and FOV mode.
        vector viewMin = getproperty(VF_MIN), viewSize = getproperty(VF_SIZE);
        vector corner = unproject([viewMin[0] + viewSize[0], viewMin[1] + viewSize[1], 0.5])
            - getproperty(VF_ORIGIN);
        float depth = max(0.001, corner * forward);
        float halfWidth = 26 * fabs(corner * side) / depth;
        float halfHeight = 26 * fabs(corner * up) / depth;
        center = getproperty(VF_ORIGIN) + forward * 26
            + side * (halfWidth * 0.7) - up * (halfHeight * 0.85);
        radius = min(halfWidth * 0.48, halfHeight * 0.65) * state.senkoGuardScale;
        v_forward = savedForward; v_right = savedRight; v_up = savedUp;
    }
    float visibility = pl.m_heroGuardHP <= 0 ? 0.5 : 1;
    vector uv0 = [215.0/256, (42-scroll)/128];
    vector uv1 = [215.0/256, (60-scroll)/128];
    for (int band = 0; band < 8; band++) {
        float a = (float)band * (MATH_PI / 16);
        float b = (float)(band + 1) * (MATH_PI / 16);
        float weight0 = (8.0-band)/8;
        float weight1 = (7.0-band)/8;
        vector color0 = SenkoGuardFX_Color(weight0);
        vector color1 = SenkoGuardFX_Color(weight1);
        float alpha0 = floor(state.senkoGuardAlpha * weight0) / 255 * visibility;
        float alpha1 = floor(state.senkoGuardAlpha * weight1) / 255 * visibility;
        for (int segment = 0; segment < 8; segment++) {
            float p = (float)segment * (MATH_PI / 4) - spin;
            float q = (float)(segment + 1) * (MATH_PI / 4) - spin;
            vector v0 = SenkoGuardFX_Point(center, forward, side, up, radius, a, p);
            vector v1 = SenkoGuardFX_Point(center, forward, side, up, radius, b, p);
            vector v2 = SenkoGuardFX_Point(center, forward, side, up, radius, a, q);
            vector v3 = SenkoGuardFX_Point(center, forward, side, up, radius, b, q);
            // Preserve the original triangle-strip diagonal and UV seam per band.
            R_BeginPolygon("textures/vfx/senko_guard/barrier", 0, 0);
            R_PolygonVertex(v0, uv0, color0, alpha0);
            R_PolygonVertex(v1, uv1, color1, alpha1);
            R_PolygonVertex(v2, uv0, color0, alpha0);
            R_EndPolygon();
            R_BeginPolygon("textures/vfx/senko_guard/barrier", 0, 0);
            R_PolygonVertex(v2, uv0, color0, alpha0);
            R_PolygonVertex(v1, uv1, color1, alpha1);
            R_PolygonVertex(v3, uv1, color1, alpha1);
            R_EndPolygon();
        }
    }
}
// Player predraw runs before SetupView. Queue this scene until camera properties
// are final, as the other camera-dependent player effects do.
entity senkoGuardPlayers[128];
vector senkoGuardOrigins[128];
int senkoGuardCount;
void SenkoGuardFX_Draw(ncPlayer pl, vector drawOrigin, bool active)
{
    SenkoGuardFX_UpdateState(pl, active, cltime);
    if (pl.senkoGuardAlpha <= 0 || pl.senkoGuardScale <= 0) return;
    for (int i=0; i<senkoGuardCount; i++) if (senkoGuardPlayers[i] == pl) return;
    if (senkoGuardCount >= 128) return;
    senkoGuardPlayers[senkoGuardCount] = pl;
    senkoGuardOrigins[senkoGuardCount] = drawOrigin;
    senkoGuardCount++;
}
void SenkoGuardFX_Render(void)
{
    for (int i=0; i<senkoGuardCount; i++) {
        ncPlayer pl = (ncPlayer)senkoGuardPlayers[i];
        if (!pl || wasfreed(pl)) continue;
        SenkoGuardFX_DrawPlayer(pl, senkoGuardOrigins[i]);
    }
    senkoGuardCount = 0;
}
__wrap void clearscene(void) { senkoGuardCount = 0; prior(); }
__wrap void renderscene(void) { SenkoGuardFX_Render(); prior(); }
#endif
