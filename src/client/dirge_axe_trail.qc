/* Dirge r0001.fed def27 unit0: op106 history + op105 cubic ribbon.
 * Source material, gradient, eight knots, three subdivisions and fade retained.
 * Nuclide adapter: Arch's blade sockets, strike window, 30 effect ticks/sec.
 * See research/dirge/weapon-trails/README.md for evidence and adaptation limits. */
var float autocvar_cg_axeTrail = 1;
var float autocvar_cg_axeTrail_debug = 0;
.entity dirgeAxeWorld;
.entity dirgeAxeView;

class DirgeAxeHistory {
public:
    vector a[8];
    vector b[8];
    vector velocity[8];
    vector previousA, previousB, previousOrigin;
    vector noise, noiseTarget;
    float lastDraw, previousElapsed, modelId, tick, seed;
};

string View_MeleeAttackDef(ncPlayer pl);

#include "senko_weapon_trail.qc"

void DirgeAxeTrail_Clear(ncPlayer pl)
{
    SenkoWeaponTrail_Clear(pl);
    if (pl.dirgeAxeWorld) remove(pl.dirgeAxeWorld);
    if (pl.dirgeAxeView) remove(pl.dirgeAxeView);
    pl.dirgeAxeWorld = pl.dirgeAxeView = __NULL__;
}

/* 002a6dc8: solve d[i-1]+4*d[i]+d[i+1]=3*(p[i+1]-p[i-1]),
 * d[0]=d[7]=0, then Hermite cubics. NOT a Catmull-Rom approximation. */
vector datKnots[8], datDerivative[8], datSmooth[22];
float datUpper[8];
void DirgeAxeTrail_Spline(void)
{
    datDerivative[0] = datDerivative[7] = [0,0,0];
    datUpper[0] = 0;
    for (int i=1; i<7; i++) {
        float divisor = 4-datUpper[i-1];
        datUpper[i] = 1/divisor;
        datDerivative[i] = (3*(datKnots[i+1]-datKnots[i-1])-datDerivative[i-1])/divisor;
    }
    for (int i=6; i>0; i--)
        datDerivative[i] -= datUpper[i]*datDerivative[i+1];
    for (int i=0; i<7; i++) {
        vector a = 2*(datKnots[i]-datKnots[i+1])+datDerivative[i]+datDerivative[i+1];
        vector b = 3*(datKnots[i+1]-datKnots[i])-2*datDerivative[i]-datDerivative[i+1];
        for (int j=0; j<3; j++) {
            float t = (float)j/3;
            datSmooth[i*3+j] = ((a*t+b)*t+datDerivative[i])*t+datKnots[i];
        }
    }
    datSmooth[21] = datKnots[7];
}

float DirgeAxeTrail_Alpha(float ticks)
{
    if (ticks < 0 || ticks >= 19) return 0;
    float t = max(0,ticks-7);
    return bound(0,128-17.919254303*t+0.630222023*t*t,128);
}

vector datEdgeA[22], datEdgeB[22];
vector datColor[22];
float datAlpha[22], datV[22];
void DirgeAxeTrail_Vertex(vector p, int i, float u)
{
    R_PolygonVertex(p, [u,datV[i]], datColor[i], datAlpha[i]);
}

void DirgeAxeTrail_DrawTinted(DirgeAxeHistory fx, float ticks, bool firstPerson, vector startColor, vector endColor)
{
    float alpha = DirgeAxeTrail_Alpha(ticks);
    if (!alpha) return;
    for (int i=0; i<8; i++) datKnots[i]=fx.a[i];
    DirgeAxeTrail_Spline();
    for (int i=0; i<22; i++) datEdgeA[i]=datSmooth[i];
    for (int i=0; i<8; i++) datKnots[i]=fx.b[i];
    DirgeAxeTrail_Spline();
    for (int i=0; i<22; i++) {
        datEdgeB[i]=datSmooth[i];
        // Adjacent triangles share these attributes. Evaluate each knot once.
        float t=(float)i/21;
        vector rgb=vectorLerp(startColor,endColor,t);
        datColor[i]=[floor(rgb[0]),floor(rgb[1]),floor(rgb[2])]/255;
        datAlpha[i]=floor(alpha*(1-t))/255;
        datV[i]=(1-(float)i/22)/64;
    }
    string material = firstPerson ? "textures/dirge/axe_trail_view" : "textures/dirge/axe_trail";
    for (int i=0; i<21; i++) {
        // FTE triangulates a polygon as a fan. Starting at B[i] preserves
        // the original B[i]--A[i+1] diagonal and winding with one quad.
        R_BeginPolygon(material,0,0);
        DirgeAxeTrail_Vertex(datEdgeB[i],i,0.5);
        DirgeAxeTrail_Vertex(datEdgeB[i+1],i+1,0.5);
        DirgeAxeTrail_Vertex(datEdgeA[i+1],i+1,0);
        DirgeAxeTrail_Vertex(datEdgeA[i],i,0);
        R_EndPolygon();
    }
}

void DirgeAxeTrail_Draw(DirgeAxeHistory fx, float ticks, bool firstPerson)
{
    DirgeAxeTrail_DrawTinted(fx,ticks,firstPerson,[128,64,40],[64,12,128]);
}

float DirgeAxeTrail_Random(int seed)
{
    int value=(seed^61i)^(seed>>16i);
    value+=value<<3i;
    value^=value>>4i;
    value*=0x27d4eb2di;
    value^=value>>15i;
    return (float)(value&65535i)/65536;
}

void DirgeAxeTrail_Step(DirgeAxeHistory fx, vector a, vector b)
{
    for (int i=7; i>0; i--) {
        fx.a[i] = fx.a[i-1]+fx.velocity[i-1];
        fx.b[i] = fx.b[i-1]+fx.velocity[i-1];
        fx.velocity[i] = fx.velocity[i-1];
    }
    fx.a[0]=a; fx.b[0]=b;
    // Op106: target noise every ten ticks, approach factors .1/0/.15,
    // amplitude .2 and shared world-down drift .2. Target-engine seed differs.
    if ((int)fx.tick % 10 == 0) {
        int key=(int)fx.seed*997i+(int)fx.tick*3i;
        fx.noiseTarget=[DirgeAxeTrail_Random(key),DirgeAxeTrail_Random(key+1),DirgeAxeTrail_Random(key+2)]*0.4-[0.2,0.2,0.2];
    }
    fx.noise[0] += (fx.noiseTarget[0]-fx.noise[0])*0.1;
    fx.noise[2] += (fx.noiseTarget[2]-fx.noise[2])*0.15;
    // Source endpoints span five units. Scale residual drift with blade span.
    vector x=normalize(b-a), y=normalize(crossproduct(x,[0,0,1]));
    vector z=crossproduct(y,x);
    fx.velocity[0]=(x*fx.noise[0]+z*fx.noise[2]+[0,0,-0.2])*(vlen(b-a)/5);
    fx.tick++;
}

int datGeneration;
/* Socketless ALT melee: a virtual blade sweeps through the forward trace
 * envelope. This is a reach cue, not an additional damaging socket sweep.
 * Use the predicted/networked holster timer: Vagrant has no slash gesture. */
void DirgeAxeTrail_ForwardSweep(ncPlayer pl, vector drawOrigin, string attack)
{
    float rate = stof(EntityDef_GetKeyValue(attack,"fireRate"));
    float elapsed = rate-pl.m_heroMeleeHolster;
    float hit = stof(EntityDef_GetKeyValue(attack,"melee_hit_delay"));
    float start = max(0,hit-0.12);
    float duration = 0.24;
    if (!autocvar_cg_axeTrail || pl.health <= 0 || pl.m_heroMeleeHolster <= 0
        || elapsed < start || elapsed > start+duration+0.14
        || pl.HasVFlags(VFL_INCAPACITATED) || pl.HasVFlags(VFL_FAKESPEC)
        || pl.GetRenderMode() == RM_DONTRENDER || HeroActions_IsGuardActive(pl)) {
        DirgeAxeTrail_Clear(pl);
        return;
    }
    DirgeAxeHistory fx = (DirgeAxeHistory)pl.dirgeAxeWorld;
    if (!fx) {
        fx=spawn(DirgeAxeHistory);
        fx.classname="melee_forward_trail";
        pl.dirgeAxeWorld=fx;
    }
    float reach = stof(EntityDef_GetKeyValue(attack,"melee_range"));
    vector mins = stov(EntityDef_GetKeyValue(attack,"melee_bounds_mins"));
    vector maxs = stov(EntityDef_GetKeyValue(attack,"melee_bounds_maxs"));
    vector forward = anglesToForward(pl.v_angle);
    vector right = anglesToRight(pl.v_angle);
    vector up = anglesToUp(pl.v_angle);
    /* The collision hull is world-axis-aligned. Project its half extents
     * onto the swing's lateral axis, including Vagrant's wider Y extent. */
    vector halfSize = (maxs-mins)*0.5;
    float width = fabs(right[0])*halfSize[0]+fabs(right[1])*halfSize[1]+fabs(right[2])*halfSize[2];
    // Put the ribbon below the eye within the hull's vertical extent; a
    // radial ribbon rooted exactly at the eye is edge-on in first person.
    vector eye = pl.GetEyePos()+drawOrigin-pl.origin-up*(halfSize[2]*0.5);
    for (int i=0; i<8; i++) {
        float t=bound(0,(elapsed-start-(float)i*0.02)/duration,1);
        float side=1-2*t;
        vector tip=forward*(reach*(0.8+0.2*sin(t*M_PI)))
            +right*(width*side)+up*(halfSize[2]*side*0.5);
        fx.a[i]=eye+tip*0.25;
        fx.b[i]=eye+tip;
    }
    // World-depth material in both views: the cue must not shine through walls.
    float fadeTicks=7+12*bound(0,(elapsed-start-duration)/0.14,1);
    DirgeAxeTrail_Draw(fx,fadeTicks,false);
}

void DirgeAxeTrail_Update(ncPlayer pl, entity model, vector drawOrigin, bool firstPerson, bool visible)
{
    string heroAttack = pl.GetDefString("hero_melee_weapon");
    if (stof(EntityDef_GetKeyValue(heroAttack,"melee_forward_trail"))) {
        // Draw once from the player path, including the local first-person swing.
        if (!firstPerson) {
            if (autocvar_cg_senkoWeaponTrail_style==1
                && stof(EntityDef_GetKeyValue(heroAttack,"senko_weapon_trail"))) {
                if (pl.dirgeAxeWorld || pl.dirgeAxeView) DirgeAxeTrail_Clear(pl);
                SenkoWeaponTrail_Update(pl,drawOrigin,heroAttack);
            } else {
                SenkoWeaponTrail_Clear(pl);
                DirgeAxeTrail_ForwardSweep(pl,drawOrigin,heroAttack);
            }
        }
        return;
    }
    DirgeAxeHistory fx = (DirgeAxeHistory)(firstPerson ? pl.dirgeAxeView : pl.dirgeAxeWorld);
    string attack = View_MeleeAttackDef(pl);
    bool enabled = autocvar_cg_axeTrail && pl.m_activeWeapon
        && pl.m_activeWeapon.GetDefBool("dirge_weapon_trail")
        && STRING_SET(attack)
        && (attack == pl.m_activeWeapon.declclass || attack == ArchCharge_PlayingAttack(pl))
        && !pl.HasVFlags(VFL_INCAPACITATED) && !pl.HasVFlags(VFL_FAKESPEC)
        && pl.GetRenderMode() != RM_DONTRENDER;
    float start = stof(EntityDef_GetKeyValue(attack,"melee_hit_delay"));
    float end = stof(EntityDef_GetKeyValue(attack,"melee_active_end"));
    // Def-space attack clock: Boss Installs run it faster than real time.
    float elapsed = pl.anim_top_time * ArchInstall_AttackSpeed(pl);
    float ticks = (elapsed-start)*30;
    if (!enabled) {
        // The viewmodel path can be skipped entirely on death/holster/freeze.
        // The world-player update still runs and retires both owned histories.
        DirgeAxeTrail_Clear(pl);
        return;
    }
    if (ticks < 0 || ticks >= 19 || (fx &&
        (fx.modelId != model.modelindex || elapsed < fx.previousElapsed-0.05
        || cltime < fx.lastDraw || cltime-fx.lastDraw > 0.5
        || vlen(drawOrigin-fx.previousOrigin)>128))) {
        if (fx) remove(fx);
        if (firstPerson) pl.dirgeAxeView=__NULL__; else pl.dirgeAxeWorld=__NULL__;
        return;
    }
    // Do not fabricate a trail on first seeing a player after the strike.
    if (!fx && elapsed > end) return;
    vector oldForward=v_forward, oldRight=v_right, oldUp=v_up;
    vector oldOrigin=model.origin;
    model.origin=drawOrigin;
    vector a,b;
    bool valid=true;
    if (firstPerson) {
        float bone=gettagindex(model,"Axe_Root");
        valid=bone>0;
        vector grip=gettaginfo(model,bone);
        // Measured from v_skullaxe.mdl's Axe_Root-local blade geometry.
        a=grip+v_forward*19+v_up*-7;
        b=grip+v_forward*26+v_up*6;
    } else {
        float tagA=gettagindex(model,"axe_head_a"), tagB=gettagindex(model,"axe_head_b");
        valid=tagA>0 && tagB>0;
        a=gettaginfo(model,tagA); b=gettaginfo(model,tagB);
    }
    model.origin=oldOrigin;
    v_forward=oldForward; v_right=oldRight; v_up=oldUp;
    if (!valid) return;
    if (!fx) {
        fx=spawn(DirgeAxeHistory);
        fx.classname="dirge_axe_history";
        fx.modelId=model.modelindex;
        fx.tick=floor(ticks);
        fx.seed=++datGeneration;
        fx.previousElapsed=elapsed;
        fx.previousA=a; fx.previousB=b;
        for (int i=0; i<8; i++) {
            fx.a[i]=a; fx.b[i]=b;
            fx.velocity[i]=[0,0,-0.2]*(vlen(b-a)/5);
        }
        if (firstPerson) pl.dirgeAxeView=fx; else pl.dirgeAxeWorld=fx;
        if (autocvar_cg_axeTrail_debug)
            print(sprintf("AXE_TRAIL: ent=%g view=%i start=%g blade=%g\n",pl.entnum,(int)firstPerson,elapsed,vlen(b-a)));
    }
    if (cltime != fx.lastDraw) {
        // Stop emission at the same end as damage; keep draining/fading history.
        if (elapsed > end) { a=fx.previousA; b=fx.previousB; }
        while (fx.tick < floor(ticks)) {
            float sampleTime=start+(fx.tick+1)/30;
            float fraction=bound(0,(sampleTime-fx.previousElapsed)/max(0.0001,elapsed-fx.previousElapsed),1);
            DirgeAxeTrail_Step(fx,vectorLerp(fx.previousA,a,fraction),vectorLerp(fx.previousB,b,fraction));
        }
        // Keep the newest edge glued to the rendered blade between fixed ticks.
        // Only presentation changes; historical knots advance at 30Hz above.
        fx.previousA=a; fx.previousB=b;
        fx.previousElapsed=max(fx.previousElapsed,elapsed);
        fx.lastDraw=cltime;
        fx.previousOrigin=drawOrigin;
    }
    if (visible) {
        vector savedA=fx.a[0],savedB=fx.b[0];
        if (elapsed <= end) { fx.a[0]=a;fx.b[0]=b; }
        DirgeAxeTrail_Draw(fx,ticks,firstPerson);
        fx.a[0]=savedA;fx.b[0]=savedB;
    }
}
