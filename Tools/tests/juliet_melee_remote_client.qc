var int jmSeenPhase=-1;
float jmPhaseAt;
vector jmRootStart;
bool jmRootSaved;
bool jmPressed,jmCaptured,jmReady;
__wrap void CSQC_UpdateView(float w,float h,float focus)
{
    prior(w,h,focus);
    if(!jmReady){localcmd("setinfo jm_ready 1\n");jmReady=true;}
    string phaseText=serverkey("jm_phase");
    if(!STRING_SET(phaseText))return;
    int phase=stoi(phaseText);
    bool observer=cvar_string("name")=="meleeObserver";
    if(phase!=jmSeenPhase){jmSeenPhase=phase;jmPhaseAt=cltime;jmPressed=jmCaptured=jmRootSaved=false;}
    ncPlayer target=(ncPlayer)findfloat(world,::entnum,stof(serverkey("jm_owner")));
    if(!target || target.declclass!="hero_juliet" || jmCaptured) return;
    if(!jmRootSaved){jmRootStart=target.origin;jmRootSaved=true;}
    if(!observer && !jmPressed && cltime-jmPhaseAt>1.0 && target.m_julietStoredCharge>=.55 && target.m_timeUntilNextAttack<=0){
        localcmd("+hero_melee\nin 0.1 -hero_melee\n");jmPressed=true;
    }
    float expected=frameforname(target.modelindex,phase==0?"pd_psycho_knife":"pd_psycho_blade");
    if(target.m_julietStoredCharge==0 && target.anim_top==expected && target.anim_top_delay>0 && target.anim_top_time>.4){
        vector forward=anglesToForward([0,target.v_angle[1],0]);
        float advance=dotproduct(target.origin-jmRootStart,forward);
        if(advance<5)error(sprintf("JM_REMOTE FAIL: no forward root travel start=%v pos=%v yaw=%g",jmRootStart,target.origin,target.v_angle[1]));
        print(sprintf("JM_ROOT_TRAVEL: phase=%i observer=%i forward=%g\n",phase,(int)observer,advance));
        // The replicated melee remains on top of the movement pose.
        target.UpdatePlayerAnimation_Skeletal(0);
        float upper=frameforname(target.modelindex,phase==0?"ag_knife":"ag_blade");
        if(upper<0 || !target.GetDefBool("upperBodyMelee"))
            error("JM_REMOTE FAIL: missing upper-body layer");
        if(!(checkbuiltin(animgraph_active) && animgraph_active(target.skeletonindex))
            && target.frame!=target.anim_bottom)
            error("JM_REMOTE FAIL: melee replaced the lower-body pose");
        print(sprintf("JM_REMOTE PASS phase=%i observer=%i anim=%g bank=%g\n",phase,(int)observer,target.anim_top,target.m_julietStoredCharge));
        localcmd(sprintf("screenshot jm_%s_%i.png\n",observer?"observer":"owner",phase));
        jmCaptured=true;
        if(phase==1)localcmd("in 1 quit\n");
    }
}
