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
static void MhpStart(ncPlayer p, ncWeaponBaseMelee w) {
    p.m_timeUntilNextAttack = 0;
    p.m_heroGuardState = 0;
    p.health = 20;
    p.gflags = 0;
    w.owner = p;
    p.m_activeWeapon = w;
    w.PrimaryAttack();
}
static void MhpRun(void) {
    float savedTime = time;
    time = 32;
    ncPlayer p = spawn(ncPlayer);
    p.declclass = "hero_archstiletto";
    p.health = 20;
    p.origin = '256 256 3072';
    p.v_angle = '0 0 0';
    precache_model("models/player/mhp3_hunter.iqm");
    setmodel(p, "models/player/mhp3_hunter.iqm");
    MhpExpect(frameforname(p.modelindex,"weapon_11_015") == 2, "primary IQM index");
    MhpExpect(frameforname(p.modelindex,"weapon_11_018") == 3, "melee IQM index");
    MhpExpect(fabs(frameduration(p.modelindex,2)-1.75) < 0.001, "primary duration at 60 FPS");
    MhpExpect(fabs(frameduration(p.modelindex,3)-77.0/60.0) < 0.001, "melee duration at 60 FPS");
    ncWeaponBaseMelee w = spawn(ncWeaponBaseMelee);
    w.declclass = w.classname = "weapon_archstiletto";
    MhpStart(p,w);
    MhpExpect(p.anim_top == 2 && p.anim_top_delay > 1.7, "primary starts full clip");
    MhpExpect(w.m_meleeSweepTagA > 0 && w.m_meleeSweepTagB > 0, "primary sockets exported");
    MhpExpect(fabs(p.m_timeUntilNextAttack-1.75) < 0.001, "recovery locks attacks");
    p.anim_bottom = 1;
    p.anim_top_time = 32.0/60.0;
    p.UpdatePlayerAnimation_Skeletal(0);
    MhpExpect(p.frame == 2, "full-body attack replaces gait");
    vector actual = gettaginfo(p,w.m_meleeSweepTagA);
    vector reference = MhpSocket(p,2,32.0/60.0,"axe_head_a");
    MhpExpect(vlen(actual-reference) < 0.01, "render skeleton and server sample agree");
    float began = w.m_meleeSweepStart;
    time += 0.1;
    w.PrimaryAttack();
    MhpExpect(w.m_meleeSweepStart == began, "holding fire cannot restart recovery");
    vector hit = (MhpSocket(p,2,32.0/60.0,"axe_head_a") + MhpSocket(p,2,32.0/60.0,"axe_head_b"))*0.5;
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
    MhpTarget second = MhpVictim((MhpSocket(p,2,35.0/60.0,"axe_head_a")+MhpSocket(p,2,35.0/60.0,"axe_head_b"))*0.5);
    time += 0.72; w._MeleeSweepThink();
    MhpExpect(target.hits == 1 && second.hits == 1, "cleave without repeated damage");
    target.Destroy();second.Destroy();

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
    MhpExpect(p.anim_top == 3, "ALT melee selects 018 independently");
    MhpExpect(fabs(w.m_meleeSweepRadius-18)<0.001, "pommel damage sweep uses enlarged hull");
    MhpExpect(fabs(p.MeleeGestureSpeed(3)-1.5)<0.001, "ALT animation runs at 1.5x");
    MhpExpect(fabs(p.anim_top_delay-77.0/90.0)<0.001, "ALT gesture ends with recovery");
    MhpExpect(fabs(p.m_timeUntilNextAttack-77.0/90.0)<0.001, "ALT recovery duration");
    p.anim_top_time=18.0/90.0;
    p.UpdatePlayerAnimation_Skeletal(0);
    MhpExpect(fabs(p.frame1time-18.0/60.0)<0.001, "ALT visible pose follows accelerated damage clock");
    p.anim_top_time=0;
    hit=(MhpSocket(p,3,18.0/60.0,"axe_pommel_a")+MhpSocket(p,3,18.0/60.0,"axe_pommel_b"))*0.5;
    print(sprintf("MHP3_ATTACKS_SAMPLE pommel=%v\n",hit-p.origin));
    target=MhpVictim(hit);
    traceline(p.origin+'0 0 20',hit,MOVE_NOMONSTERS,p);
    print(sprintf("MHP3_ATTACKS_POMMEL wall=%g solid=%g tags=%g,%g window=%g..%g\n",trace_fraction,trace_startsolid,w.m_meleeSweepTagA,w.m_meleeSweepTagB,w.m_meleeSweepSample,w.m_meleeSweepEnd));
    tracebox(hit,'-5 -5 -5','5 5 5',hit,MOVE_NORMAL,p);
    print(sprintf("MHP3_ATTACKS_OVERLAP frac=%g start=%g all=%g ent=%d target=%d\n",trace_fraction,trace_startsolid,trace_allsolid,num_for_edict(trace_ent),num_for_edict(target)));
    time+=0.27;w._MeleeSweepThink();
    print(sprintf("MHP3_ATTACKS_POMMEL hits=%i samples=%g previous=%v owner=%d guard=%g\n",target.hits,w.m_meleeSweepSample,w.m_meleeSweepPreviousA-p.origin,num_for_edict(w.owner),p.m_heroGuardState));
    MhpExpect(target.hits==1, "pommel initial overlap hits once during thrust window");
    MhpExpect(w.nextthink==0, "melee window closes");
    target.Destroy();w.Destroy();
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
