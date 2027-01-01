/* ArchStiletto's charge stance, dash, flurry, grab and Doom Counter
 * (sokky, 2026-12-31). Insert before #endlist in base/src/server/progs.src;
 * prints ARCH_CHARGE_PASS. Every scenario has its own lane. Commands are
 * run by hand: AC_Step is one frame of Player.qc's order. */
int acChecks, acFails, acStage;
float acStart;
float acLane;
void AC(bool ok, string label) {
    acChecks++;
    if (!ok) { acFails++; print(strcat("ARCH_CHARGE_FAIL: ", label, "\n")); }
}
/* Stacks live in userinfo, which needs a real client slot. */
bool acReal;
ncPlayer acSlot[2];
void ACSlots(void) {
    entity oldSelf = self;
    for (int i = 0i; i < 2i; i++) {
        self = spawnclient();
        ClientConnect();
        acSlot[i] = (ncPlayer)self;
    }
    self = oldSelf;
    acReal = true;
}
ncPlayer ACPlayer(string hero, vector at, float yaw) {
    ncPlayer pl = acReal ? acSlot[(hero == "hero_archstiletto") ? 0i : 1i] : spawn(ncPlayer);
    if (acReal) {
        ArchCharge_Respawn(pl);
        Stiletto_Combat_Respawn(pl);
        pl.deadflag = 0;
        pl.takedamage = DAMAGE_YES;
        pl.m_nuclideFlags = 0;
    }
    pl.classname = "player";
    pl.declclass = hero;
    pl.flags |= FL_CLIENT;
    pl.health = pl.max_health = 100;
    pl.SetMovetype(MOVETYPE_WALK);
    pl.SetSolid(SOLID_SLIDEBOX);
    pl.MakeVulnerable();
    if (hero == "hero_archstiletto") {
        pl.SetModel("models/player/mhp3_hunter.iqm");
    }
    setsize(pl, '-16 -16 -24', '16 16 32');
    setorigin(pl, at);
    pl.v_angle = pl.angles = [0, yaw, 0];
    pl.velocity = '0 0 0';
    pl.flags |= FL_ONGROUND;
    pl.nextthink = 0;
    return pl;
}
ncPlayer acArch, acFoe;
/* a fresh pair: Arch looking +x, a Collier dist ahead looking back */
void ACPair(float dist) {
    vector at = [2000, -4000 + acLane * 300, 6000];
    acLane++;
    acArch = ACPlayer("hero_archstiletto", at, 0);
    acFoe = ACPlayer("hero_collier", at + [dist, 0, 0], 180);
    acArch.team = 1; acFoe.team = 2;
    ncWeapon axe = (ncWeapon)EntityDef_CreateClassname("weapon_archstiletto");
    axe.SetOwner(acArch);
    acArch.m_activeWeapon = axe;
    userinfo.SetString(acArch, ARCHGRAB_STACKKEY, "");
}
/* returns the buttons the weapon code would see */
int AC_Step(ncPlayer pl, int buttons, float dt) {
    int out;
    input_timelength = dt;
    input_buttons = buttons;
    vector move = input_movevalues;
    ArchCharge_PreMove(pl);
    ArchCharge_PostMove(pl);
    input_buttons = buttons;
    input_movevalues = move;
    out = ArchCharge_FilterPrimary(pl, buttons, true);
    pl.m_timeUntilNextAttack = max(0, pl.m_timeUntilNextAttack - dt);
    pl.anim_top_delay = max(0, pl.anim_top_delay - dt);
    pl.m_stilettoLungeCooldown = max(0, pl.m_stilettoLungeCooldown - dt);
    ArchCharge_EndFrame(pl);
    pl.m_stilettoPrevButtons = buttons;
    return out;
}
int AC_Hold(ncPlayer pl, int buttons, float secs) {
    int seen = 0i;
    for (float t = 0; t < secs - 0.001; t += 0.05) seen |= AC_Step(pl, buttons, 0.05);
    return seen;
}
void AC_Hit(ncPlayer victim, ncPlayer from, bool melee, string extra) {
    ncDict d = spawn(ncDict);
    d.AddKey("damage", "10");
    d.AddKey("weapon", melee ? "hero_collier_melee" : "weapon_collier_sidearm");
    if (melee) d.AddKey("melee", "1");
    if (STRING_SET(extra)) d.AddKey(extra, "1");
    victim.m_stilettoInvulnEnd = 0;
    victim.m_archLastHit = 0;
    victim.Damage(from, from, d, 1.0, normalize(victim.origin - from.origin), victim.origin);
    remove(d);
}
void ACStance(float dist) {
    ACPair(dist);
    AC_Hold(acArch, INPUT_PRIMARY, 1.1);
}
void AC_Guard(ncPlayer pl) {
    pl.m_heroGuardHeld = true;
    pl.m_heroGuardExpire = time + 5;
    pl.m_heroGuardState = HERO_GUARD_HELD;
    pl.m_heroGuardParryEnd = 0;
    pl.m_heroGuardHP = pl.m_heroGuardHPMax = 3;
    pl.m_heroGrooveType = HERO_GROOVE_EX;
}
void AC_GrabNow(void) {
    acArch.m_archGrabHits = ARCHCHARGE_GRAB_HITS;
    acArch.m_archMove = ARCHMOVE_CHARGE;
    acArch.m_archMoveTime = 1.2;
    ArchCharge_ToolPress(acArch);
    AC_Step(acArch, 0i, 0.02);
}
/* the rest of a grab without the mini game */
void AC_Slam(void) {
    acArch.m_grabBeatEnd = time;
    ArchGrab_Tick(acArch, acArch);
}
/* on to the next beat, if there is one */
void AC_SkipGap(void) {
    if (acArch.m_archMove != ARCHMOVE_HOLD || !(acArch.m_grabInfo & GRABINFO_GAP)) return;
    acArch.m_grabBeatEnd = time;
    ArchGrab_Tick(acArch, acFoe);
}
void AC_Beat(int archPick, int preyPick) {
    acArch.m_grabPick = archPick; acFoe.m_grabPick = preyPick;
    acArch.m_grabBeatEnd = time;
    ArchGrab_Tick(acArch, acFoe);
    AC_SkipGap();
}
int AC_Dir(int info, int skip) {
    for (int d = 1i; d <= 4i; d++) if (d != skip && (GRABINFO_MASK(info) & (1i << (d - 1i)))) return d;
    return 0i;
}
/* both pick, never the same: he wins and the slam starts */
void AC_WinGame(void) {
    for (int i = 0i; i < 9i && acArch.m_archMove == ARCHMOVE_HOLD && !(acArch.m_grabInfo & GRABINFO_CHOKE); i++) {
        int one = AC_Dir(acArch.m_grabInfo, 0i);
        AC_Beat(one, AC_Dir(acArch.m_grabInfo, one));
    }
}
/* a grab that leaves Doom */
void AC_DoomNow(void) { AC_GrabNow(); AC_WinGame(); AC_Slam(); }
int AC_Count(int mask) { int n = 0i; for (int b = 0i; b < 4i; b++) if (mask & (1i << b)) n++; return n; }
int AC_Stacks(void) { return userinfo.GetInteger(acArch, ARCHGRAB_STACKKEY); }

void AC_Tiers(void) {
    int seen;
    ACPair(400);
    seen = AC_Hold(acArch, INPUT_PRIMARY, 0.1);
    AC(!(seen & INPUT_PRIMARY), "a press is held back while it charges");
    seen = AC_Step(acArch, 0i, 0.02);
    AC((seen & INPUT_PRIMARY) && acArch.m_archMove == ARCHMOVE_NONE, "a tap comes out as one normal press");
    AC(!(AC_Step(acArch, 0i, 0.02) & INPUT_PRIMARY), "for one command only");

    ACPair(400); AC_Hold(acArch, INPUT_PRIMARY, 0.4); AC_Step(acArch, 0i, 0.02);
    AC(acArch.m_archMove == ARCHMOVE_THRUST, "0.4 s is the thrust");
    AC(acArch.anim_top == frameforname(acArch.modelindex, "Arch_Thrust") && acArch.anim_top > 0, "with its clip");
    acArch.velocity = '0 0 0'; AC_Hold(acArch, 0i, 0.2);
    AC(acArch.velocity[0] > 500, sprintf("the thrust steps in (%g)", acArch.velocity[0]));
    AC_Hold(acArch, 0i, 1);
    AC(acArch.m_archMove == ARCHMOVE_NONE, "and ends");

    ACPair(400); AC_Hold(acArch, INPUT_PRIMARY, 0.8); AC_Step(acArch, 0i, 0.02);
    AC(acArch.m_archMove == ARCHMOVE_SPIN, "0.8 s is the circular swing");
    AC(!ArchCharge_Armored(acArch, true), "no armor in the swing");
    ACPair(400); AC_Hold(acArch, INPUT_PRIMARY, 6);
    AC(ArchCharge_InStance(acArch), "the charge holds for as long as he likes");
    AC_Step(acArch, 0i, 0.02);
    AC(acArch.m_archMove == ARCHMOVE_SPIN, "a full charge is the same circular swing");
}

void AC_Armor(void) {
    ACPair(100); AC_Hold(acArch, INPUT_PRIMARY, 0.6);
    AC_Hit(acArch, acFoe, false, "");
    AC(acArch.health == 90, sprintf("no armor before a second (%g)", acArch.health));

    ACStance(100);
    for (int i = 0; i < 8; i++) AC_Hit(acArch, acFoe, false, "");
    AC(acArch.health == 100 && acArch.m_archMove == ARCHMOVE_CHARGE, "front shots are free, any number");
    AC(ArchCharge_GrabReady(acArch), "5 hits unlock the grab");

    ACStance(100);
    AC_Hit(acArch, acFoe, true, ""); AC_Hit(acArch, acFoe, true, "");
    AC(acArch.health == 100 && acArch.m_archMove == ARCHMOVE_CHARGE, "two melee hits hold");
    AC_Hit(acArch, acFoe, true, "");
    AC(acArch.health == 100 && acArch.m_archMove == ARCHMOVE_STUMBLE, "the third knocks him out unhurt");
    acArch.velocity = '0 0 0'; AC_Step(acArch, INPUT_PRIMARY, 0.05);
    AC(acArch.velocity[0] < -200, sprintf("he stumbles away from it (%v)", acArch.velocity));

    ACStance(-100);
    AC_Hit(acArch, acFoe, false, ""); AC_Hit(acArch, acFoe, false, "");
    AC(acArch.m_archMove == ARCHMOVE_CHARGE, "two shots in the back hold");
    AC_Hit(acArch, acFoe, false, "");
    AC(acArch.m_archMove == ARCHMOVE_STUMBLE && acArch.health == 100, "the third breaks it");
    acArch.velocity = '0 0 0'; AC_Step(acArch, 0i, 0.05);
    AC(acArch.velocity[0] > 200, "stumbling forward");

    /* a blast counts by where it went off, not where the shooter stands */
    ACStance(100);
    for (int j = 0; j < 3; j++) {
        ncDict d = spawn(ncDict);
        d.AddKey("damage", "10");
        d.AddKey("blastOrigin", vtos(acArch.origin - '60 0 0'));
        acArch.m_archLastHit = 0;
        acArch.Damage(acFoe, acFoe, d, 1.0, '1 0 0', acArch.origin);
        remove(d);
    }
    AC(acArch.m_archMove == ARCHMOVE_STUMBLE && acArch.health == 100, "three blasts behind him break it");

    ACStance(-60);
    AC_Hit(acArch, acFoe, true, "backstab");
    AC(acArch.m_archMove == ARCHMOVE_STUMBLE && acArch.health == 100, "a backstab only staggers");
}

void AC_Cancels(void) {
    ACStance(400);
    AC_Step(acArch, INPUT_PRIMARY | INPUT_JUMP, 0.02);
    AC(acArch.m_archMove == ARCHMOVE_CANCEL, "jump lets go, long recovery");
    AC_Hold(acArch, INPUT_PRIMARY, 0.8);
    AC(acArch.m_archMove == ARCHMOVE_CANCEL, "still recovering at 0.8 s");
    AC_Hold(acArch, INPUT_PRIMARY, 0.6);
    AC(acArch.m_archMove == ARCHMOVE_NONE, "then free, and a held button does not charge again");
    AC_Step(acArch, 0i, 0.02); AC_Step(acArch, INPUT_PRIMARY, 0.02);
    AC(acArch.m_archMove == ARCHMOVE_CHARGE, "a new press does");

    ACStance(100);
    AC_Hit(acArch, acFoe, false, "");
    AC_Hold(acArch, INPUT_PRIMARY, 1.4);
    HeroActions_SetGuardHeld(acArch, true);
    AC(acArch.m_archMove == ARCHMOVE_CANCEL_QUICK, "guard 1.4 s after a hit is quick");
    AC(acArch.m_heroGuardState == HERO_GUARD_OFF, "and only lets go");
    AC_Hold(acArch, 0i, 0.3);
    AC(acArch.m_archMove == ARCHMOVE_NONE, "quick is over in 0.3 s");

    ACStance(100);
    AC_Hit(acArch, acFoe, false, "");
    AC_Hold(acArch, INPUT_PRIMARY, 1.8);
    HeroActions_SetGuardHeld(acArch, true);
    AC(acArch.m_archMove == ARCHMOVE_CANCEL, "guard 1.8 s after a hit is long");
}

void AC_Dash(void) {
    ACPair(600);
    AC(ArchCharge_ToolPress(acArch) && acArch.m_archMove == ARCHMOVE_DASH, "standing right click charges");
    acArch.velocity = '0 0 0'; AC_Step(acArch, 0i, 0.05);
    AC(fabs(acArch.velocity[0] - ARCHDASH_SPEED) < 1, "at a set speed");
    AC_Hit(acArch, acFoe, false, ""); AC_Hit(acArch, acFoe, true, "");
    AC(acArch.health == 100 && acArch.m_archMove == ARCHMOVE_DASH, "armored");
    AC_Hold(acArch, 0i, 0.35);
    AC_Step(acArch, 0i, 0.02);
    AC(vlen(acArch.velocity) < 1, sprintf("and keeps no momentum (%v)", acArch.velocity));

    ACPair(44);
    ArchCharge_ToolPress(acArch); AC_Step(acArch, 0i, 0.05);
    AC(acFoe.health == 99, sprintf("it hits what it runs into (%g)", acFoe.health));
    AC(AC_Stacks() == 0i, "but is no axe hit");

    ACPair(600); acArch.m_nuclideFlags |= VFL_CROUCHING;
    AC(!ArchCharge_ToolPress(acArch), "crouching leaves right click to the charged lunge");
}

void AC_Flurry(void) {
    ACPair(600); AC_Hold(acArch, INPUT_PRIMARY, 0.4);
    ArchCharge_ToolPress(acArch);
    AC(acArch.m_archMove == ARCHMOVE_FLURRY, "right click while charging is the flurry");
    AC_Hold(acArch, 0i, 0.4);
    AC_Hit(acArch, acFoe, true, "");
    AC(acArch.health == 100 && acArch.m_archMove == ARCHMOVE_FLURRY, "armored at 0.4 s");
    AC_Hold(acArch, 0i, 0.3);
    AC_Hit(acArch, acFoe, false, "");
    AC(acArch.health == 100, "no bullet damage at 0.7 s");
    AC_Hit(acArch, acFoe, true, "");
    AC(acArch.health == 90 && acArch.m_archMove == ARCHMOVE_FLURRY, "melee hurts by then but does not stop it");
}

void AC_Doom(void) {
    /* first grab: Doom */
    ACPair(50); AC_GrabNow();
    AC(acArch.m_archMove == ARCHMOVE_HOLD && acFoe.m_archMove == ARCHMOVE_GRABBED && acFoe.m_doomInfo == 0i,
        "the first grab holds them before anything else");
    AC((acFoe.m_nuclideFlags & VFL_FROZEN) && acFoe.origin[2] > acArch.origin[2] + 8, "lifted and frozen");
    AC(!(acArch.m_grabInfo & GRABINFO_CHOKE) && AC_Count(GRABINFO_MASK(acArch.m_grabInfo)) == 4i, "no stacks: the mini game with four directions");
    AC_WinGame();
    AC((acArch.m_grabInfo & GRABINFO_CHOKE) && acFoe.m_archMove == ARCHMOVE_GRABBED && acFoe.health == 100, "winning it starts the slam");
    acArch.m_grabBeatEnd = time + ARCHGRAB_SLAM * 0.25; ArchGrab_Tick(acArch, acArch); ArchGrab_Tick(acArch, acArch);
    AC(acFoe.origin[2] < acArch.origin[2] + ARCHGRAB_HOLD_UP * 0.5 && acFoe.origin[2] >= acArch.origin[2] && acFoe.m_doomInfo == 0i, "then slams them down");
    AC_Slam();
    AC(acFoe.m_archMove == ARCHMOVE_NONE && !(acFoe.m_nuclideFlags & VFL_FROZEN) && acFoe.solid != SOLID_NOT, "and lets go");
    AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 10i && acFoe.health == 100, "the slam dooms at 10");
    AC(acFoe.m_stilettoPunishState == STILETTO_PUNISH_DOOMSLAM && Stiletto_Combat_IsFullyStunned(acFoe), "and stuns");
    acFoe.AddFlags(FL_ONGROUND); acFoe.m_heroGuardHP = 1; Stiletto_Combat_PostMove(acFoe);
    AC(fabs(acFoe.m_stilettoPunishTime - 1.7) < 0.001, sprintf("for 1.7 s (%g)", acFoe.m_stilettoPunishTime));
    input_timelength = 1.65; Stiletto_Combat_PostMove(acFoe);
    AC(Stiletto_Combat_IsFullyStunned(acFoe), "still stunned at 1.65 s");
    input_timelength = 0.06; Stiletto_Combat_PostMove(acFoe);
    AC(!Stiletto_Combat_IsFullyStunned(acFoe) && acFoe.m_heroGuardHP == 1, "free after 1.7 s, no Guard refill");
    AC(AC_Stacks() == 1i && acArch.m_archMove == ARCHMOVE_NONE, "adds a stack");
    AC_Step(acFoe, 0i, 0.02);
    acFoe.Event_FireWeapon();
    AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 10i, "a shot up close costs nothing");
    setorigin(acFoe, acArch.origin + '900 0 0'); AC_Step(acFoe, 0i, 0.02);
    acFoe.Event_FireWeapon(); acFoe.Event_FireWeapon();
    AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 8i, "each shot far away ticks");
    AC(ArchDoom_Rate(300) == 0 && ArchDoom_Rate(1500) > ArchDoom_Rate(700), "farther drains faster");
    setorigin(acFoe, acArch.origin + '60 0 0');
    acFoe.v_angle = '0 180 0';
    AC_Guard(acArch); AC_Hit(acArch, acFoe, true, "");
    AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 9i, "a hit on his Guard rewinds one");
    AC(acArch.m_archGrabWindow > 1, "and arms his grab");
    AC(ArchCharge_ToolPress(acArch) && acArch.m_archMove == ARCHMOVE_GRAB
        && acArch.m_heroGuardState == HERO_GUARD_OFF, "right click goes from Guard into the grab");
    ArchCharge_Clear(acArch);
    Stiletto_Combat_GuardBreak(acArch);
    AC(acFoe.m_doomInfo == 0i, "a Guard Break removes Doom");

    /* runs out */
    ACPair(50); AC_DoomNow();
    setorigin(acFoe, acArch.origin + '2500 0 0');
    AC_Hold(acFoe, 0i, 8);
    AC(acFoe.health == 100 && ARCHDOOM_COUNT(acFoe.m_doomInfo) == 2i,
        sprintf("8 s far away takes 8 (%i left)", ARCHDOOM_COUNT(acFoe.m_doomInfo)));
    AC_Hold(acFoe, 0i, 2.2);
    AC(acFoe.health <= 0, "zero kills");

    /* again while doomed */
    ACPair(50); AC_DoomNow(); setorigin(acFoe, acArch.origin + '50 0 0'); AC_GrabNow();
    AC(acFoe.health > 0 && acFoe.m_archMove == ARCHMOVE_GRABBED && (acArch.m_grabInfo & GRABINFO_CHOKE), "a second grab holds them, no mini game");
    AC_Slam();
    AC(acFoe.health <= 0, sprintf("a second grab while doomed kills (%g)", acFoe.health));
}

void AC_Game(void) {
    /* five beats, one fewer per stack, at least one */
    for (int bs = 0i; bs <= 5i; bs++) {
        ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, bs); AC_GrabNow();
        int played = 0i;
        while (played < 9i && acArch.m_archMove == ARCHMOVE_HOLD && !(acArch.m_grabInfo & GRABINFO_CHOKE)) {
            int bd = AC_Dir(acArch.m_grabInfo, 0i);
            AC_Beat(bd, AC_Dir(acArch.m_grabInfo, bd)); played++;
        }
        AC(played == ((bs < 5i) ? 5i - bs : 1i), sprintf("%i stacks: %i beats", bs, played));
        AC_Slam();
        AC((acFoe.health <= 0) == (bs >= 3i), "kills from three stacks on");
        ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, bs); AC_GrabNow();
        for (int bl = 1i; bl < played; bl++) { int be = AC_Dir(acArch.m_grabInfo, 0i); AC_Beat(be, AC_Dir(acArch.m_grabInfo, be)); }
        int bm = AC_Dir(acArch.m_grabInfo, 0i); AC_Beat(bm, bm);
        AC(acFoe.m_archMove == ARCHMOVE_NONE && acFoe.health == 100, "matching on the last beat still escapes");
        /* and from three stacks on it leaves Doom (sokky, 2027-01-01) */
        int want = (bs < 3i) ? 0i : ((bs == 3i) ? 10i : 6i);
        AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == want, sprintf("escape at %i stacks: Doom %i, want %i", bs, ARCHDOOM_COUNT(acFoe.m_doomInfo), want));
        AC(!acFoe.m_stilettoPunishState && acFoe.m_archEscapeLock > 1.19 && acFoe.velocity[0] > 300, "still a reset, no slam stun");
        if (bs == 4i) {
            ArchDoom_OnGuardHit(acArch, acFoe);
            AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 6i, "a Guard hit winds it back no further than 6");
            setorigin(acFoe, acArch.origin + [2000, 0, 0]);
            input_timelength = 1; ArchDoom_Frame(acFoe); ArchDoom_Frame(acFoe);
            AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 4i, "it runs down from 6");
            ArchDoom_OnGuardHit(acArch, acFoe);
            AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 5i, "and winds back by one");
            for (int df = 0i; df < 5i; df++) ArchDoom_Frame(acFoe);
            AC(acFoe.health <= 0, "six counts kill");
        }
        if (bs == 3i) {
            acFoe.m_archEscapeLock = 0; acFoe.m_stilettoInvulnEnd = 0; acFoe.velocity = acArch.velocity = '0 0 0';
            setorigin(acFoe, acArch.origin + [50, 0, 0]); AC_GrabNow();
            AC(acArch.m_grabInfo & GRABINFO_CHOKE, "caught again with it: no mini game");
            AC_Slam(); AC(acFoe.health <= 0, "and killed");
        }
    }
    /* one and two stacks: three directions, one match escapes, winning dooms */
    for (int st = 1i; st <= 2i; st++) {
        ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, st); AC_GrabNow();
        AC(AC_Count(GRABINFO_MASK(acArch.m_grabInfo)) == 3i, sprintf("%i stacks: three directions", st));
        int d3 = AC_Dir(acArch.m_grabInfo, 0i); AC_Beat(d3, d3);
        AC(acFoe.m_archMove == ARCHMOVE_NONE && !acFoe.m_doomInfo && acFoe.health == 100, "one match escapes without Doom");
        ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, st); AC_DoomNow();
        AC(ARCHDOOM_COUNT(acFoe.m_doomInfo) == 10i && acFoe.health == 100, "winning dooms, no kill");
    }
    ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, 3i); AC_DoomNow();
    AC(acFoe.health <= 0, "winning at three stacks kills");
    ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, 3i); AC_GrabNow();
    AC(acArch.m_archMove == ARCHMOVE_HOLD && acFoe.m_archMove == ARCHMOVE_GRABBED, "three stacks play it too");
    AC(AC_Stacks() == 4i && GRABINFO_STACKS(acArch.m_grabInfo) == 3i, "played at three, now at four");
    int mask = GRABINFO_MASK(acArch.m_grabInfo), n = 0i;
    for (int b = 0i; b < 4i; b++) if (mask & (1i << b)) n++;
    AC(n == 2i && acFoe.m_grabInfo == acArch.m_grabInfo, "both see the same two directions");
    AC_Hit(acFoe, acArch, false, ""); AC(acFoe.health == 100, "nobody else gets a hit in");
    int one = AC_Dir(acArch.m_grabInfo, 0i);
    AC_Beat(one, one);
    AC(acFoe.m_archMove == ARCHMOVE_NONE && acFoe.health == 100 && !(acFoe.m_nuclideFlags & VFL_FROZEN), "one match escapes");
    AC(acArch.m_archMove == ARCHMOVE_NONE, "and he does not stumble");

    ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, 5i); AC_GrabNow();
    for (int i = 0i; i < 3i && acFoe.health > 0; i++) {
        one = AC_Dir(acArch.m_grabInfo, 0i); AC_Beat(one, AC_Dir(acArch.m_grabInfo, one));
    }
    AC_Slam();
    AC(acFoe.health <= 0 && AC_Stacks() == 5i, "never matching loses at once; five stacks is the most");
}
/* 0.5 s between beats (sokky, 2027-01-01): both picks on show, none taken */
void AC_Gap(void) {
    /* client slots are bots here, whose walking never picks */
    acReal = false; ACPair(50); AC_GrabNow(); acReal = true;
    AC(!(acArch.m_grabInfo & GRABINFO_GAP), "no gap before beat one");
    int mask = GRABINFO_MASK(acArch.m_grabInfo);
    acArch.m_grabPick = 1i; acFoe.m_grabPick = 2i; acArch.m_grabBeatEnd = time;
    ArchGrab_Tick(acArch, acFoe);
    int info = acFoe.m_grabInfo;
    AC((info & GRABINFO_GAP) && info == acArch.m_grabInfo && GRABINFO_BEAT(info) == 1i, "a gap after beat one, for both");
    AC(fabs(acArch.m_grabBeatEnd - time - 0.5) < 0.001, sprintf("half a second (%g)", acArch.m_grabBeatEnd - time));
    AC(GRABINFO_LASTARCH(info) == 1i && GRABINFO_LASTPREY(info) == 2i && GRABINFO_MASK(info) == mask, "both picks on show");
    input_movevalues = '400 0 0'; AC_Step(acArch, 0i, 0.02); AC_Step(acFoe, 0i, 0.02);
    AC(!acArch.m_grabPick && !acFoe.m_grabPick && (acArch.m_grabInfo & GRABINFO_GAP), "a push in the gap is no pick");
    AC_SkipGap();
    AC(!(acArch.m_grabInfo & GRABINFO_GAP) && fabs(acArch.m_grabBeatEnd - time - ArchGrab_BeatTime(0i)) < 0.001, "then a full beat");
    AC_Step(acArch, 0i, 0.02);
    AC(acArch.m_grabPick == 1i, "and picks count again");
    input_movevalues = '0 0 0';
    acArch.m_grabPick = acFoe.m_grabPick = 3i; acArch.m_grabBeatEnd = time; ArchGrab_Tick(acArch, acFoe);
    AC(acFoe.m_archMove == ARCHMOVE_NONE, "a match escapes with no gap");
    ACPair(50); userinfo.SetInteger(acArch, ARCHGRAB_STACKKEY, 5i); AC_GrabNow();
    int a = AC_Dir(acArch.m_grabInfo, 0i); acArch.m_grabPick = a; acFoe.m_grabPick = AC_Dir(acArch.m_grabInfo, a);
    acArch.m_grabBeatEnd = time; ArchGrab_Tick(acArch, acFoe);
    AC((acArch.m_grabInfo & GRABINFO_CHOKE) && !(acArch.m_grabInfo & GRABINFO_GAP), "the last beat goes straight to the slam");
}
/* Escaping is a reset (sokky, 2027-01-01): both pushed apart, Arch keeps his
 * hands, the prey can neither hurt anyone nor be hurt for 1.2 s. */
int AC_Shots(entity who) {
    int n = 0i;
    for (entity e = world; (e = nextent(e));) if (e.owner == who && Projectile_Is(e)) n++;
    return n;
}
/* every button at once; what got out (1 melee, 2 tool, 4 EX) */
int AC_TryAll(ncPlayer pl) {
    int out = 0i;
    input_movevalues = '400 0 0';
    pl.m_heroGrooveType = HERO_GROOVE_EX; pl.m_exMax = 100; pl.m_ex = 100;
    pl.m_heroActionNextTime = pl.m_heroMeleeNextTime = 0;
    pl.m_timeUntilNextAttack = pl.m_heroMeleeCooldown = pl.m_heroMeleeHolster = pl.m_stilettoLungeCooldown = 0;
    HeroActions_MeleePress(pl);
    if (pl.m_heroMeleeNextTime > 0) out |= 1i;
    pl.m_timeUntilNextAttack = pl.m_heroMeleeCooldown = pl.m_heroMeleeHolster = 0;
    pl.m_stilettoGrappleActionHeld = 0;
    HeroActions_HeroToolPress(pl);
    if (pl.m_stilettoGrappleActionHeld || pl.m_archMove) out |= 2i;
    HeroActions_HeroToolRelease(pl);
    pl.m_archMove = 0; pl.m_timeUntilNextAttack = pl.m_heroMeleeCooldown = pl.m_heroMeleeHolster = 0;
    pl.m_julietDashRecovery = 0;
    HeroActions_RequestSlot(pl, 0, "groove");
    if (pl.m_ex < 100 || pl.m_exLaserCastEnd > 0 || pl.m_archSlam) out |= 4i;
    input_movevalues = '0 0 0';
    return out;
}
void AC_EscapeNow(string hero) {
    ACPair(50);
    acFoe.declclass = hero;
    acFoe.m_exLaserCastEnd = 0; acFoe.m_archSlam = 0; acFoe.m_exTetherKnife = __NULL__;
    AC_GrabNow();
    int d = AC_Dir(acArch.m_grabInfo, 0i); AC_Beat(d, d);
}
bool AC_Regrab(void) {
    ArchCharge_Respawn(acArch);
    acArch.velocity = acFoe.velocity = '0 0 0';
    setorigin(acFoe, acArch.origin + '50 0 0');
    AC_GrabNow();
    return (acArch.m_archMove == ARCHMOVE_HOLD);
}
void AC_Lock(ncPlayer pl, float secs) {
    input_timelength = secs; input_buttons = 0;
    Stiletto_EndPhysicsFrame(pl, 0i);
}
void AC_Escape(void) {
    string heroes[4] = { "hero_collier", "hero_vagrant", "hero_juliet", "hero_archstiletto" };
    for (int h = 0i; h < 4i; h++) {
        string n = heroes[h];
        AC_EscapeNow(n);
        AC(acFoe.m_archMove == ARCHMOVE_NONE && acFoe.m_archEscapeLock > 1.19, sprintf("%s is out and locked (%g)", n, acFoe.m_archEscapeLock));
        int shots = AC_Shots(acFoe);
        int got = AC_TryAll(acFoe);
        AC(got == 0i && AC_Shots(acFoe) == shots, sprintf("%s has nothing at once (%i)", n, got));
        AC(!HeroActions_CanAttack(acFoe), sprintf("%s can't fire", n));
        AC_Lock(acFoe, 1.15); got = AC_TryAll(acFoe);
        AC(got == 0i, sprintf("%s has nothing at 1.15 s (%i)", n, got));
        AC_Lock(acFoe, 0.06);
        AC(HeroActions_CanAttack(acFoe), sprintf("%s can attack at 1.2 s", n));
        got = AC_TryAll(acFoe);
        AC(got == 7i, sprintf("%s melee, tool and EX all work again (%i)", n, got));
    }
    AC_EscapeNow("hero_collier");
    AC(acArch.velocity[0] < -300 && acFoe.velocity[0] > 300, sprintf("pushed apart (%v, %v)", acArch.velocity, acFoe.velocity));
    /* the reach's own lock is from the press; beat one alone outlasts it */
    AC(ARCHGRAB_LEAD + ArchGrab_BeatTime(5i) >= ARCHGRAB_REACH + ARCHGRAB_WHIFF, "the reach is over by the first escape");
    acArch.m_timeUntilNextAttack = 0;
    AC(HeroActions_CanAttack(acArch) && acArch.m_activeWeapon.CanFire() && !ArchCharge_Locked(acArch), "Arch can act at once");
    AC_Hit(acArch, acFoe, false, "ignoreHitInvulnerability");
    AC(acArch.health == 100, "shots already out don't hurt Arch");
    /* AC_Hit clears i-frames, so ask for them here */
    AC(acFoe.m_stilettoInvulnEnd > time + 1.19, "the prey is safe as well");
    AC(!AC_Regrab(), "no grabbing them again yet");
    AC_Guard(acFoe); AC(HeroActions_IsGuardActive(acFoe), "the prey can guard"); acFoe.m_heroGuardState = HERO_GUARD_OFF; acFoe.m_heroGuardHeld = false;
    AC_Lock(acFoe, 1.21);
    AC_Hit(acArch, acFoe, false, "");
    AC(acArch.health == 90, "and they hurt him again afterwards");
    AC(AC_Regrab(), "and can be grabbed again");
    AC_EscapeNow("hero_collier"); ACPair(50);
    AC(acFoe.m_archEscapeLock == 0, "a respawn clears it");
}
void AC_AxeStacks(void) {
    ACPair(60); acArch.m_archSwingStacked = false;
    for (int i = 0; i < 2; i++) {
        ncDict d = spawn(ncDict);
        d.AddKey("damage", "5"); d.AddKey("melee", "1"); d.AddKey("weapon", "weapon_archstiletto");
        acFoe.m_stilettoInvulnEnd = 0;
        acFoe.Damage(acArch, acArch, d, 1.0, '1 0 0', acFoe.origin);
        remove(d);
    }
    AC(acFoe.health == 90 && AC_Stacks() == 1i, sprintf("one stack per swing that hurts (%i)", AC_Stacks()));
}

void AC_Run(void) {
    input_movevalues = '0 0 0';
    AC_Tiers(); AC_Armor(); AC_Cancels(); AC_Dash(); AC_Flurry(); ACSlots(); AC_Doom(); AC_Game(); AC_Gap(); AC_Escape(); AC_AxeStacks();
}
__wrap void StartFrame(void) {
    prior();
    if (!acStage && time > 2) {
        acStage = 1;
        AC_Run();
        print(sprintf("ARCH_CHARGE_%s: %i checks, %i failed\n", acFails ? "FAILED" : "PASS", acChecks, acFails));
        localcmd("quit\n");
    }
}
