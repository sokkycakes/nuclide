/* Client test: contact sheets of the hero slash trail and the slash impact,
 * and a check that the whole trail stays in one level plane.
 * Append to base/src/client/progs.src before #endlist, then set mv_page to
 * 1 (Collier trail), 2 (Vagrant trail) or 3 (impact) and take a screenshot. */
ncPlayer mvFixture;
string mvLogged;
var float autocvar_mv_page = 0;
void MV_Pose(string attack, float elapsed)
{
    cltime=300+elapsed;
    mvFixture.m_heroMeleeHolster=stof(EntityDef_GetKeyValue(attack,"fireRate"))-elapsed;
    SenkoWeaponTrail_Update(mvFixture,mvFixture.origin,attack);
}
void MV_View(vector pos, vector size, vector org, vector ang, float fov)
{
    clearscene();
    setproperty(VF_VIEWPORT,pos,size);
    setproperty(VF_DRAWWORLD,false);setproperty(VF_VIEWENTITY,0.0);
    setproperty(VF_ORIGIN,org);setproperty(VF_ANGLES,ang);setproperty(VF_AFOV,fov);
}
void MV_Trail(float w,float h,string hero)
{
    float saved=cltime;
    drawfill('0 0 0',[w,h],'0.05 0.06 0.08',1,0);
    mvFixture.declclass=hero;mvFixture.origin='0 0 0';mvFixture.v_angle='0 0 0';
    string attack=mvFixture.GetDefString("hero_melee_weapon");
    float start=max(0,stof(EntityDef_GetKeyValue(attack,"melee_hit_delay"))-0.12);
    float low=99999,high=-99999;
    vector cell=[w/5,h/3];
    for (int row=0;row<3;row++) for (int col=0;col<5;col++) {
        float phase=0.05+0.05*col;
        vector eye=mvFixture.GetEyePos();
        // first person, behind and above, from the front and above
        vector cam=row==0?eye:row==1?eye+'-110 0 60':eye+'150 0 30';
        vector ang=row==0?'0 0 0':row==1?'22 0 0':'17 180 0';
        SenkoWeaponTrail_Clear(mvFixture);
        int steps=(int)floor(phase*60);
        for (int i=0;i<=steps;i++) {
            if (i==steps) MV_View([col*cell[0],row*cell[1]],cell-'2 2 0',cam,ang,row==0?90:55);
            MV_Pose(attack,start+phase-(float)(steps-i)/60);
        }
        SenkoWeaponHistory fx=(SenkoWeaponHistory)mvFixture.senkoWeaponTrail;
        if (fx) for (int i=0;i<fx.count*9i;i++) {
            low=min(low,fx.points[i][2]-eye[2]);
            high=max(high,fx.points[i][2]-eye[2]);
        }
        renderscene();
        drawstring([col*cell[0]+4,row*cell[1]+4],sprintf("%g ms",phase*1000),'12 12','1 1 1',1,0);
    }
    if (mvLogged!=hero) { mvLogged=hero;print(sprintf("MELEE_VFX_PLANE: %s trail height below the eye %g to %g\n",hero,low,high)); }
    SenkoWeaponTrail_Clear(mvFixture);cltime=saved;
}
void MV_Impact(float w,float h)
{
    float saved=cltime;entity savedSelf=self;
    drawfill('0 0 0',[w,h],'0.05 0.06 0.08',1,0);
    vector cell=[w/6,h/2];
    for (float v=0;v<2;v++) {
        SenkoMelee_Spawn('0 0 0','0 1 0',v);
        entity e=find(world,::classname,"senko_melee_impact");
        ((SenkoMeleeEffect)e).born=300;
        for (int col=0;col<6;col++) {
            MV_View([col*cell[0],v*cell[1]],cell-'2 2 0','150 0 0','0 180 0',60);
            cltime=300+(1.0+col*4)/60.0+0.001;
            self=e;SenkoMelee_Draw();
            renderscene();
            drawstring([col*cell[0]+4,v*cell[1]+4],sprintf("hit %g tick %g",v,1.0+col*4),'12 12','1 1 1',1,0);
        }
        remove(e);
    }
    self=savedSelf;cltime=saved;
}
__wrap void CSQC_UpdateView(float w,float h,float focus)
{
    prior(w,h,focus);
    if (cltime<4) return;
    if (!mvFixture) {
        mvFixture=spawn(ncPlayer);
        mvFixture.drawmask=0;mvFixture.health=100;mvFixture.view_ofs='0 0 28';mvFixture.scale=1;mvFixture.alpha=1;
    }
    int page=(int)autocvar_mv_page;
    if (page==1) MV_Trail(w,h,"hero_collier");
    else if (page==2) MV_Trail(w,h,"hero_vagrant");
    else if (page==3) MV_Impact(w,h);
}
