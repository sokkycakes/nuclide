int jmChecks;
int jmStage;
float jmStart;
ncPlayer jmOwner;
ncPlayer jmVictim;
class JulietMeleeTarget:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void JulietMeleeTarget::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}
void JmExpect(bool ok,string label) {
    if(!ok)error(strcat("JULIET_MELEE_FAIL: ",label));
    jmChecks++;
}
ncPlayer JmPlayer(vector pos,string hero) {
    ncPlayer p=spawn(JulietMeleeTarget);p.classname=p.declclass=hero;
    p.health=p.max_health=20;p.flags=FL_CLIENT|FL_ONGROUND;
    p.MakeVulnerable();p.SetSolid(SOLID_BBOX);p.SetMovetype(MOVETYPE_WALK);
    setsize(p,VEC_HULL_MIN,VEC_HULL_MAX);setorigin(p,pos);p.view_ofs='0 0 24';p.v_angle='0 0 0';
    return p;
}
// Place small targets on the actual posed cannon/blade, not the old eye ray.
vector JmStrikePoint(ncPlayer p,bool blade,bool sour) {
    entity pose=spawn();pose.modelindex=p.modelindex;pose.origin=p.origin;pose.angles=[0,p.v_angle[1],0];
    pose.frame=frameforname(p.modelindex,blade?"pd_psycho_blade":"pd_psycho_knife");
    pose.frame1time=blade?.4:.2;pose.skeletonindex=skel_create(p.modelindex);
    skel_build(pose.skeletonindex,pose,pose.modelindex,0,0,0,1);
    vector arm=gettaginfo(pose,gettagindex(pose,"ArmR"));
    vector hand=gettaginfo(pose,gettagindex(pose,"HandR"));
    vector direction=normalize(hand-arm);
    vector result=sour?(arm+hand+direction*18)*.5:hand+direction*42;
    skel_delete(pose.skeletonindex);remove(pose);return result;
}
void JmSweepChecks(void) {
    ncPlayer p=JmPlayer('0 0 4096',"hero_juliet");setmodel(p,"models/player/damus.iqm");
    for(int b=0;b<2;b++) {
        for(int sour=0;sour<3;sour++) {
            ncWeaponBaseMelee w=(ncWeaponBaseMelee)EntityDef_CreateClassname(b?"hero_juliet_psycho_blade":"hero_juliet_psycho_knife");
            w.SetOwner(p);p.m_timeUntilNextAttack=p.m_heroMeleeCooldown=0;
            vector point=JmStrikePoint(p,b,sour==1);
            if(sour==2)point+='0 0 100';
            ncPlayer victim=JmPlayer(point,"hero_collier");setsize(victim,'-1 -1 -1','1 1 1');setorigin(victim,point);
            w.PrimaryAttack();
            JmExpect(w.m_meleeSweepTagA>0 && w.m_meleeSweepTagB>0,"right-arm sweep sockets resolve");
            w.m_meleeSweepStart=time-w.m_meleeSweepSample;
            w._MeleeSweepThink();
            float expected=sour==2?20:(sour==1?19:(b?17:18));
            JmExpect(victim.health==expected,"animated sword sweet spot, cannon sour spot and outside miss");
            w._MeleeSweepThink();
            JmExpect(victim.health==expected,"sweep cannot damage the same target twice");
            victim.Destroy();w.Destroy();
        }
    }
    p.Destroy();
}
vector JmRootRun(ncPlayer p,bool blade,float dt,vector start,float yaw) {
    setorigin(p,start);p.v_angle=[0,yaw,0];p.movetype=MOVETYPE_WALK;
    p.anim_top=frameforname(p.modelindex,blade?"pd_psycho_blade":"pd_psycho_knife");
    p.m_heroMeleeHolster=blade?1.125:(40.0/60+.05);p.anim_top_delay=1;
    p.velocity='0 0 -42';p.m_pmoveBaseVelocity='0 0 0';
    while(p.m_heroMeleeHolster>0){
        input_timelength=min(dt,p.m_heroMeleeHolster);
        Juliet_MeleeRootMove(p);
        p.m_heroMeleeHolster=max(0,p.m_heroMeleeHolster-input_timelength);
    }
    JmExpect(p.velocity=='0 0 -42',"root motion leaves gravity/momentum unchanged");
    return p.origin-start;
}
void JmRootChecks(void) {
    float oldDt=input_timelength;
    ncPlayer p=JmPlayer('0 0 4096',"hero_juliet");
    precache_model("models/player/damus.iqm");setmodel(p,"models/player/damus.iqm");
    setsize(p,VEC_HULL_MIN,VEC_HULL_MAX);
    float knife=frameforname(p.modelindex,"pd_psycho_knife");
    float blade=frameforname(p.modelindex,"pd_psycho_blade");
    JmExpect(fabs(p.MeleeGestureTime(blade,1)-.8)<.0001,"Blade samples at 0.8x speed");
    JmExpect(fabs(p.MeleeGestureTime(knife,.3)-.3)<.0001,"Knife contact timing is unchanged");
    JmExpect(p.MeleeGestureTime(knife,.6)<.6 && fabs(p.MeleeGestureTime(knife,40.0/60+.05)-40.0/60)<.0001,"Knife eases through recovery and reaches its last pose");
    // Exercise the real animation update, not only its isolated time sampler.
    for(int clip=0;clip<2;clip++) {
        float seq=clip?blade:knife;
        float total=clip?1.125:(40.0/60+.05);
        p.PlayGesture(seq,-1);
        float previous=0;
        for(int tick=0;tick<ceil(total*120);tick++) {
            float dt=min(1.0/120,total-p.anim_top_time);
            p.UpdatePlayerAnimation(dt);
            float sample=p.MeleeGestureTime(seq,p.anim_top_time);
            JmExpect(sample>=previous,"active slowed/eased gesture never rewinds");
            previous=sample;
        }
        JmExpect(fabs(previous-frameduration(p.modelindex,seq))<.0001,"full animation update reaches the final pose");
    }
    for(int b=0;b<2;b++){
        vector expected=Juliet_MeleeRootSample(b,1);
        vector a=JmRootRun(p,b,1.0/30,'0 0 4096',0);
        vector c=JmRootRun(p,b,1.0/144,'0 0 4096',0);
        JmExpect(vlen(a-expected)<.03 && vlen(c-expected)<.03,"source travel reproduced at 30 and 144 Hz");
        vector turned=JmRootRun(p,b,1.0/60,'0 0 4096',90);
        JmExpect(vlen(turned-[-expected[1],expected[0],0])<.03,"root travel follows attack yaw");
    }
    vector oldMove=input_movevalues;
    int oldButtons=input_buttons;
    for(int lockedClip=0;lockedClip<2;lockedClip++) {
        p.anim_top=lockedClip?blade:knife;p.anim_top_delay=1;p.m_heroMeleeHolster=.5;
        input_movevalues='300 200 100';input_buttons=INPUT_JUMP|INPUT_CROUCH|INPUT_SPRINT|INPUT_PRIMARY;
        p.velocity='200 100 -42';
        Juliet_MeleeLockMovement(p);
        JmExpect(input_movevalues=='0 0 0' && input_buttons==INPUT_PRIMARY,"melee blocks movement, jump and dodge input while retaining combat input");
        JmExpect(p.velocity=='0 0 -42',"melee stops horizontal drift but preserves gravity");
    }
    p.m_heroMeleeHolster=0;input_movevalues='300 200 0';input_buttons=INPUT_JUMP;
    Juliet_MeleeLockMovement(p);
    JmExpect(input_movevalues=='300 200 0' && input_buttons==INPUT_JUMP,"movement unlocks after melee recovery");
    p.m_heroMeleeHolster=.5;p.anim_top=0;
    Juliet_MeleeLockMovement(p);
    JmExpect(input_movevalues=='300 200 0',"interrupted gesture does not lock movement");
    input_movevalues=oldMove;input_buttons=oldButtons;
    entity wall=spawn();wall.solid=SOLID_BBOX;wall.movetype=MOVETYPE_NONE;
    setsize(wall,'-8 -200 -200','8 200 200');setorigin(wall,'50 0 4096');
    vector blocked=JmRootRun(p,true,1.0/60,'0 0 4096',0);
    JmExpect(blocked[0]>0 && blocked[0]<=42-p.maxs[0]+.1,"root motion stops at solid hulls");
    remove(wall);
    p.m_heroMeleeHolster=.5;p.anim_top_delay=1;p.health=0;
    vector stopped=p.origin;input_timelength=.1;Juliet_MeleeRootMove(p);
    JmExpect(p.origin==stopped,"death cancels root motion");
    p.health=20;p.m_heroGuardState=HERO_GUARD_HELD;Juliet_MeleeRootMove(p);
    JmExpect(p.origin==stopped,"guard cancels root motion");
    p.Destroy();input_timelength=oldDt;
}
void JmBegin(void) {
    input_buttons=0;
    JmRootChecks();
    JmSweepChecks();
    jmOwner=JmPlayer('16 48 4096',"hero_juliet");
    precache_model("models/player/damus.iqm");setmodel(jmOwner,"models/player/damus.iqm");
    jmOwner.m_activeWeapon=(ncWeapon)EntityDef_CreateClassname("weapon_juliet_charge");
    jmOwner.m_activeWeapon.SetOwner(jmOwner);
    jmVictim=JmPlayer(JmStrikePoint(jmOwner,false,false),"hero_collier");
    setsize(jmVictim,'-1 -1 -1','1 1 1');setorigin(jmVictim,jmVictim.origin);
    JmExpect(jmOwner.GetDefBool("upperBodyStrike") && !jmOwner.GetDefBool("fullBodyGestures"),"Only Cannon Strike uses the upper-body mask");
    jmOwner.anim_bottom=frameforname(jmOwner.modelindex,"ag_run");
    jmOwner.anim_bottom_time=.22;
    jmOwner.UpdatePlayerAnimation_Skeletal(0);
    float knee=gettagindex(jmOwner,"KneeL");
    float hand=gettagindex(jmOwner,"HandR");
    vector gaitKnee=skel_get_boneabs(jmOwner.skeletonindex,knee);
    vector gaitHand=skel_get_boneabs(jmOwner.skeletonindex,hand);
    for(int move=0;move<3;move++) {
        string clip=move==0?"Attack_Hand_1R":(move==1?"pd_psycho_knife":"pd_psycho_blade");
        jmOwner.PlayGesture(frameforname(jmOwner.modelindex,clip),-1);
        jmOwner.anim_top_time=move==2?.55:.2;
        jmOwner.UpdatePlayerAnimation_Skeletal(0);
        vector posedKnee=skel_get_boneabs(jmOwner.skeletonindex,knee);
        if(move==0) {
            JmExpect(jmOwner.frame==jmOwner.anim_bottom,"Cannon Strike keeps the running base");
            JmExpect(vlen(posedKnee-gaitKnee)<.01,"Cannon Strike preserves the running knee");
        } else {
            JmExpect(jmOwner.frame==jmOwner.anim_top,"Psycho melee replaces the full pose");
            JmExpect(vlen(posedKnee-gaitKnee)>1,"Psycho melee moves the knee");
            JmExpect(fabs(jmOwner.frame1time-jmOwner.MeleeGestureTime(jmOwner.anim_top,jmOwner.anim_top_time))<.001,"Psycho pose follows the socket clock");
        }
        JmExpect(vlen(skel_get_boneabs(jmOwner.skeletonindex,hand)-gaitHand)>1,"melee moves the hand");
    }
    jmOwner.anim_top_delay=0;
    for(int tier=0;tier<2;tier++) {
        ncPlayer striker=JmPlayer('256 0 4096',"hero_juliet");
        setmodel(striker,"models/player/damus.iqm");
        striker.m_julietStoredCharge=tier?.25:0;
        striker.m_julietChargeLevel=1;
        HeroActions_MeleePress(striker);
        ncWeaponBaseMelee strike=(ncWeaponBaseMelee)striker.m_heroMeleeWeapon;
        JmExpect(strike.declclass==(tier?"hero_juliet_strike_charged":"hero_juliet_strike"),"only the bank upgrades Cannon Strike");
        JmExpect(striker.m_timeUntilNextAttack>0 && striker.m_julietChargeLevel==1 && striker.m_julietStoredCharge==0,"strike spends only the bank");
        JmExpect(striker.anim_top==frameforname(striker.modelindex,"Attack_Hand_1R") && striker.anim_top_delay>0,"Clazy hand strike plays");
        JmExpect(strike.GetDefFloat("melee_sweep_length")== (tier?36:18) && fabs(strike.m_meleeSweepEnd-(tier?.3166667:.25))<.001,"bank extends reach and active frames");
        ncPlayer target=JmPlayer(striker.origin+'50 16 16',"hero_collier");
        setsize(target,'-2 -2 -2','2 2 2');setorigin(target,target.origin);
        strike.m_meleeSweepStart=time-.33;
        strike._MeleeSweepThink();
        strike._MeleeSweepThink();
        JmExpect(target.health==19,"both strikes deal one damage once");
        target.Destroy();strike.Destroy();striker.Destroy();
    }
    jmOwner.m_julietStoredCharge=.549;
    JmExpect(Juliet_MeleeDef(jmOwner)=="hero_juliet_strike_charged","Stage 1 upper boundary chooses extended strike");
    jmOwner.m_julietStoredCharge=.55;
    JmExpect(Juliet_MeleeDef(jmOwner)=="hero_juliet_psycho_knife","Stage 2 lower boundary chooses Knife");
    jmOwner.m_julietStoredCharge=.849;
    JmExpect(Juliet_MeleeDef(jmOwner)=="hero_juliet_psycho_knife","Stage 2 upper boundary chooses Knife");
    jmOwner.m_julietStoredCharge=.85;
    JmExpect(Juliet_MeleeDef(jmOwner)=="hero_juliet_psycho_blade","Stage 3 lower boundary chooses Blade");
    jmOwner.m_julietStoredCharge=1;
    jmOwner.m_heroGuardState=HERO_GUARD_HELD;HeroActions_MeleePress(jmOwner);
    JmExpect(jmOwner.m_julietStoredCharge==1 && jmOwner.m_timeUntilNextAttack==0,"guard rejects without spending");
    jmOwner.m_heroGuardState=HERO_GUARD_OFF;jmOwner.health=0;HeroActions_MeleePress(jmOwner);
    JmExpect(jmOwner.m_julietStoredCharge==1,"death rejects without spending");
    jmOwner.health=20;jmOwner.m_julietDashRecovery=.5;HeroActions_MeleePress(jmOwner);
    JmExpect(jmOwner.m_julietStoredCharge==1,"dodge recovery rejects without spending");
    jmOwner.m_julietDashRecovery=0;jmOwner.m_timeUntilNextAttack=.7;HeroActions_MeleePress(jmOwner);
    JmExpect(jmOwner.m_julietStoredCharge==1,"fire lock rejects without spending");
    jmOwner.m_timeUntilNextAttack=0;jmOwner.gflags=GF_SEMI_TOGGLED;HeroActions_MeleePress(jmOwner);
    JmExpect(jmOwner.m_julietStoredCharge==1,"semi-auto latch rejects without spending");
    jmOwner.gflags=0;jmOwner.m_julietStoredCharge=.6;jmOwner.m_julietChargeLevel=.4;jmOwner.m_julietCharging=1;
    HeroActions_MeleePress(jmOwner);jmStart=time;
    JmExpect(jmOwner.m_heroMeleeWeapon.declclass=="hero_juliet_psycho_knife","Knife weapon selected");
    JmExpect(jmOwner.anim_top==frameforname(jmOwner.modelindex,"pd_psycho_knife") && jmOwner.anim_top_delay>0,"Knife gesture started");
    JmExpect(jmOwner.m_julietStoredCharge==0 && jmOwner.m_julietChargeLevel==.4 && !jmOwner.m_julietCharging,"spends bank and pauses gun without losing gun charge");
    JmExpect(jmOwner.m_heroMeleeHolster>.66 && jmOwner.m_timeUntilNextAttack>.66,"gun hidden and locked through Knife");
    JmExpect(jmOwner.m_activeWeapon.declclass=="weapon_juliet_charge","gun remains equipped");
    JmExpect(jmVictim.health==20,"windup does not damage immediately");
    jmOwner.m_julietStoredCharge=1;HeroActions_MeleePress(jmOwner);Juliet_ToolPress(jmOwner,'0 0 0');
    JmExpect(jmOwner.m_julietStoredCharge==1 && jmOwner.m_julietChargeLevel==.4,"duplicate melee and tool cannot spend or cancel during swing");
}
__wrap void StartFrame(void) {
    prior();
    anglesToForward('0 1 0'); // Invalidate the engine's initial zero-angle cache in this headless fixture.
    if(!jmStage && time>2){JmBegin();jmStage=1;}
    if(jmStage==1 && time-jmStart>.05){JmExpect(jmVictim.health==20,"Knife waits for its impact frame");jmStage=2;}
    if(jmStage==2 && time-jmStart>.4){JmExpect(jmVictim.health==18,"Knife deals two damage once");jmStage=3;}
    if(jmStage==3 && time-jmStart>.8){
        JmExpect(jmVictim.health==18,"Knife does not repeat damage");
        jmVictim.Destroy();jmVictim=JmPlayer(JmStrikePoint(jmOwner,true,false),"hero_collier");
        setsize(jmVictim,'-1 -1 -1','1 1 1');setorigin(jmVictim,jmVictim.origin);
        jmOwner.m_timeUntilNextAttack=jmOwner.m_heroMeleeHolster=0;
        HeroActions_MeleePress(jmOwner);jmStart=time;
        JmExpect(jmOwner.m_heroMeleeWeapon.declclass=="hero_juliet_psycho_blade","cached melee switches to Blade");
        JmExpect(jmOwner.anim_top==frameforname(jmOwner.modelindex,"pd_psycho_blade") && jmOwner.m_julietStoredCharge==0,"Blade consumes bank and selects clip");
        JmExpect(jmOwner.m_timeUntilNextAttack>=1.124 && jmOwner.m_heroMeleeHolster>=1.124,"Blade has full recovery");jmStage=4;
    }
    if(jmStage==4 && time-jmStart>.3){JmExpect(jmVictim.health==20,"Blade waits for its impact frame");jmStage=5;}
    if(jmStage==5 && time-jmStart>.8){JmExpect(jmVictim.health==17,"Blade deals three damage once");jmStage=6;}
    if(jmStage==6 && time-jmStart>1.25){
        JmExpect(jmVictim.health==17,"Blade does not repeat damage");
        jmVictim.Destroy();jmVictim=JmPlayer(JmStrikePoint(jmOwner,false,false),"hero_collier");
        setsize(jmVictim,'-1 -1 -1','1 1 1');setorigin(jmVictim,jmVictim.origin);
        jmOwner.m_timeUntilNextAttack=jmOwner.m_heroMeleeHolster=0;jmOwner.m_julietStoredCharge=.6;
        HeroActions_MeleePress(jmOwner);jmOwner.health=0;jmStart=time;jmStage=7;
    }
    if(jmStage==7 && time-jmStart>.5){
        JmExpect(jmVictim.health==20,"death during windup cancels damage");
        print(sprintf("JULIET_MELEE_PASS: %i native assertions\n",jmChecks));localcmd("quit\n");jmStage=8;
    }
}
