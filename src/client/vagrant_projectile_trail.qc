/* Vagrant throwknife projectile trail: Dirge light ribbon, 6x boss-eye width, gray.
 * Reuses the DirgeAxeHistory ring buffer + cubic ribbon from dirge_axe_trail.qc.
 * Server networks entityDefID on ncProjectile so CSQC can match the def. */

/* Boss-eye width is 1.44 world units (see arch_boss_eyes.qc). 6x base = 8.64. */
#define VAGRANT_TRAIL_HALF_WIDTH 4.32
#define VAGRANT_TRAIL_MAX 32

.entity vagrantTrail;
entity vptProjectiles[VAGRANT_TRAIL_MAX];
int vptCount;

bool VagrantTrail_IsTracked(ncProjectile pr)
{
    if (!pr) return false;
    /* EntityDef particle trails replace the legacy ribbon, never stack with it. */
    if (pr.traileffectnum) return false;
    if (pr.declclass == "projectile_vagrant_throwknife") return true;
    if (!STRING_SET(pr.declclass) && pr.entityDefID != 0) {
        pr.declclass = EntityDef_NameFromNetID(pr.entityDefID);
        return pr.declclass == "projectile_vagrant_throwknife";
    }
    return false;
}

void VagrantTrail_Clear(ncProjectile pr)
{
    if (pr.vagrantTrail) remove(pr.vagrantTrail);
    pr.vagrantTrail = __NULL__;
}

DirgeAxeHistory VagrantTrail_History(DirgeAxeHistory fx, ncProjectile pr, vector a, vector b)
{
    if (fx && (fx.modelId != pr.modelindex || cltime < fx.lastDraw
        || cltime-fx.lastDraw > 0.5 || vlen(pr.origin-fx.previousOrigin)>256)) {
        remove(fx);
        fx=__NULL__;
    }
    if (!fx) {
        fx=spawn(DirgeAxeHistory);
        fx.classname="vagrant_trail_history";
        fx.modelId=pr.modelindex;
        fx.tick=floor(cltime*30);
        fx.previousA=a; fx.previousB=b;
        fx.lastDraw=cltime;
        fx.previousOrigin=pr.origin;
        for (int i=0; i<8; i++) { fx.a[i]=a; fx.b[i]=b; }
    }
    if (cltime != fx.lastDraw) {
        while (fx.tick < floor(cltime*30)) {
            float t=bound(0,((fx.tick+1)/30-fx.lastDraw)/max(0.0001,cltime-fx.lastDraw),1);
            DirgeAxeTrail_Step(fx,vectorLerp(fx.previousA,a,t),vectorLerp(fx.previousB,b,t));
            /* Clean light ribbon, no drifting sparks (same as boss eyes). */
            fx.velocity[0]=[0,0,0];
        }
        fx.lastDraw=cltime;
    }
    fx.previousA=a; fx.previousB=b;
    fx.previousOrigin=pr.origin;
    return fx;
}

void VagrantTrail_Queue(ncProjectile pr, vector right, vector up)
{
    if (!VagrantTrail_IsTracked(pr)) { VagrantTrail_Clear(pr); return; }
    /* Billboard the ribbon width against the view so it reads as a light streak. */
    vector width = right * VAGRANT_TRAIL_HALF_WIDTH;
    pr.vagrantTrail = VagrantTrail_History((DirgeAxeHistory)pr.vagrantTrail, pr,
        pr.origin - width, pr.origin + width);
    for (int i=0; i<vptCount; i++) if (vptProjectiles[i]==pr) return;
    if (vptCount < VAGRANT_TRAIL_MAX) vptProjectiles[vptCount++]=pr;
}

void VagrantTrail_DrawOne(DirgeAxeHistory fx)
{
    vector a=fx.a[0], b=fx.b[0];
    fx.a[0]=fx.previousA; fx.b[0]=fx.previousB;
    /* Gray: mid gray fading to dark gray. */
    DirgeAxeTrail_DrawTinted(fx,0,false,[128,128,128],[64,64,64]);
    fx.a[0]=a; fx.b[0]=b;
}

void VagrantTrail_Render(void)
{
    if (!vptCount) return;
    for (int i=0; i<vptCount; i++) {
        ncProjectile pr=(ncProjectile)vptProjectiles[i];
        if (!pr || wasfreed(pr) || !VagrantTrail_IsTracked(pr)) continue;
        if (pr.vagrantTrail) VagrantTrail_DrawOne((DirgeAxeHistory)pr.vagrantTrail);
    }
    vptCount=0;
}

__wrap void clearscene(void) { vptCount=0; prior(); }
__wrap void renderscene(void) { VagrantTrail_Render(); prior(); }
