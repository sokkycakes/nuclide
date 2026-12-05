/* Boss eye lights: animated HD-00 anchors and the recovered Dirge cubic ribbon.
 * Eye centers measured on face000_face in hunter bind space, relative to HD-00.
 * Fixed 30Hz history spans 7/30 seconds; glints use the Dirge atlas at fullbright.
 */
.entity archEyeLeft;
.entity archEyeRight;
entity abePlayers[128];
int abeCount;

bool ArchBossEyes_Active(ncPlayer pl)
{
    return pl.declclass == "hero_archstiletto_boss" && pl.health > 0
        && pl.modelindex && !pl.HasVFlags(VFL_FAKESPEC)
        && pl.GetRenderMode() != RM_DONTRENDER;
}

void ArchBossEyes_Clear(ncPlayer pl)
{
    if (pl.archEyeLeft) remove(pl.archEyeLeft);
    if (pl.archEyeRight) remove(pl.archEyeRight);
    pl.archEyeLeft = pl.archEyeRight = __NULL__;
}

DirgeAxeHistory ArchBossEyes_History(DirgeAxeHistory fx, ncPlayer pl, vector a, vector b)
{
    if (fx && (fx.modelId != pl.modelindex || cltime < fx.lastDraw
        || cltime-fx.lastDraw > 0.5 || vlen(pl.origin-fx.previousOrigin)>128)) {
        remove(fx);
        fx=__NULL__;
    }
    if (!fx) {
        fx=spawn(DirgeAxeHistory);
        fx.classname="arch_eye_history";
        fx.modelId=pl.modelindex;
        fx.tick=floor(cltime*30);
        fx.previousA=a; fx.previousB=b;
        fx.lastDraw=cltime;
        for (int i=0; i<8; i++) { fx.a[i]=a; fx.b[i]=b; }
    }
    if (cltime != fx.lastDraw) {
        while (fx.tick < floor(cltime*30)) {
            float t=bound(0,((fx.tick+1)/30-fx.lastDraw)/max(0.0001,cltime-fx.lastDraw),1);
            DirgeAxeTrail_Step(fx,vectorLerp(fx.previousA,a,t),vectorLerp(fx.previousB,b,t));
            // Eyes leave a clean light ribbon, without the blade's drifting sparks.
            fx.velocity[0]=[0,0,0];
        }
        fx.lastDraw=cltime;
    }
    fx.previousA=a; fx.previousB=b;
    fx.previousOrigin=pl.origin;
    return fx;
}

void ArchBossEyes_Queue(ncPlayer pl, vector drawOrigin, bool visible)
{
    if (!ArchBossEyes_Active(pl)) { ArchBossEyes_Clear(pl); return; }
    // First-person players/spectators must not see their own eye sprites.
    if (!visible) return;
    float head=gettagindex(pl,"HD-00");
    if (head <= 0) { ArchBossEyes_Clear(pl); return; }
    vector savedForward=v_forward, savedRight=v_right, savedUp=v_up;
    vector savedOrigin=pl.origin;
    pl.origin=drawOrigin;
    vector center=gettaginfo(pl,head);
    // FTE gettaginfo omits entity scale. Scale the complete socket offset
    // about the draw origin; QC right is negative local bone Y.
    float modelScale=pl.scale == 0 ? 1 : pl.scale;
    vector eyeL=drawOrigin+(center-drawOrigin+v_forward*1.65-v_right*2.95+v_up*4.98)*modelScale;
    vector eyeR=drawOrigin+(center-drawOrigin-v_forward*1.65-v_right*2.95+v_up*4.98)*modelScale;
    vector width=-v_right*(1.44*modelScale);
    pl.origin=savedOrigin;
    v_forward=savedForward; v_right=savedRight; v_up=savedUp;
    pl.archEyeLeft=ArchBossEyes_History((DirgeAxeHistory)pl.archEyeLeft,pl,eyeL-width,eyeL+width);
    pl.archEyeRight=ArchBossEyes_History((DirgeAxeHistory)pl.archEyeRight,pl,eyeR-width,eyeR+width);
    for (int i=0; i<abeCount; i++) if (abePlayers[i]==pl) return;
    if (abeCount < 128) abePlayers[abeCount++]=pl;
}

void ArchBossEyes_DrawEye(DirgeAxeHistory fx, vector right, vector up)
{
    vector a=fx.a[0], b=fx.b[0];
    fx.a[0]=fx.previousA; fx.b[0]=fx.previousB;
    DirgeAxeTrail_DrawTinted(fx,0,false,[160,0,0],[64,0,0]);
    fx.a[0]=a; fx.b[0]=b;
    vector center=(fx.previousA+fx.previousB)*0.5;
    // Hold the original bright glint state: compact core, cross and soft halo.
    // The shader is additive/unlit but depth-tested, so walls and the head occlude it.
    DirgeSparkle_DrawTinted(center,right*0.02,up*0.02,2,[2,0,0]);
}

void ArchBossEyes_Render(void)
{
    if (!abeCount) return;
    vector savedForward=v_forward, savedRight=v_right, savedUp=v_up;
    makevectors(getproperty(VF_ANGLES));
    vector right=v_right, up=v_up;
    v_forward=savedForward; v_right=savedRight; v_up=savedUp;
    for (int i=0; i<abeCount; i++) {
        ncPlayer pl=(ncPlayer)abePlayers[i];
        if (!pl || wasfreed(pl) || !ArchBossEyes_Active(pl)) continue;
        if (pl.archEyeLeft) ArchBossEyes_DrawEye((DirgeAxeHistory)pl.archEyeLeft,right,up);
        if (pl.archEyeRight) ArchBossEyes_DrawEye((DirgeAxeHistory)pl.archEyeRight,right,up);
    }
    abeCount=0;
}

__wrap void clearscene(void) { abeCount=0; prior(); }
__wrap void renderscene(void) { ArchBossEyes_Render(); prior(); }
