int miSent,miStep;
float miNext;
__wrap void MeleeImpact_Send(entity victim, vector pos, vector dir, float variant) {
    if (variant>0) miSent++;
    prior(victim,pos,dir,variant);
}
__wrap void StartFrame(void) {
    prior();
    if (time<4 || time<miNext || miStep>10) return;
    ncPlayer pl=(ncPlayer)find(world,::classname,"player");
    if (!pl || pl.health<=0) return;
    miNext=time+1.5;
    if (miStep==10) {
        if (miSent!=6) error(sprintf("MELEE_IMPACT_SERVER_FAIL: expected six events, got %i",miSent));
        print("MELEE_IMPACT_SERVER_PASS: real base/Arch/Vagrant damage, prop hit, overlap; no i-frame/parry/non-melee/invulnerable/miss bursts\n");
        miStep++;return;
    }
    pl.health=100;pl.armor=0;pl.velocity='0 0 0';pl.m_stilettoInvulnEnd=0;
    pl.m_julietDashRecovery=0;pl.m_heroGrooveType=HERO_GROOVE_EX;
    pl.m_heroGuardHP=pl.m_heroGuardHPMax=2;
    pl.v_angle='0 0 0';pl.angles='0 0 0';
    anglesToForward('0 1 0'); // Invalidate engine zero-angle math cache for fixture.
    pl.MakeVulnerable();HeroActions_ClearGuard(pl);
    ncPlayer atk=spawn(ncPlayer);
    atk.health=100;atk.origin=pl.origin+'128 0 0';atk.v_angle='0 0 0';
    ncWeaponBaseMelee w=spawn(ncWeaponBaseMelee);
    w.owner=atk;w.classname=w.declclass=miStep==1?"weapon_archstiletto":"hero_collier_melee";
    vector contact=pl.origin+'20 0 42';
    int before=miSent;
    if (miStep==2) pl.m_stilettoInvulnEnd=time+1;
    if (miStep==3) HeroActions_SetGuardHeld(pl,true);
    if (miStep==5) pl.MakeInvulnerable();
    if (miStep==4) {
        ncDict d=spawn(ncDict);d.AddKey("damage","1");
        pl.Damage(w,atk,d,1,'-1 0 0',contact);remove(d);
    } else if (miStep==6) {
        ncWeaponVagrantMelee knife=spawn(ncWeaponVagrantMelee);
        knife.owner=atk;knife.declclass=knife.classname="hero_vagrant_melee";
        knife.ApplyMeleeDamage(pl,contact,'-1 0 0');knife.Destroy();
    } else if (miStep==7) {
        ncSurfacePropEntity prop=spawn(ncSurfacePropEntity);
        prop.health=100;prop.max_health=100;prop.MakeVulnerable();
        setorigin(prop,contact);w.ApplyMeleeDamage(prop,contact,'-1 0 0');prop.Destroy();
    } else if (miStep==8) {
        // The attacker looks away, in open air above the room: an actual trace miss.
        atk.origin=pl.origin+'0 0 512';atk.v_angle='270 0 0';
        w.DoSwingTrace();
    } else {
        w.ApplyMeleeDamage(pl,contact,'-1 0 0');
        if (miStep==9) {
            pl.m_stilettoInvulnEnd=0;
            w.ApplyMeleeDamage(pl,contact+'0 12 0','-1 0 0');
        }
    }
    int expected=(miStep==0 || miStep==1 || miStep==6 || miStep==7)?1:(miStep==9?2:0);
    if (miSent-before!=expected) error(sprintf("MELEE_IMPACT_SERVER_FAIL: stage %i wanted %i got %i",miStep,expected,miSent-before));
    print(sprintf("MELEE_IMPACT_SERVER_STAGE: %i events=%i health=%g\n",miStep,miSent,pl.health));
    pl.MakeVulnerable();pl.m_stilettoInvulnEnd=0;HeroActions_ClearGuard(pl);
    w.Destroy();atk.Destroy();miStep++;
}
