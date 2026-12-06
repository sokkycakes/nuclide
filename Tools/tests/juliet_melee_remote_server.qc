float jmRemoteStart;
var int jmRemotePhase = -1;
bool jmRemoteChecked;
ncPlayer jmRemoteOwner, jmRemoteObserver;
__wrap void StartFrame(void)
{
    prior();
    if (!jmRemoteStart) {
        jmRemoteOwner=(ncPlayer)find(world,::netname,"meleeOwner");
        jmRemoteObserver=(ncPlayer)find(world,::netname,"meleeObserver");
        if(time<8 || !jmRemoteOwner._isPlayer || !jmRemoteObserver._isPlayer) return;
        if(infokey(jmRemoteOwner,"jm_ready")!="1" || infokey(jmRemoteObserver,"jm_ready")!="1") return;
        changeClass(jmRemoteOwner,"hero_juliet");jmRemoteOwner.MakePlayer();
        jmRemoteOwner.MakeInvulnerable();jmRemoteObserver.MakeInvulnerable();
        jmRemoteOwner.SetOrigin(jmRemoteOwner.origin+'0 0 160');
        jmRemoteObserver.SetOrigin(jmRemoteOwner.origin+'120 -140 0');
        jmRemoteOwner.movetype=MOVETYPE_WALK;
        jmRemoteObserver.movetype=MOVETYPE_NONE;
        jmRemoteOwner.v_angle=jmRemoteOwner.angles='0 0 0';jmRemoteOwner.fixangle=true;
        jmRemoteObserver.v_angle=vectoangles(jmRemoteOwner.origin-jmRemoteObserver.origin);
        jmRemoteObserver.angles=jmRemoteObserver.v_angle;jmRemoteObserver.fixangle=true;
        jmRemoteOwner.SendFlags=jmRemoteObserver.SendFlags=UPDATE_ALL;
        forceinfokey(world,"jm_owner",itos(num_for_edict(jmRemoteOwner)));
        jmRemoteStart=time;
    }
    int phase=max(0,jmRemotePhase);
    if(jmRemoteChecked && time-jmRemoteStart>2)phase++;

    if(phase>1){localcmd("quit\n");return;}
    if(phase!=jmRemotePhase){
        jmRemotePhase=phase;jmRemoteChecked=false;jmRemoteStart=time;
        jmRemoteOwner.m_julietStoredCharge=phase==0?.6:1;
        jmRemoteOwner.SendFlags|=PLAYER_HERO_ACTIONS;
        forceinfokey(world,"jm_phase",itos(phase));
    }
    jmRemoteOwner.velocity=jmRemoteObserver.velocity='0 0 0';
    if(!jmRemoteChecked && jmRemoteOwner.m_julietStoredCharge==0){
        float expected=frameforname(jmRemoteOwner.modelindex,phase==0?"pd_psycho_knife":"pd_psycho_blade");
        if(jmRemoteOwner.anim_top!=expected || jmRemoteOwner.m_heroMeleeHolster<=0)
            error("JM_REMOTE FAIL: server gesture/holster");
        print(sprintf("JM_REMOTE PASS phase=%i bank=0 anim=%g\n",phase,expected));
        jmRemoteChecked=true;jmRemoteStart=time;
    }
}
