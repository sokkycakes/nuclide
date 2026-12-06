float jcRemoteStart;
var int jcRemotePhase = -1;
ncPlayer jcOwner, jcObserver;
__wrap void StartFrame(void)
{
    prior();
    if (!jcRemoteStart) {
        jcOwner = (ncPlayer)find(world, ::netname, "chargeOwner");
        jcObserver = (ncPlayer)find(world, ::netname, "chargeObserver");
        if (time < 8 || !jcOwner._isPlayer || !jcObserver._isPlayer) return;
        changeClass(jcOwner,"hero_juliet"); jcOwner.MakePlayer();
        jcOwner.MakeInvulnerable(); jcObserver.MakeInvulnerable();
        jcOwner.SetOrigin(jcOwner.origin+'0 0 160');
        jcObserver.SetOrigin(jcOwner.origin+'120 -140 0');
        jcOwner.movetype = jcObserver.movetype = MOVETYPE_NONE;
        jcOwner.velocity = jcObserver.velocity = '0 0 0';
        jcOwner.v_angle = [cvar("jc_test_pitch"),0,0]; jcOwner.angles = jcOwner.v_angle; jcOwner.fixangle = true;
        jcObserver.v_angle = vectoangles(jcOwner.origin-jcObserver.origin);
        jcObserver.angles = jcObserver.v_angle; jcObserver.fixangle = true;
        jcOwner.SendFlags = jcObserver.SendFlags = UPDATE_ALL;
        jcRemoteStart = time;
    }
    int phase = (int)((time-jcRemoteStart)/3);
    if (phase > 3) { localcmd("quit\n"); return; }
    if (phase != jcRemotePhase) {
        jcRemotePhase = phase;
        forceinfokey(world,"jc_phase",itos(phase));
        print(sprintf("JC_SERVER phase=%i\n",phase));
    }
    // Hold deterministic charge samples; use normal delta evaluation/sending.
    jcOwner.m_julietCharging = phase < 3;
    jcOwner.m_julietChargeLevel = phase < 3 ? (float)phase/2 : 0;
    jcOwner.flags |= FL_ONGROUND;
    jcOwner.velocity = jcObserver.velocity = '0 0 0';
}


