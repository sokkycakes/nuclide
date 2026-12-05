/* r0001.fed VIN_HIT_01/02. See docs/dirge-melee-impacts-fte.md for
 * source provenance and the explicit light/spark/subtractive-blend adapters. */
#include "dirge_melee_data.qc"
var float autocvar_cg_meleeImpact = 1;
var float autocvar_cg_meleeImpact_scale = 1.8;
var float autocvar_cg_meleeImpact_tickRate = 30;
var float autocvar_cg_meleeImpact_debug = 0;
.float meleeImpactStart;
.float meleeImpactRate;
.float meleeImpactVariant;
.float meleeImpactScale;
.vector meleeImpactX;
.vector meleeImpactY;
.vector meleeImpactZ;

#include "senko_melee_impact.qc"

void MeleeImpact_Precache(void) {
    SenkoMelee_Precache();
    for (int i=0;i<167;i++) shaderforname(sprintf("textures/dirge_melee/batch_%i",i));
    shaderforname("textures/dirge_melee/spark");
}
void MeleeImpact_Spark(vector head, vector tail, vector headColor, float headAlpha,
    vector tailColor, float tailAlpha, float width)
{
    vector side=crossproduct(head-tail,getproperty(VF_ORIGIN)-head);
    if (vlen(side)<0.0001) return;
    side=normalize(side)*width;
    R_BeginPolygon("textures/dirge_melee/spark",0,0);
    R_PolygonVertex(head-side,'0 0 0',headColor*headAlpha,1);
    R_PolygonVertex(head+side,'1 0 0',headColor*headAlpha,1);
    R_PolygonVertex(tail+side,'1 1 0',tailColor*tailAlpha,1);
    R_PolygonVertex(tail-side,'0 1 0',tailColor*tailAlpha,1);
    R_EndPolygon();
}
#include "dirge_melee_procedural.qc"
void MeleeImpact_Destroy(void) { remove(self); }
float MeleeImpact_Draw(void)
{
    float tick=(cltime-self.meleeImpactStart)*self.meleeImpactRate;
    if (tick<0 || tick>=70 || !autocvar_cg_meleeImpact) return PREDRAW_NEXT;
    vector oldForward=v_forward,oldRight=v_right,oldUp=v_up;
    makevectors(getproperty(VF_ANGLES));
    vector x=v_right*self.meleeImpactScale;
    // Dirge screen-space sprite Y is downward; keep a proper basis.
    vector y=-v_up*self.meleeImpactScale;
    vector z=v_forward*self.meleeImpactScale;
    v_forward=oldForward;v_right=oldRight;v_up=oldUp;
    DirgeMelee_Draw(self.meleeImpactVariant,tick,self.origin,
        self.meleeImpactX,self.meleeImpactY,self.meleeImpactZ,x,y,z);
    MeleeImpact_Procedural(self.meleeImpactVariant,tick,self.origin,
        self.meleeImpactX,self.meleeImpactY,self.meleeImpactZ,self.meleeImpactScale);
    return PREDRAW_NEXT;
}
void MeleeImpact_Spawn(vector contact, vector direction, float variant)
{
    if (!autocvar_cg_meleeImpact) return;
    if (autocvar_cg_meleeImpact_style == 1) {
        SenkoMelee_Spawn(contact,direction,variant);
        return;
    }
    entity cursor=world,oldest=world;
    int count=0;
    while ((cursor=find(cursor,::classname,"dirge_melee_impact"))) {
        count++;
        if (!oldest || cursor.meleeImpactStart<oldest.meleeImpactStart) oldest=cursor;
    }
    if (count>=32 && oldest) remove(oldest);
    if (vlen(direction)<0.001) direction='1 0 0';
    vector z=normalize(direction);
    vector up=fabs(z[2])>0.99?'0 1 0':'0 0 1';
    vector x=normalize(crossproduct(up,z));
    vector y=normalize(crossproduct(z,x));
    entity fx=spawn();
    fx.classname="dirge_melee_impact";
    fx.meleeImpactStart=cltime;
    fx.meleeImpactRate=bound(1,autocvar_cg_meleeImpact_tickRate,120);
    fx.meleeImpactScale=bound(0.05,autocvar_cg_meleeImpact_scale,4);
    fx.meleeImpactVariant=bound(0,floor(variant),1);
    fx.meleeImpactX=x*fx.meleeImpactScale;
    fx.meleeImpactY=y*fx.meleeImpactScale;
    fx.meleeImpactZ=z*fx.meleeImpactScale;
    fx.predraw=MeleeImpact_Draw;
    fx.drawmask=MASK_ENGINE;
    fx.solid=SOLID_NOT;
    fx.think=MeleeImpact_Destroy;
    fx.nextthink=time+70/fx.meleeImpactRate;
    setsize(fx,'-72 -72 -72'*fx.meleeImpactScale,'72 72 72'*fx.meleeImpactScale);
    setorigin(fx,contact);
    if (autocvar_cg_meleeImpact_debug)
        print(sprintf("MELEE_IMPACT: variant=%g contact=%v direction=%v\n",variant,contact,direction));
}
void MeleeImpact_Parse(void)
{
    vector contact,direction;
    contact[0]=readcoord();contact[1]=readcoord();contact[2]=readcoord();
    direction[0]=readfloat();direction[1]=readfloat();direction[2]=readfloat();
    float variant=readbyte();
    MeleeImpact_Spawn(contact,direction,variant);
}
