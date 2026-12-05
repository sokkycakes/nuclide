ncPlayer abeTestPlayer;
int abeChecks, abeShot;
bool abeRan;
void ABE_Expect(bool condition, string label)
{
    if (!condition) error(strcat("ARCH_EYES_FAIL: ",label));
    abeChecks++;
}
void ABE_Pose(float at)
{
    abeTestPlayer.frame=0;
    abeTestPlayer.frame1time=at;
    skel_build(abeTestPlayer.skeletonindex,abeTestPlayer,abeTestPlayer.modelindex,0,0,0,1);
}
void ABE_Run(void)
{
    float savedClock=cltime;
    abeTestPlayer=spawn(ncPlayer);
    ncPlayer p=abeTestPlayer;
    p.declclass="hero_archstiletto_boss";
    p.health=100;
    p.scale=1.2;
    p.drawmask=0;
    p.drawflags=96;
    p.effects=EF_FULLBRIGHT|EF_NOSHADOW;
    setmodel(p,"models/player/archstiletto_boss.iqm");
    p.skeletonindex=skel_create(p.modelindex);
    p.RenderFXPass();
    ABE_Expect(p.drawflags == 0,"render filters reset scale flags");
    ArchBoss_ApplyRenderScale(p);
    ABE_Expect((p.drawflags & 96) == 96,"boss scale origin restored after render filters");
    p.effects=EF_FULLBRIGHT|EF_NOSHADOW;
    ABE_Pose(0);
    cltime=100;
    clearscene();
    vector f=v_forward,r=v_right,u=v_up;
    ArchBossEyes_Queue(p,p.origin,true);
    DirgeAxeHistory left=(DirgeAxeHistory)p.archEyeLeft;
    DirgeAxeHistory right=(DirgeAxeHistory)p.archEyeRight;
    ABE_Expect(left && right,"two animated eye anchors");
    ABE_Expect(fabs(vlen(left.previousA-right.previousA)-3.96)<0.01,"eye spacing follows 1.2x model scale");
    ABE_Expect(fabs(vlen(left.previousB-left.previousA)-3.456)<0.01,"enlarged trail width follows model scale");
    ABE_Expect(vlen(f-v_forward)+vlen(r-v_right)+vlen(u-v_up)==0,"preserves view basis");
    vector original=left.previousA;
    for (int i=1;i<=30;i++) {
        cltime=100+(float)i/120;
        p.origin=[0,(float)i,0];
        ArchBossEyes_Queue(p,p.origin,true);
    }
    ABE_Expect(left.tick==3007,"history advances at 30Hz");
    ABE_Expect(vlen(left.a[0]-left.a[7])>20,"movement leaves a ribbon");
    ABE_Expect(abeCount==1,"scene queue deduplicates repeated views");
    float tick=left.tick;
    ArchBossEyes_Queue(p,p.origin,true);
    ABE_Expect(left.tick==tick,"same-time view cannot advance history");
    cltime+=0.3;
    ArchBossEyes_Queue(p,p.origin,true);
    ABE_Expect(vlen(left.a[0]-left.a[7])<0.01,"trail drains after movement stops");
    p.origin=[500,0,0];
    ArchBossEyes_Queue(p,p.origin,true);
    left=(DirgeAxeHistory)p.archEyeLeft;
    ABE_Expect(vlen(left.a[0]-left.a[7])<0.01,"teleport resets history");
    p.declclass="hero_archstiletto";
    p.RenderFXPass();
    ArchBoss_ApplyRenderScale(p);
    ABE_Expect((p.drawflags & 96) == 0,"ordinary hero keeps default render scaling");
    ArchBossEyes_Queue(p,p.origin,true);
    ABE_Expect(!p.archEyeLeft && !p.archEyeRight,"role change clears eyes");
    p.declclass="hero_archstiletto_boss";
    ArchBoss_ApplyRenderScale(p);
    clearscene();ArchBossEyes_Queue(p,p.origin,false);
    ABE_Expect(!abeCount && !p.archEyeLeft,"no first-person eye effects");
    ArchBossEyes_Queue(p,p.origin,true);
    p.health=0;ArchBossEyes_Queue(p,p.origin,true);
    ABE_Expect(!p.archEyeLeft && !p.archEyeRight,"death clears eyes");
    p.health=100;
    p.AddVFlags(VFL_FAKESPEC);ArchBossEyes_Queue(p,p.origin,true);
    ABE_Expect(!p.archEyeLeft,"spectator cannot emit");
    p.RemoveVFlags(VFL_FAKESPEC);
    p.origin=[0,0,0];
    ABE_Pose(1.0);
    ArchBossEyes_Queue(p,p.origin,true);
    left=(DirgeAxeHistory)p.archEyeLeft;
    ABE_Expect(vlen(left.previousA-original)>0.05,"eyes follow animated head");
    ArchBossEyes_Clear(p);clearscene();
    cltime=savedClock;
    print(sprintf("ARCH_EYES_PASS: %i native assertions\n",abeChecks));
}

void ABE_Preview(float w,float h)
{
    ncPlayer p=abeTestPlayer;
    float savedClock=cltime;
    drawfill([0,0],[w,h],[0.055,0.06,0.075],1,0);
    for (int col=0;col<3;col++) {
        ArchBossEyes_Clear(p);
        clearscene();
        setproperty(VF_VIEWPORT,[(float)col*w/3,25],[w/3-2,h-27]);
        setproperty(VF_DRAWWORLD,false);
        setproperty(VF_VIEWENTITY,0.0);
        setproperty(VF_FOV,[30,45]);
        setproperty(VF_ORIGIN,[45,-75,25]);
        setproperty(VF_ANGLES,[0,121,0]);
        for (int j=0;j<=32;j++) {
            cltime=200+(float)j/120;
            p.origin=col==2?[0,((float)j-32)*1.8,0]:[0,0,0];
            ABE_Pose((float)j/120);
            if (col) ArchBossEyes_Queue(p,p.origin,true);
        }
        // Compare original and boss materials under identical light and pose.
        if (!col) {
            entity normal=spawn();
            copyentity(p,normal);
            setmodel(normal,"models/player/mhp3_hunter.iqm");
            addentity(normal);remove(normal);
        } else {
            addentity(p);
            ArchBoss_DrawOutline(p);
        }
        renderscene();
        drawstring([(float)col*w/3+8,5],col==0?"Normal":(col==1?"Boss eyes":"Boss moving"),[12,12],[1,1,1],1,0);
    }
    ArchBossEyes_Clear(p);
    cltime=savedClock;
    if (++abeShot==5) localcmd("screenshot arch_boss_eyes_preview.png\n");
    if (abeShot==12) localcmd("quit\n");
}
__wrap void CSQC_UpdateView(float w,float h,float focus)
{
    prior(w,h,focus);
    if (!abeRan) { abeRan=true; ABE_Run(); }
    if (cvar("arch_eyes_test_assertions_only")) { localcmd("quit\n"); return; }
    if (cltime>3) ABE_Preview(w,h);
}
