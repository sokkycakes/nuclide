/* Native FTE regression: actual IQM sockets, attack code, and collision traces. */
int mhpChecks;
class MhpTarget:ncSurfacePropEntity {
    int hits;
    virtual void Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos);
};
void MhpTarget::Damage(entity inflictor, entity attacker, ncDict decl, float scale, vector dir, vector pos) {
    hits++;
    health -= decl.GetFloat("damage") * scale;
}
static void MhpExpect(bool result, string label) {
    if (!result) error(strcat("MHP3_ATTACKS_FAIL: ", label));
    mhpChecks++;
}
static vector MhpSocket(ncPlayer p, float animation, float at, string bone) {
    entity proxy = spawn();
    proxy.modelindex = p.modelindex;
    proxy.origin = p.origin;
    proxy.angles = [0,p.v_angle[1],0];
    proxy.frame = animation;
    proxy.frame1time = at;
    vector point = gettaginfo(proxy, gettagindex(proxy, bone));
    remove(proxy);
    return point;
}
static MhpTarget MhpVictim(vector pos) {
    MhpTarget target = spawn(MhpTarget);
    target.health = 20;
    target.MakeVulnerable();
    target.solid = SOLID_BBOX;
    setsize(target, '-6 -6 -6', '6 6 6');
    setorigin(target, pos);
    return target;
}
/* Attack while the previous gesture still has `recovering` seconds left
 * (> 0 chains Arch's Wild Swing; no frames run here to count it down). */
static void MhpAttackAt(ncPlayer p, ncWeaponBaseMelee w, float recovering) {
    p.anim_top_delay = recovering;
    p.m_timeUntilNextAttack = 0;
    p.m_heroGuardState = 0;
    p.health = 20;
    p.gflags = 0;
    w.owner = p;
    p.m_activeWeapon = w;
    w.PrimaryAttack();
}
static void MhpStart(ncPlayer p, ncWeaponBaseMelee w) {
    MhpAttackAt(p, w, 0);
}
static void MhpRun(void) {
    float savedTime = time;
    time = 32;
    ncPlayer p = spawn(ncPlayer);
    p.declclass = "hero_archstiletto";
    p.health = 20;
    p.movetype = MOVETYPE_WALK; /* MOVETYPE_NONE is a Freeze Tag statue */
    p.origin = '256 256 3072';
    p.v_angle = '0 0 0';
    precache_model("models/player/mhp3_hunter.iqm");
    setmodel(p, "models/player/mhp3_hunter.iqm");
    float ws = frameforname(p.modelindex,"Arch_WildSwing");
    MhpExpect(ws > 3, "primary IQM index");
    MhpExpect(frameforname(p.modelindex,"weapon_11_018") == 3, "melee IQM index");
    MhpExpect(fabs(frameduration(p.modelindex,ws)-88.0/60.0) < 0.001, "primary duration at 60 FPS");
    MhpExpect(fabs(frameduration(p.modelindex,3)-77.0/60.0) < 0.001, "melee duration at 60 FPS");
    ncWeaponBaseMelee w = spawn(ncWeaponBaseMelee);
    w.declclass = w.classname = "weapon_archstiletto";
    MhpStart(p,w);
    MhpExpect(p.anim_top == ws && p.anim_top_delay > 1.25, "primary starts full clip");
    MhpExpect(w.m_meleeSweepTagA > 0 && w.m_meleeSweepTagB > 0, "primary sockets exported");
    MhpExpect(fabs(p.m_timeUntilNextAttack-0.95) < 0.001, "recovery locks attacks");
    p.anim_bottom = 1;
    p.anim_top_time = 27.0/60.0;
    p.UpdatePlayerAnimation_Skeletal(0);
    MhpExpect(p.frame == ws, "full-body attack replaces gait");
    vector actual = gettaginfo(p,w.m_meleeSweepTagA);
    vector reference = MhpSocket(p,ws,27.0/60.0,"axe_head_a");
    MhpExpect(vlen(actual-reference) < 0.01, "render skeleton and server sample agree");
    float began = w.m_meleeSweepStart;
    time += 0.1;
    w.PrimaryAttack();
    MhpExpect(w.m_meleeSweepStart == began, "holding fire cannot restart recovery");
    vector hit = (MhpSocket(p,ws,27.0/60.0,"axe_head_a") + MhpSocket(p,ws,27.0/60.0,"axe_head_b"))*0.5;
    print(sprintf("MHP3_ATTACKS_SAMPLE primary=%v\n", hit-p.origin));
    MhpTarget target = MhpVictim(hit);
    time = began+0.2;
    w._MeleeSweepThink();
    MhpExpect(target.hits == 0, "windup cannot damage");
    time = began+0.72;
    w._MeleeSweepThink();
    MhpExpect(target.hits == 1 && target.health == 18, "late tick sweeps active interval exactly once");
    MhpExpect(w.nextthink == 0, "no damage callback during recovery");
    target.Destroy();

    /* BSP-solid occluder must block a swept hit, even if the blade appears
     * beyond it. A test box with SOLID_BSP uses the engine's box hull. */
    entity wall = spawn();wall.solid=SOLID_BSP;
    setsize(wall,'-4 -80 -80','4 80 80');
    setorigin(wall,p.origin+'35 0 0');
    target=MhpVictim(p.origin+'70 0 0');
    w.m_meleeSweepHitCount=0;
    w._MeleeSweepTrace(p.origin+'70 -30 0',p.origin+'70 30 0',5);
    MhpExpect(target.hits==0,"wall blocks weapon beyond it");
    remove(wall);
    w._MeleeSweepTrace(p.origin+'70 -30 0',p.origin+'70 30 0',5);
    MhpExpect(target.hits==1,"same trace hits when wall is removed");
    target.Destroy();

    /* Two targets on different parts of the arc both receive one hit. */
    time = 36; MhpStart(p,w);
    target = MhpVictim(hit);
    MhpTarget second = MhpVictim((MhpSocket(p,ws,31.0/60.0,"axe_head_a")+MhpSocket(p,ws,31.0/60.0,"axe_head_b"))*0.5);
    time += 0.72; w._MeleeSweepThink();
    MhpExpect(target.hits == 1 && second.hits == 1, "cleave without repeated damage");
    target.Destroy();second.Destroy();

    /* Wild Swing chain: attacking again while a swing recovers alternates
     * sides; after the swing has ended it opens over the left again. */
    float chainR = frameforname(p.modelindex,"Arch_WildSwing_Chain_R");
    float chainL = frameforname(p.modelindex,"Arch_WildSwing_Chain_L");
    MhpExpect(chainR > ws && chainL > ws, "chain clips exported");
    time = 38; MhpStart(p,w);
    MhpExpect(p.anim_top == ws, "first swing opens over the left");
    MhpAttackAt(p,w,0.45);
    MhpExpect(p.anim_top == chainR, "second swing mirrors over the right");
    MhpAttackAt(p,w,0.45);
    MhpExpect(p.anim_top == chainL, "third swing comes back over the left");
    MhpAttackAt(p,w,0.45);
    MhpExpect(p.anim_top == chainR, "chain keeps alternating");
    MhpAttackAt(p,w,-0.1);
    MhpExpect(p.anim_top == ws, "after recovery it starts over");
    /* Chained swings hit in the same window. */
    MhpAttackAt(p,w,0.45);
    vector hitR = (MhpSocket(p,chainR,27.0/60.0,"axe_head_a") + MhpSocket(p,chainR,27.0/60.0,"axe_head_b"))*0.5;
    target = MhpVictim(hitR);
    began = w.m_meleeSweepStart;
    time = began+0.2; w._MeleeSweepThink();
    MhpExpect(target.hits == 0, "chained windup cannot damage");
    time = began+0.72; w._MeleeSweepThink();
    MhpExpect(target.hits == 1, "chained swing sweeps its active window");
    target.Destroy();

    time = 40;MhpStart(p,w);target=MhpVictim(hit);p.health=0;
    time += 0.6;w._MeleeSweepThink();
    MhpExpect(target.hits == 0 && w.nextthink == 0, "death cancels scheduled damage");
    target.Destroy();
    time = 44;MhpStart(p,w);target=MhpVictim(hit);p.m_heroGuardState=1;
    time += 0.6;w._MeleeSweepThink();
    MhpExpect(target.hits == 0 && w.nextthink == 0, "guard cancels scheduled damage");
    target.Destroy();
    time = 48;MhpStart(p,w);target=MhpVictim(hit);w.owner=world;
    time += 0.6;w._MeleeSweepThink();
    MhpExpect(target.hits == 0 && w.nextthink == 0, "owner loss cancels scheduled damage");
    target.Destroy();
    time = 50;MhpStart(p,w);target=MhpVictim(hit);w.m_viewModel=1;p.m_activeWeapon=__NULL__;
    time += 0.6;w._MeleeSweepThink();
    MhpExpect(target.hits==0 && w.nextthink==0,"held weapon switch cancels scheduled damage");
    target.Destroy();w.Destroy();

    time = 52;
    w=spawn(ncWeaponBaseMelee);w.declclass=w.classname="hero_archstiletto_melee";
    MhpStart(p,w);
    float claw = frameforname(p.modelindex,"Arch_Claw");
    MhpExpect(claw > 3 && p.anim_top == claw, "ALT melee plays the claw");
    MhpExpect(w.m_meleeSweepTagA > 0 && w.m_meleeSweepTagB > 0, "claw sockets exported");
    MhpExpect(fabs(p.MeleeGestureSpeed(claw)-1)<0.001, "claw runs in real time");
    MhpExpect(fabs(p.m_timeUntilNextAttack-77.0/90.0)<0.001, "ALT recovery duration");
    MhpExpect(p.anim_top_delay <= 77.0/90.0, "claw ends within recovery");
    /* The axe stays in the right hand for the whole claw. */
    float grip = vlen(MhpSocket(p,claw,0,"axe_pommel_a")-MhpSocket(p,claw,0,"AR-03"));
    for (float g = 0; g < 0.7; g += 0.05)
        MhpExpect(fabs(vlen(MhpSocket(p,claw,g,"axe_pommel_a")-MhpSocket(p,claw,g,"AR-03"))-grip)<0.5, "axe stays in right hand");
    w.Destroy();

    /* Player-sized targets: touching, at range, at range crouched, behind,
     * and beyond reach. */
    vector at[5] = {[34,0,0],[90,0,0],[90,0,-18],[-50,0,0],[125,0,0]};
    float half[5] = {36,36,18,36,36};
    float expected[5] = {1,1,1,0,0};
    for (int c = 0; c < 5; c++) {
        time += 4;
        w=spawn(ncWeaponBaseMelee);w.declclass=w.classname="hero_archstiletto_melee";
        MhpStart(p,w);
        target=MhpVictim(p.origin+at[c]);
        setsize(target,[-16,-16,-half[c]],[16,16,half[c]]);
        float start=time;
        time=start+0.15;w._MeleeSweepThink();
        MhpExpect(target.hits==0, "claw wind-up cannot damage");
        for (float k=0.18;k<0.3;k+=0.02) {time=start+k;w._MeleeSweepThink();}
        print(sprintf("MHP3_ATTACKS_CLAW at=%v hits=%i swept=%v sample=%g\n",at[c],target.hits,w.m_meleeSweepPreviousA-p.origin,w.m_meleeSweepSample));
        MhpExpect(target.hits==expected[c], sprintf("claw case %i", c));
        MhpExpect(w.nextthink==0, "melee window closes");
        target.Destroy();w.Destroy();
    }
    if (p.skeletonindex) skel_delete(p.skeletonindex);
    p.skeletonindex=0;p.Destroy();time=savedTime;
    print(sprintf("MHP3_ATTACKS_PASS: %i native assertions\n",mhpChecks));
    localcmd("quit\n");
}
bool mhpRan;
__wrap void StartFrame(void) {
    prior();
    if (!mhpRan && time>2) {mhpRan=true;MhpRun();}
}
