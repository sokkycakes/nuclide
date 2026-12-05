ncPlayer jcPlayer;
entity jcGun;
int jcStage;
__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w,h,focus);
    if (!jcPlayer) {
        jcPlayer = spawn(ncPlayer);
        jcPlayer.declclass = "hero_juliet";
        jcPlayer.health = 4;
        jcPlayer.m_julietCharging = 1;
        setmodel(jcPlayer, "models/player/damus.iqm");
        jcPlayer.frame = frameforname(jcPlayer.modelindex,"d00specialnstart.nuanmb");
        jcPlayer.frame1time = 1.5;
        jcPlayer.alpha = jcPlayer.scale = 1;
        jcGun = spawn();
        setmodel(jcGun,"models/weapons/juliet_armcannon/v_armcannon.iqm");
        jcGun.alpha = jcGun.scale = 1;
        jcGun.renderflags = RF_DEPTHHACK | RF_FIRSTPERSON;
        clearscene();
        JulietChargeFX_Queue(jcPlayer,jcGun,'0 0 0',true,true);
        vector launchOffset = stov(EntityDef_GetKeyValue("projectile_juliet_min","offset"));
        vector launchSocket = [launchOffset[0],-launchOffset[1],launchOffset[2]];
        if (vlen(julietChargeCenters[0]-launchSocket) > 0.01)
            error("Projectile launch offset no longer matches the authored IQM muzzle");
        // Reproduce the shipped scale=1.5 bug. setmodel provided render bounds,
        // whereas the live viewmodel's collision bounds have been cleared.
        vector boundsCenter = (jcGun.mins+jcGun.maxs)*0.5;
        setsize(jcGun,'0 0 0','0 0 0');
        jcGun.scale=1.5;
        jcGun.drawflags=0; // RenderFXPass resets this in the live viewmodel path.
        jcGun.origin='37 -19 80';
        jcGun.angles='-25 40 7';
        vector renderAngles=jcGun.angles;
        renderAngles[0]*=cvar("r_meshpitch");
        renderAngles[2]*=cvar("r_meshroll");
        makevectors(renderAngles);
        vector expectedSocket=jcGun.origin + v_forward*launchSocket[0]*1.5
            -v_right*launchSocket[1]*1.5 +v_up*(launchSocket[2]*1.5-boundsCenter[2]*0.5);
        clearscene();
        JulietChargeFX_Queue(jcPlayer,jcGun,jcGun.origin,true,true);
        if (vlen(julietChargeCenters[0]-expectedSocket)>0.015)
            error(sprintf("Scaled pitched muzzle mismatch actual=%v expected=%v bounds=%v cached=%v,%v mesh=%g,%g",julietChargeCenters[0],expectedSocket,boundsCenter,jcGun.julietChargeBoundsMin,jcGun.julietChargeBoundsMax,cvar("r_meshpitch"),cvar("r_meshroll")));
        jcGun.drawflags=96;
        expectedSocket-=v_up*(-boundsCenter[2]*0.5);
        clearscene();
        JulietChargeFX_Queue(jcPlayer,jcGun,jcGun.origin,true,true);
        if (vlen(julietChargeCenters[0]-expectedSocket)>0.015)
            error("Origin-scaled muzzle incorrectly received center shift");
        jcGun.drawflags=0;
        jcGun.angles='0 0 0';
        jcGun.scale=cvar("cg_viewmodelScale");
        jcGun.origin=[cvar("cg_gunX")+cvar("cl_gunx"),
            -cvar("cg_gunY")-cvar("cl_guny"),cvar("cg_gunZ")+cvar("cl_gunz")];
        for (float level=0; level<=1; level+=0.25) {
            float oldSize=cvar("cg_julietChargeViewSize")*(0.2+0.8*level);
            if (fabs(JulietChargeFX_Size(level,true)-oldSize*1.3)>0.001)
                error("First-person charge must be exactly 30 percent larger at all levels");
        }
        clearscene();
        if (!JulietChargeFX_Active(jcPlayer)) error("Charging Juliet has no effect");
        if (JulietChargeFX_Size(1,true) >= JulietChargeFX_Size(1,false))
            error("First-person orb must be smaller than world orb");
        if (JulietChargeFX_Size(0,true) >= JulietChargeFX_Size(0.5,true)
            || JulietChargeFX_Size(0.5,false) >= JulietChargeFX_Size(1,false))
            error("Charge orb must grow with charge level");
        jcPlayer.m_julietCharging = 0;
        if (JulietChargeFX_Active(jcPlayer)) error("Stored/fired charge remained visible");
        jcPlayer.m_julietCharging = 1;
        jcPlayer.health = 0;
        if (JulietChargeFX_Active(jcPlayer)) error("Dead player retained charge effect");
        jcPlayer.health = 4;
        clearscene();
        JulietChargeFX_Queue(jcPlayer,jcPlayer,'0 0 0',false,false);
        if (julietChargeCount) error("Hidden local world orb was queued");
    }
    drawfill('0 0 0',[w,h],[0.055,0.07,0.10],1);
    for (int row=0; row<2; row++) {
        for (int col=0; col<3; col++) {
            clearscene();
            vector pos=[col*w/3,row*h/2];
            // Match the 960x640 live-client aspect; square cells distort the comparison.
            setproperty(VF_VIEWPORT,pos+[0,22],[w/3-2,(w/3-2)*2/3]);
            setproperty(VF_DRAWWORLD,0);
            setproperty(VF_VIEWENTITY,0);
            setproperty(VF_AFOV,cvar("fov"));
            jcPlayer.m_julietChargeLevel=(float)col/2;
            if (!row) {
                setproperty(VF_ORIGIN,'0 0 0');
                setproperty(VF_ANGLES,'0 0 0');
                addentity(jcGun);
                JulietChargeFX_Queue(jcPlayer,jcGun,jcGun.origin,true,true);
            } else {
                vector camera='70 -90 25';
                setproperty(VF_AFOV,60);
                setproperty(VF_ORIGIN,camera);
                setproperty(VF_ANGLES,vectoangles('0 0 0'-camera));
                addentity(jcPlayer);
                JulietChargeFX_Queue(jcPlayer,jcPlayer,'0 0 0',false,true);
            }
            if (julietChargeCount != 1) error("Charge socket failed to queue");
            renderscene();
            if (julietChargeCount) error("Charge queue leaked across views");
            drawstring(pos+[6,3],sprintf("%s %g%%",row ? "World" : "View",col*50),[12,12],[1,1,1],1,0);
        }
    }
    if (cltime>3 && !jcStage) {
        localcmd("screenshot juliet_charge_preview.png\n"); jcStage=1;
    }
    if (cltime>4 && jcStage==1) {
        print("JULIET_CHARGE_PREVIEW_PASS\n"); localcmd("quit\n"); jcStage=2;
    }
}

