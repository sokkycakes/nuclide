/* Senko SP: 8c09b3e8 main-melee hit, 8c09b790 sub-melee hit.
 * See textures/vfx/senko_melee/README.txt for source evidence/adapters. */
var float autocvar_cg_meleeImpact_style = 1;
var float autocvar_cg_senkoMelee_scale = 8;

class SenkoMeleeEffect {
public:
    float born, units, variant, roll;
    int seed, particleCount;
    vector basisX, basisY, basisZ;
    vector direction[20], spin[20];
    vector cornerA[20], cornerB[20], cornerC[20], cornerD[20];
    float speed[20], life[20], delay[20], drag[20];
    float rayAngle[7], shardSpeed[7], shardWidth[7], shardHeight[7], shardGrowth[7];
};

int SenkoMelee_Next(SenkoMeleeEffect fx) {
    fx.seed = fx.seed * 1664525i + 1013904223i;
    return fx.seed;
}
float SenkoMelee_Random(SenkoMeleeEffect fx) {
    return (float)(SenkoMelee_Next(fx)&8388607i)/8388608;
}
float SenkoMelee_Signed(SenkoMeleeEffect fx) { return SenkoMelee_Random(fx)*2-1; }
float SenkoMelee_Angle(float a) { return (float)((int)a&65535i)*(M_PI*2/65536); }

// Ninja row-vector rotations: Rz(a) followed by Ry(b).
vector SenkoMelee_Initial(vector p, float a, float b) {
    float ca=cos(a),sa=sin(a),cb=cos(b),sb=sin(b);
    vector q=[p[0]*ca-p[1]*sa,p[0]*sa+p[1]*ca,p[2]];
    return [q[0]*cb+q[2]*sb,q[1],-q[0]*sb+q[2]*cb];
}
// njRotateXYZ applies Y, X, Z; these fragments have zero Z spin.
vector SenkoMelee_Spin(vector p, vector rate, float tick) {
    float a=SenkoMelee_Angle(rate[0]*tick),b=SenkoMelee_Angle(rate[1]*tick);
    vector q=[p[0]*cos(b)+p[2]*sin(b),p[1],-p[0]*sin(b)+p[2]*cos(b)];
    return [q[0],q[1]*cos(a)-q[2]*sin(a),q[1]*sin(a)+q[2]*cos(a)];
}
vector SenkoMelee_World(SenkoMeleeEffect fx, vector p) {
    return fx.origin+(fx.basisX*p[0]+fx.basisY*p[1]+fx.basisZ*p[2])*fx.units;
}
void SenkoMelee_Emit(SenkoMeleeEffect fx, int first, int count, vector dir,
    float spread, float size, float sizeSpread, float slowAfter, float deceleration)
{
    for (int i=first;i<first+count;i++) {
        float a=SenkoMelee_Angle((int)(spread*SenkoMelee_Signed(fx)));
        float b=SenkoMelee_Angle((int)(spread*SenkoMelee_Signed(fx)));
        fx.direction[i]=SenkoMelee_Initial(dir,a,b);
        fx.speed[i]=0.3+0.25*SenkoMelee_Signed(fx);
        fx.life[i]=(int)(20+20*SenkoMelee_Signed(fx));
        fx.delay[i]=(int)(fx.life[i]*slowAfter);
        fx.drag[i]=fx.speed[i]*deceleration;
        // Keep the source RNG order (Y spin first, then X).
        float r0=SenkoMelee_Signed(fx),r1=SenkoMelee_Signed(fx);
        float sy=(int)(0.3*r1*5461+0.25*r0);
        r0=SenkoMelee_Signed(fx);r1=SenkoMelee_Signed(fx);
        fx.spin[i]=[(int)(0.3*r1*5461+0.25*r0),sy,0];
        vector x=SenkoMelee_Initial('1 0 0',a,b);
        vector z=SenkoMelee_Initial('0 0 1',a,b);
        fx.cornerA[i]=(z-x)*(size+sizeSpread*SenkoMelee_Signed(fx));
        fx.cornerB[i]=(z+x)*(size+sizeSpread*SenkoMelee_Signed(fx));
        fx.cornerC[i]=(-x-z)*(size+sizeSpread*SenkoMelee_Signed(fx));
        fx.cornerD[i]=(x-z)*(size+sizeSpread*SenkoMelee_Signed(fx));
    }
}
void SenkoMelee_Precache(void) {
    shaderforname("textures/vfx/senko_melee/flash");
    shaderforname("textures/vfx/senko_melee/shard");
    shaderforname("textures/vfx/senko_melee/fragment");
}
void SenkoMelee_Destroy(void) { remove(self); }

void SenkoMelee_Sprite(SenkoMeleeEffect fx, vector pos, float angle, float sx, float sy, bool ray, bool solidBlend)
{
    vector oldF=v_forward,oldR=v_right,oldU=v_up;
    makevectors(getproperty(VF_ANGLES));
    vector x=v_right,y=-v_up;
    float a=SenkoMelee_Angle(-angle);
    vector u=(x*cos(a)+y*sin(a))*fx.units*sx;
    vector v=(-x*sin(a)+y*cos(a))*fx.units*sy;
    v_forward=oldF;v_right=oldR;v_up=oldU;
    // COMMON SPRT +2020 (flash/shard); +1f00 with height*1.8 (radial ray).
    float h=ray?25.92:96,cy=ray?7.2:48;
    float u0=ray?0.1875:0.5625,u1=ray?0.3125:0.6875;
    float v0=ray?0.5:0,v1=ray?0.875:0.375;
    R_BeginPolygon(solidBlend?"textures/vfx/senko_melee/shard":"textures/vfx/senko_melee/flash",0,0);
    R_PolygonVertex(pos-u*2.4-v*cy,[u0,v0],'1 1 1',1);
    R_PolygonVertex(pos+u*2.4-v*cy,[u1,v0],'1 1 1',1);
    R_PolygonVertex(pos+u*2.4+v*(h-cy),[u1,v1],'1 1 1',1);
    R_PolygonVertex(pos-u*2.4+v*(h-cy),[u0,v1],'1 1 1',1);
    R_EndPolygon();
}
void SenkoMelee_Fragments(SenkoMeleeEffect fx, float tick)
{
    for (int i=0;i<fx.particleCount;i++) {
        float life=fx.life[i];
        if (life<=0 || tick>=life) continue;
        float braking=min(max(0,tick-fx.delay[i]),floor(fx.speed[i]/fx.drag[i]));
        float distance=1+min(tick,fx.delay[i])*fx.speed[i]
            +braking*fx.speed[i]-fx.drag[i]*braking*(braking+1)*0.5;
        vector p=fx.direction[i]*distance;
        float alpha=floor(255*(life-tick)/life)/255;
        vector c='138 255 211'/255;
        R_BeginPolygon("textures/vfx/senko_melee/fragment",0,0);
        // Original strip A,B,C,D: perimeter B,D,C,A preserves diagonal B-C.
        R_PolygonVertex(SenkoMelee_World(fx,p+SenkoMelee_Spin(fx.cornerB[i],fx.spin[i],tick)),'0.69140625 0.015625 0',c,alpha);
        R_PolygonVertex(SenkoMelee_World(fx,p+SenkoMelee_Spin(fx.cornerD[i],fx.spin[i],tick)),'0.69140625 0.0234375 0',c,alpha);
        R_PolygonVertex(SenkoMelee_World(fx,p+SenkoMelee_Spin(fx.cornerC[i],fx.spin[i],tick)),'0.6875 0.0234375 0',c,alpha);
        R_PolygonVertex(SenkoMelee_World(fx,p+SenkoMelee_Spin(fx.cornerA[i],fx.spin[i],tick)),'0.6875 0.015625 0',c,alpha);
        R_EndPolygon();
    }
}
float SenkoMelee_Draw(void)
{
    SenkoMeleeEffect fx=(SenkoMeleeEffect)self;
    float tick=floor((cltime-fx.born)*60);
    if (tick<0 || tick>=40 || !autocvar_cg_meleeImpact) return PREDRAW_NEXT;
    if (!fx.variant) {
        if (tick<24) SenkoMelee_Sprite(fx,fx.origin,fx.roll,2-0.08*tick,0.002+0.015*tick,false,false);
    } else if (tick<=16) {
        for (int i=0;i<7;i++) {
            SenkoMelee_Sprite(fx,fx.origin,fx.rayAngle[i],0.25,0.04+0.01*tick,true,false);
            float a=SenkoMelee_Angle(fx.rayAngle[i]);
            vector drift=[cos(a),0,sin(a)]*(fx.shardSpeed[i]*tick)+'0 0 -0.0001';
            SenkoMelee_Sprite(fx,SenkoMelee_World(fx,drift),fx.rayAngle[i]+16384,
                fx.shardWidth[i]*(1-tick/16.1),fx.shardHeight[i]+fx.shardGrowth[i]*tick,false,true);
        }
    }
    SenkoMelee_Fragments(fx,tick);
    return PREDRAW_NEXT;
}
void SenkoMelee_SpawnScaled(vector contact, vector direction, float variant, float scale)
{
    entity cursor=world,oldest=world;
    int count=0;
    while ((cursor=find(cursor,::classname,"senko_melee_impact"))) {
        count++;
        if (!oldest || ((SenkoMeleeEffect)cursor).born<((SenkoMeleeEffect)oldest).born) oldest=cursor;
    }
    if (count>=32 && oldest) remove(oldest);
    SenkoMeleeEffect fx=spawn(SenkoMeleeEffect);
    fx.classname="senko_melee_impact";
    fx.born=cltime;fx.units=bound(0.1,autocvar_cg_senkoMelee_scale*scale,64);
    fx.variant=bound(0,floor(variant),1);
    fx.seed=(int)(random()*16777216)+1i;
    // Preserve 3D fragment motion, oriented to Nuclide's incoming hit direction.
    if (vlen(direction)<0.001) direction='1 0 0';
    fx.basisY=normalize(direction);
    vector up=fabs(fx.basisY[2])>0.99?'0 1 0':'0 0 1';
    fx.basisX=normalize(crossproduct(up,fx.basisY));
    fx.basisZ=normalize(crossproduct(fx.basisY,fx.basisX));
    if (!fx.variant) {
        fx.roll=(int)((float)(((SenkoMelee_Next(fx)>>8i)&31i)+58i)*182.04444885253906);
        float a=SenkoMelee_Angle(fx.roll);
        SenkoMelee_Emit(fx,0,10,[cos(a),sin(a),0],5461,0.365,0.285,0.4,0.02);
        SenkoMelee_Emit(fx,10,10,[-cos(a),-sin(a),0],5461,0.365,0.285,0.4,0.02);
        fx.particleCount=20;
    } else {
        for (int i=0;i<7;i++) {
            fx.rayAngle[i]=(int)((float)(i*51i+((SenkoMelee_Next(fx)&32767i)%51i))*182.04444885253906);
            fx.shardSpeed[i]=SenkoMelee_Random(fx)*0.5;
            fx.shardWidth[i]=SenkoMelee_Random(fx)*0.3;
            fx.shardHeight[i]=SenkoMelee_Random(fx)*0.002;
            fx.shardGrowth[i]=SenkoMelee_Random(fx)*0.003;
        }
        SenkoMelee_Emit(fx,0,5,'1 0 1',32768,0.205,0.195,0.4,0.02);
        fx.particleCount=5;
    }
    fx.predraw=SenkoMelee_Draw;fx.drawmask=MASK_ENGINE;fx.solid=SOLID_NOT;
    fx.think=SenkoMelee_Destroy;fx.nextthink=time+40.0/60;
    setsize(fx,'-48 -48 -48'*fx.units,'48 48 48'*fx.units);
    setorigin(fx,contact);
    if (autocvar_cg_meleeImpact_debug)
        print(sprintf("SENKO_MELEE: variant=%g contact=%v direction=%v\n",variant,contact,direction));
}
void SenkoMelee_Spawn(vector contact, vector direction, float variant)
{
    SenkoMelee_SpawnScaled(contact,direction,variant,1);
}

/* Guard Break (sokky 2026-12-30): reuse the slash impact's shatter burst
 * (variant 1: radial rays, shards and fragments), larger, at the chest. */
var float autocvar_cg_guardBreakShatter = 1;
var float autocvar_cg_guardBreakShatter_scale = 1.75;
void GuardBreakShatter_Parse(void)
{
    vector center,outward;
    center[0]=readcoord();center[1]=readcoord();center[2]=readcoord();
    outward[0]=readfloat();outward[1]=readfloat();outward[2]=readfloat();
    if (!autocvar_cg_meleeImpact || !autocvar_cg_guardBreakShatter) return;
    SenkoMelee_SpawnScaled(center,outward,1,bound(0.25,autocvar_cg_guardBreakShatter_scale,4));
    if (autocvar_cg_meleeImpact_debug)
        print(sprintf("GUARDBREAK_SHATTER: center=%v outward=%v\n",center,outward));
}
