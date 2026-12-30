/* Senko SP blade arc (8c0c5a8c) and seven-row afterimage (8c098a1c).
 * Original COMMON atlas, colors, UVs and Hermite midpoint sampler retained.
 * Hero placement/strike timing are Nuclide adapters; see research/senko/weapon-trails. */
var float autocvar_cg_senkoWeaponTrail_style = 1;
.entity senkoWeaponTrail;

class SenkoWeaponHistory {
public:
    vector points[63]; // seven 60-Hz rows, nine blade points each
    vector previousOrigin, previousAngles;
    float previousElapsed, lastDraw;
    int tick, count;
};

void SenkoWeaponTrail_Clear(ncPlayer pl)
{
    if (pl.senkoWeaponTrail) remove(pl.senkoWeaponTrail);
    pl.senkoWeaponTrail = __NULL__;
}

float SenkoWeaponTrail_AttackElapsed(ncPlayer pl, string attack)
{
    if (pl.m_heroMeleeHolster>0)
        return stof(EntityDef_GetKeyValue(attack,"fireRate"))-pl.m_heroMeleeHolster;
    // Vagrant keeps the knife visible. Its auxiliary melee sets the player's
    // replicated weapon clip/time instead of the gun-holster timer.
    string viewModel=EntityDef_GetKeyValue(attack,"model_view");
    if (!STRING_SET(viewModel) || !pl.m_activeWeapon || wasfreed(pl.m_activeWeapon)
        || !pl.m_activeWeapon._isWeapon
        || pl.m_activeWeapon.declclass!=pl.GetDefString("weapon")) return -1;
    float model=getmodelindex(viewModel);
    string clips=strcat(EntityDef_GetKeyValue(attack,"act_fire"),",",
        EntityDef_GetKeyValue(attack,"act_backstab"));
    int count=tokenizebyseparator(clips,",");
    for (int i=0;i<count;i++) {
        float clip=frameforname(model,argv(i));
        if (clip>=0 && pl.m_weaponAnimSequence==clip) return pl.WeaponAnimTime();
    }
    return -1;
}

// 8c0c5a8c: angle grows from 0 to 0x5555; divide it into eight segments.
vector SenkoWeaponTrail_Blade(float phase, int point, bool inner)
{
    int sweep = (int)(bound(0,phase,1) * 21845);
    float angle = (float)((inner ? 3640i : 4914i) + point * (sweep / 8i)) * (M_PI*2/65536);
    float radius = inner ? 2.200000047683716 : 3;
    return [cos(angle)*radius-0.9397220015525818, 0,
        sin(angle)*radius-2.5+0.3419399857521057];
}

vector SenkoWeaponTrail_World(vector point, vector eye, vector angles, float units, float reach, float phase)
{
    vector savedForward=v_forward, savedRight=v_right, savedUp=v_up;
    // Use the engine basis directly, including a zero-angle first submission.
    // Drop view roll: the blade plane must stay level with the aim.
    makevectors([angles[0],angles[1],0]);
    vector forward=v_forward, right=v_right, up=v_up;
    v_forward=savedForward;v_right=savedRight;v_up=savedUp;
    // Senko transforms the blade through an animated arm matrix. Extension
    // alone leaves the base fixed and cannot generate a full weapon trail.
    // Hero adapter: keep the source's X/Z blade plane flat in the aim plane
    // (X across, Z forward) and sweep the whole blade horizontally around
    // the player, right to left. Rolling the plane instead made the ribbon
    // twist through the swing.
    float sweep=(-35+70*bound(0,phase,1))*M_PI/180;
    vector across=right*cos(sweep)+forward*sin(sweep);
    vector ahead=forward*cos(sweep)-right*sin(sweep);
    // Cancel the twin blade's hand offset for one centered hero swing.
    vector local=ahead*(reach-(3-2.5+0.3419399857521057)*units)
        +across*(0.9397220015525818*units)
        +(across*point[0]+ahead*point[2])*units;
    // A level blade is edge-on to its own player's eye. Sixteen units down is
    // still inside the 18-unit half-height hull and shows its surface.
    return eye-up*16+local;
}

// 8c06f130: half-way Hermite with one-sided endpoint derivatives.
vector SenkoWeaponTrail_Midpoint(vector a, vector b, vector before, vector after,
    bool first, bool last)
{
    vector d0=first ? b-a : (b-before)*0.5;
    vector d1=last ? b-a : (after-a)*0.5;
    return (a+b)*0.5+(d0-d1)*0.125;
}

vector swtSmooth[117], swtMesh[117];
vector swtOuter[9], swtInner[9];
void SenkoWeaponTrail_Vertex(vector p, int row, int column)
{
    float t=(float)column/8;
    vector rgb=vectorLerp([255,255,255],[64,128,255],t);
    rgb=[floor(rgb[0]),floor(rgb[1]),floor(rgb[2])]/255;
    float alpha=floor(200+(160-200)*t)/255;
    float u=row%2i ? 0.8509804010391235 : 0.84375;
    R_PolygonVertex(p,[u,0.1640625+(0.0078125-0.1640625)*t],rgb,alpha);
}

void SenkoWeaponTrail_DrawHistory(SenkoWeaponHistory fx)
{
    if (fx.count<2) return;
    int rows=fx.count*2i-1i;
    for (int row=0;row<rows;row++) {
        int knot=row/2i;
        for (int column=0;column<9;column++) {
            vector p=fx.points[knot*9i+column];
            if (row%2i) {
                p=SenkoWeaponTrail_Midpoint(p,fx.points[(knot+1i)*9i+column],
                    fx.points[max(0i,knot-1i)*9i+column],
                    fx.points[min(fx.count-1i,knot+2i)*9i+column],
                    knot==0, knot==fx.count-2i);
            }
            swtSmooth[row*9i+column]=p;
            // 8c098a1c collapses the arc progressively into its first point.
            if (!column) swtMesh[row*9i]=p;
            else swtMesh[row*9i+column]=swtMesh[row*9i+column-1i]
                +(p-swtSmooth[row*9i+column-1i])*(1-(float)row/(rows-1i));
        }
    }
    for (int column=1;column<9;column++) for (int row=0;row<rows-1i;row++) {
        R_BeginPolygon("textures/vfx/senko_weapon/trail",0,0);
        SenkoWeaponTrail_Vertex(swtMesh[row*9i+column],row,column);
        SenkoWeaponTrail_Vertex(swtMesh[(row+1i)*9i+column],row+1i,column);
        SenkoWeaponTrail_Vertex(swtMesh[(row+1i)*9i+column-1i],row+1i,column-1i);
        SenkoWeaponTrail_Vertex(swtMesh[row*9i+column-1i],row,column-1i);
        R_EndPolygon();
    }
}

void SenkoWeaponTrail_DrawBlade(vector eye, vector angles, float units, float reach, float phase)
{
    for (int i=0;i<9;i++) {
        swtOuter[i]=SenkoWeaponTrail_World(SenkoWeaponTrail_Blade(min(1,phase*5),i,false),eye,angles,units,reach,phase);
        swtInner[i]=SenkoWeaponTrail_World(SenkoWeaponTrail_Blade(min(1,phase*5),i,true),eye,angles,units,reach,phase);
    }
    for (int i=0;i<8;i++) {
        float u=0.84375+(float)i*0.00048828125;
        R_BeginPolygon("textures/vfx/senko_weapon/trail",0,0);
        R_PolygonVertex(swtInner[i],[u,0.1640625],'1 1 1',1);
        R_PolygonVertex(swtInner[i+1],[u+0.00048828125,0.1640625],'1 1 1',1);
        R_PolygonVertex(swtOuter[i+1],[u+0.00048828125,0.03125],[64,128,255]/255,1);
        R_PolygonVertex(swtOuter[i],[u,0.03125],[64,128,255]/255,1);
        R_EndPolygon();
    }
}

void SenkoWeaponTrail_Update(ncPlayer pl, vector drawOrigin, string attack)
{
    float elapsed=SenkoWeaponTrail_AttackElapsed(pl,attack);
    float start=max(0,stof(EntityDef_GetKeyValue(attack,"melee_hit_delay"))-0.12);
    float end=start+0.24;
    if (!autocvar_cg_axeTrail || pl.health<=0 || elapsed<0
        || elapsed<start || elapsed>end+7.0/60
        || pl.HasVFlags(VFL_INCAPACITATED) || pl.HasVFlags(VFL_FAKESPEC)
        || pl.GetRenderMode()==RM_DONTRENDER || HeroActions_IsGuardActive(pl)) {
        SenkoWeaponTrail_Clear(pl);
        return;
    }
    vector eye=pl.GetEyePos()+drawOrigin-pl.origin;
    SenkoWeaponHistory fx=(SenkoWeaponHistory)pl.senkoWeaponTrail;
    if (fx && (elapsed<fx.previousElapsed-0.001 || cltime<fx.lastDraw
        || cltime-fx.lastDraw>0.5 || vlen(drawOrigin-fx.previousOrigin)>128)) {
        SenkoWeaponTrail_Clear(pl);
        fx=__NULL__;
    }
    // Late visibility must not fabricate an already-finished strike.
    if (!fx && elapsed>end) return;
    float reach=stof(EntityDef_GetKeyValue(attack,"melee_range"));
    vector halfSize=(stov(EntityDef_GetKeyValue(attack,"melee_bounds_maxs"))
        -stov(EntityDef_GetKeyValue(attack,"melee_bounds_mins")))*0.5;
    float units=min(reach/8,halfSize[1]/2.7);
    if (!fx) {
        fx=spawn(SenkoWeaponHistory);
        fx.classname="senko_weapon_history";
        pl.senkoWeaponTrail=fx;
        fx.tick=(int)floor(elapsed*60)-1i;
        fx.previousElapsed=elapsed;
        fx.previousOrigin=drawOrigin;
        fx.previousAngles=pl.v_angle;
    }
    if (cltime!=fx.lastDraw || !fx.count) {
        while (fx.tick<(int)floor(elapsed*60)) {
            fx.tick++;
            float sample=(float)fx.tick/60;
            if (sample<start) continue;
            if (sample>end) { fx.count=max(0i,fx.count-1i); continue; }
            float fraction=bound(0,(sample-fx.previousElapsed)/max(0.0001,elapsed-fx.previousElapsed),1);
            vector sampleEye=eye+vectorLerp(fx.previousOrigin,drawOrigin,fraction)-drawOrigin;
            vector sampleAngles=fx.previousAngles+angleDifference(pl.v_angle,fx.previousAngles)*fraction;
            for (int row=6;row>0;row--) for (int column=0;column<9;column++)
                fx.points[row*9i+column]=fx.points[(row-1i)*9i+column];
            for (int column=0;column<9;column++)
                fx.points[column]=SenkoWeaponTrail_World(SenkoWeaponTrail_Blade(
                    min(1,5*(sample-start)/(end-start)),8i-column,false),sampleEye,sampleAngles,units,reach,
                    (sample-start)/(end-start));
            fx.count=min(7i,fx.count+1i);
        }
        fx.previousOrigin=drawOrigin;
        fx.previousAngles=pl.v_angle;
        fx.previousElapsed=elapsed;
        fx.lastDraw=cltime;
    }
    SenkoWeaponTrail_DrawHistory(fx);
    if (elapsed<=end) SenkoWeaponTrail_DrawBlade(eye,pl.v_angle,units,reach,(elapsed-start)/(end-start));
}
