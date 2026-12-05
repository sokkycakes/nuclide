/* Original Dirge section-4 glint; Blizzard r0002.fez definition 14/15 reuse it.
 * Source emitter: 0.3 births/tick, 10 slots, 32-tick life, RGBA 128/128/160/128.
 * Freeze Tag adapts the volume to the player hull and sustains emission. */
#include "dirge_sparkle_data.qc"
var float autocvar_cg_frozenGlints = 1;
var float autocvar_cg_frozenGlints_scale = 1;
var float autocvar_cg_frozenGlints_tickRate = 30;
var float autocvar_cg_frozenGlints_debug = 0;
entity fgPlayers[128];
vector fgOrigins[128];
int fgCount;
int fgGeneration;

bool FrozenGlints_Active(ncPlayer pl)
{
    // Frozen bodies have health zero. The replicated state, not health, owns FX.
    return autocvar_cg_frozenGlints && serverinfo.GetString("mode") == "freezetag"
        && pl.HasVFlags(VFL_INCAPACITATED) && !pl.HasVFlags(VFL_FAKESPEC);
}

void FrozenGlints_Queue(ncPlayer pl, vector drawOrigin)
{
    bool active = FrozenGlints_Active(pl);
    if (active != pl.m_frozenGlintsActive) {
        pl.m_frozenGlintsActive = active;
        pl.m_frozenGlintsStart = cltime;
        pl.m_frozenGlintsRate = bound(1, autocvar_cg_frozenGlints_tickRate, 120);
        if (active) pl.m_frozenGlintsSeed = ++fgGeneration;
        if (autocvar_cg_frozenGlints_debug)
            print(sprintf("FROZEN_GLINTS: ent=%g active=%i\n", pl.entnum, (int)active));
    }
    if (!active) return;
    for (int i=0; i<fgCount; i++) if (fgPlayers[i] == pl) return;
    if (fgCount >= 128) return;
    fgPlayers[fgCount] = pl;
    fgOrigins[fgCount] = drawOrigin;
    fgCount++;
}

float FrozenGlints_Random(int seed)
{
    // Integer mixing avoids float/sine quantization and never advances the
    // gameplay random stream. Every birth and every freeze get fresh positions.
    int value = (seed ^ 61i) ^ (seed >> 16i);
    value += value << 3i;
    value ^= value >> 4i;
    value *= 0x27d4eb2di;
    value ^= value >> 15i;
    return (float)(value & 65535i)/65536;
}

vector FrozenGlints_Offset(ncPlayer pl, int ordinal)
{
    int seed = pl.m_frozenGlintsSeed*7919i + (int)pl.entnum*97i + ordinal*7i;
    float angle = FrozenGlints_Random(seed)*2*MATH_PI;
    float radius = 1+FrozenGlints_Random(seed+1)*0.7;
    float radiusX = bound(24,max(fabs(pl.mins[0]),fabs(pl.maxs[0]))+10,40);
    float radiusY = bound(24,max(fabs(pl.mins[1]),fabs(pl.maxs[1]))+10,40);
    float bottom = pl.mins[2]+3;
    float height = max(32,pl.maxs[2]-pl.mins[2]+8);
    // Use the space around the body, so births do not disappear inside its mesh.
    return [cos(angle)*radiusX*radius, sin(angle)*radiusY*radius,
        bottom+FrozenGlints_Random(seed+2)*height];
}

void FrozenGlints_DrawPlayer(ncPlayer pl, vector drawOrigin, vector right, vector up)
{
    float ticks = max(0, (cltime-pl.m_frozenGlintsStart)*pl.m_frozenGlintsRate);
    int newest = (int)floor(ticks*0.3);
    // Raw sprite coordinates are much larger than world units; 1/160 is the
    // recovered sprite geometry conversion, with a 1.5x readability scale.
    float scale = bound(0.1, autocvar_cg_frozenGlints_scale, 4)*0.009375;
    for (int i=0; i<10; i++) {
        int ordinal = newest-i;
        if (ordinal < 0) continue;
        float age = ticks-(float)ordinal/0.3;
        if (age < 0 || age >= 32) continue;
        int seed = pl.m_frozenGlintsSeed*7919i + (int)pl.entnum*97i + ordinal*7i;
        vector offset = FrozenGlints_Offset(pl,ordinal);
        // A quiet downward drift keeps the long halo close to the ice body.
        offset[2] -= age*0.2;
        float variation = 0.8+FrozenGlints_Random(seed+3)*0.4;
        DirgeSparkle_DrawTinted(drawOrigin+offset, right*scale*variation,
            up*scale*variation, age, '1 1 1.25');
    }
}

void FrozenGlints_Render(void)
{
    if (!fgCount) return;
    // Predraw happens before the camera is final. Defer billboards until this
    // view renders, so chase cameras, split views and mirrors get correct axes.
    vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
    makevectors(getproperty(VF_ANGLES));
    vector right = v_right, up = v_up;
    v_forward = savedForward; v_right = savedRight; v_up = savedUp;
    for (int i=0; i<fgCount; i++) {
        ncPlayer pl = (ncPlayer)fgPlayers[i];
        if (!pl || wasfreed(pl) || !FrozenGlints_Active(pl)) continue;
        FrozenGlints_DrawPlayer(pl, fgOrigins[i], right, up);
    }
    fgCount = 0;
}

// Each scene owns a fresh visibility queue. Repeated views never emit twice
// or advance the animation: playback is calculated only from source age.
__wrap void clearscene(void) { fgCount = 0; prior(); }
__wrap void renderscene(void) { FrozenGlints_Render(); prior(); }
