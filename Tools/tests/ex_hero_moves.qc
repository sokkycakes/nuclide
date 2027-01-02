/* Per-hero EX moves (HeroEXActions.qc, sokky 2027-01-01). Insert before
 * #endlist in base/src/server/progs.src; prints EX_HERO_MOVES_PASS. Each
 * scenario gets its own lane in open air. */
int exChecks, exFails;
float exLane;
void EXE(bool ok, string label) {
    exChecks++;
    if (!ok) { exFails++; print(strcat("EX_HERO_MOVES_FAIL: ", label, "\n")); }
}
ncPlayer EXPlayer(string hero, vector at, float yaw) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = "player";
    pl.declclass = hero;
    pl._isPlayer = true;
    pl.flags |= FL_CLIENT;
    pl.health = pl.max_health = 4;
    pl.SetMovetype(MOVETYPE_WALK);
    pl.SetSolid(SOLID_SLIDEBOX);
    pl.MakeVulnerable();
    setsize(pl, '-16 -16 -24', '16 16 32');
    setorigin(pl, at);
    pl.v_angle = pl.angles = [0, yaw, 0];
    pl.velocity = '0 0 0';
    pl.flags |= FL_ONGROUND;
    HeroActions_InitResources(pl);
    pl.m_ex = pl.m_exMax;
    pl.nextthink = 0;
    return pl;
}
vector EXLane(void) { exLane++; return [1500, -5000 + exLane * 600, 6000]; }

void EXMagnum(void) {
    vector at = EXLane();
    ncPlayer col = EXPlayer("hero_collier", at, 0);
    ncPlayer near = EXPlayer("hero_vagrant", at + [200, 0, 0], 180);
    ncPlayer far = EXPlayer("hero_juliet", at + [400, 0, 0], 180);
    col.team = 1; near.team = 2; far.team = 3;
    EXE(col.GetDefString("groove_action_z") == "piercing_magnum", "Collier's EX slot is Piercing Magnum");
    float start = time;
    HeroActions_RequestSlot(col, 0, "groove");
    EXE(HeroEXMagnum_Zoomed(col), "Groove zooms in");
    EXE(fabs(col.m_exLaserCastEnd - time - 3.0) < 0.001, "3 s window");
    EXE(col.viewzoom < 0.6 && col.viewzoom > 0.5, "zoomed FOV");
    EXE(col.GetMovetype() == MOVETYPE_WALK, "he can still move while zoomed");
    EXE(col.m_ex == 0, "bar spent on the zoom");
    EXE(col.m_heroGrooveActionKind == HERO_GROOVE_ACTION_PIERCING_MAGNUM, "cut-in on the zoom");
    /* the far one guards, facing Collier */
    far.m_heroGuardHP = 2;
    HeroActions_SetGuardHeld(far, true);
    far.m_heroGuardParryEnd = time + 10;	/* even a perfect parry doesn't stop it */
    /* primary held from before the zoom doesn't fire */
    input_buttons = INPUT_PRIMARY;
    HeroEXMagnum_PreMove(col);
    EXE(HeroEXMagnum_Zoomed(col), "a primary held into the zoom doesn't fire");
    EXE(!(input_buttons & INPUT_PRIMARY), "primary never reaches his gun while zoomed");
    time = start + 1.0;
    col.v_angle = [0, 30, 0];
    HeroDoubleLaser_UpdateCast(col);
    EXE(col.m_exLaserAim[1] == 30, "the sight follows his aim");
    EXE(col.m_timeUntilNextAttack > 0, "his gun stays quiet");
    EXE(HeroEXMagnum_Zoomed(col), "still zoomed at 1 s");
    /* let go, aim, press */
    input_buttons = 0;
    HeroEXMagnum_PreMove(col);
    col.v_angle = [0, 0, 0];
    input_buttons = INPUT_PRIMARY;
    HeroEXMagnum_PreMove(col);
    EXE(!HeroEXMagnum_Zoomed(col) && col.viewzoom == 1, "a fresh primary press fires and zooms out");
    EXE(near.health == 1, "unguarded target takes 3");
    EXE(far.health == 2, "the shot pierces on and does 2 through Guard and parry");
    EXE(far.m_heroGuardHP == 2, "Guard HP untouched: it bypasses Guard");
    EXE(col.m_ex == 0, "full bar spent on a shot");
    input_buttons = 0;
    /* backing out with the Groove button keeps 25% */
    col.m_ex = col.m_exMax; col.m_heroActionNextTime = 0; col.m_timeUntilNextAttack = 0;
    HeroActions_RequestSlot(col, 0, "groove");
    EXE(HeroEXMagnum_Zoomed(col), "zoom again");
    HeroActions_RequestGrooveRelease(col);
    EXE(!HeroEXMagnum_Zoomed(col) && col.viewzoom == 1, "Groove again cancels");
    EXE(fabs(col.m_ex - col.m_exMax * 0.25) < 0.01, "and keeps 25% of the bar");
    /* the window running out: no shot, bar spent */
    col.m_ex = col.m_exMax; col.m_heroActionNextTime = 0; col.m_timeUntilNextAttack = 0;
    near.health = 4;
    HeroActions_RequestSlot(col, 0, "groove");
    time = time + 3.05;
    HeroDoubleLaser_UpdateCast(col);
    EXE(!HeroEXMagnum_Zoomed(col) && near.health == 4, "the window runs out without firing");
    EXE(col.m_ex < 0.01, "and the bar is spent (ex_magnum_timeoutKeep 0)");
    /* Guard and stuns back him out */
    col.m_ex = col.m_exMax; col.m_heroActionNextTime = 0; col.m_timeUntilNextAttack = 0;
    HeroActions_RequestSlot(col, 0, "groove");
    col.m_heroGuardHP = col.m_heroGuardHPMax = 3;
    HeroActions_SetGuardHeld(col, true);
    EXE(!HeroEXMagnum_Zoomed(col), "Guard backs out of the zoom");
    EXE(fabs(col.m_ex - col.m_exMax * 0.25) < 0.01, "keeping 25%");
    HeroActions_SetGuardHeld(col, false);
    HeroActions_ClearGuard(col);
    col.m_ex = col.m_exMax; col.m_heroActionNextTime = 0; col.m_timeUntilNextAttack = 0;
    HeroActions_RequestSlot(col, 0, "groove");
    EXE(HeroEXMagnum_Zoomed(col), "zoom for the stun check");
    col.m_stilettoPunishState = STILETTO_PUNISH_VAULTSLAM;
    HeroDoubleLaser_UpdateCast(col);
    EXE(!HeroEXMagnum_Zoomed(col), "a stun drops the zoom");
    col.m_stilettoPunishState = 0i;
    col.m_ex = col.m_exMax; col.m_heroActionNextTime = 0; col.m_timeUntilNextAttack = 0;
    HeroActions_RequestSlot(col, 0, "groove");
    HeroActions_Reset(col);
    EXE(!HeroEXMagnum_Zoomed(col) && col.viewzoom == 1, "death/respawn reset clears the zoom");
    time = start;
    col.Destroy(); near.Destroy(); far.Destroy();
}

void EXTether(void) {
    vector at = EXLane();
    ncPlayer vag = EXPlayer("hero_vagrant", at, 0);
    ncPlayer foe = EXPlayer("hero_collier", at + [300, 0, 0], 180);
    vag.team = 1; foe.team = 2;
    EXE(vag.GetDefString("groove_action_z") == "tether_knife", "Vagrant's EX slot is Tether Knife");
    HeroActions_RequestSlot(vag, 0, "groove");
    ncEXTetherKnife knife = (ncEXTetherKnife)vag.m_exTetherKnife;
    EXE(knife != __NULL__ && vag.m_ex == 0, "throws the knife and spends the bar");
    EXE(knife.classname == "ex_tether_knife" && !Projectile_Is(knife), "not a projectile_*: can't be cut, clashed or reflected");
    EXE(vag.m_heroGrooveActionKind == HERO_GROOVE_ACTION_TETHER_KNIFE, "announces the cut-in kind");
    EXE(!HeroEXTether_Warp(vag), "no warp before it plants");
    /* through the virtual, as the engine calls it: the def's spawnclass
     * must keep the tether's own Touch, or it never plants on a hit */
    knife.Touch(world);
    EXE(knife.m_tetherPlanted, "hitting the world plants it");
    setorigin(knife, foe.origin + [-60, 0, -40]);
    HeroEX_UpdateSnare(foe);
    EXE(foe.m_stilettoSnareInside == 1, "enemy inside is snared");
    EXE(foe.health == 3, "1 damage on entering");
    foe.m_stilettoInvulnEnd = 0;
    HeroEX_UpdateSnare(foe);
    EXE(foe.health == 3, "only once per field");
    HeroEX_UpdateSnare(vag);
    EXE(vag.m_stilettoSnareInside == 0, "her own field doesn't snare her");
    /* snare blocks double jump: Juliet has one */
    foe.m_stilettoDoubleJumpCharges = 1;
    setorigin(foe, knife.origin + [400, 0, 0]);
    HeroEX_UpdateSnare(foe);
    EXE(foe.m_stilettoSnareInside == 0, "leaving the field lets go");
    /* Vagrant is hit: the tether stays, unlike the warpknife */
    vag.m_stilettoLastDamageTime = time + 1;
    HeroActions_WarpknifeFrame(vag);
    EXE(vag.m_exTetherKnife == knife, "a hit on her doesn't despawn it");
    EXE(HeroEXTether_Warp(vag), "tool warps to the planted knife");
    EXE(vlen(vag.origin - knife.origin) < 80, "she lands at the knife");
    EXE(!(vag.m_nuclideFlags & VFL_FROZEN), "no long-warp freeze");
    EXE(!HeroEXTether_Warp(vag), "one warp per knife");
    float start = time;
    time = knife.m_tetherEnd + 0.01;
    knife.TetherThink();
    EXE(vag.m_exTetherKnife == __NULL__, "field ends after 4 s");
    time = start;
    vag.Destroy(); foe.Destroy();
}

void EXVault(void) {
    vector at = EXLane();
    ncPlayer arch = EXPlayer("hero_archstiletto", at, 0);
    ncPlayer foe = EXPlayer("hero_juliet", at + [40, 0, 90], 180);
    arch.team = 1; foe.team = 2;
    arch.health = arch.max_health = 6;
    EXE(arch.GetDefString("groove_action_z") == "seismic_vault", "Arch's EX slot is Seismic Vault");
    HeroActions_RequestSlot(arch, 0, "groove");
    EXE(arch.m_archSlam == ARCH_SLAM_VAULT && arch.velocity[2] > 600, "leaps up");
    EXE(arch.m_ex == 0, "bar spent");
    EXE(arch.m_heroGrooveActionKind == HERO_GROOVE_ACTION_SEISMIC_VAULT, "announces the cut-in kind");
    EXE(ArchVault_Armored(arch), "armored while rising");
    ncDict hit = spawn(ncDict);
    hit.AddKey("damage", "1");
    arch.Damage(foe, foe, hit, 1.0, [1, 0, 0], arch.origin);
    EXE(arch.health == 6, "a hit during the vault is absorbed");
    /* grounded enemies are not caught */
    foe.flags |= FL_ONGROUND;
    ArchSlam_PostMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_VAULT, "grounded enemy isn't caught");
    foe.flags &= ~FL_ONGROUND;
    ArchSlam_PostMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_RISE && arch.m_archSlamVictim == foe, "airborne enemy is grabbed, not dunked at once");
    EXE(fabs(arch.velocity[2] - ARCH_VAULT_HOLD_HOP) < 1, "the boss's hop while he holds them up");
    EXE(foe.m_nuclideFlags & VFL_FROZEN, "held");
    EXE(ArchVault_Armored(arch), "armored during the hold");
    input_movevalues = [0, 0, 0]; input_buttons = 0;
    ArchSlam_PreMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_RISE, "still holding on the way up");
    arch.velocity = [0, 0, -1];
    arch.v_angle = [0, 0, 0];
    ArchSlam_PreMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_PLUNGE, "the apex starts the dunk");
    EXE(arch.velocity[2] < -1000 && arch.velocity[0] > 300, "dives down and forward with them");
    EXE(ArchVault_Armored(arch), "armored during the dunk");
    ArchSlam_PostMove(arch);
    EXE(vlen(foe.origin - arch.origin) < 80 && foe.velocity == arch.velocity, "carried in front of him");
    arch.flags |= FL_ONGROUND;
    ArchSlam_PostMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_NONE, "lands");
    EXE(foe.health == 2, "slam does 2");
    EXE(foe.m_stilettoPunishState == STILETTO_PUNISH_VAULTSLAM, "ground-bounce stagger");
    EXE(!(foe.m_nuclideFlags & VFL_FROZEN), "let go");
    /* no catch: the apex ends it */
    arch.m_ex = arch.m_exMax; arch.m_heroActionNextTime = 0;
    arch.m_stilettoPunishState = 0i;
    HeroActions_RequestSlot(arch, 0, "groove");
    arch.velocity = [0, 0, -1];
    ArchSlam_PreMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_NONE, "no catch: vault ends at the apex");
    remove(hit);
    arch.Destroy(); foe.Destroy();
}

/* Vault follow-up: primary near the apex = ball spin, then a cleave down. */
void EXCleave(void) {
    vector at = EXLane();
    ncPlayer arch = EXPlayer("hero_archstiletto", at, 0);
    ncPlayer below = EXPlayer("hero_juliet", at + [60, 0, -200], 180);
    ncPlayer side = EXPlayer("hero_vagrant", at + [0, 90, -200], 180);
    arch.team = 1; below.team = 2; side.team = 2;
    arch.health = arch.max_health = 6;
    below.health = below.max_health = side.health = side.max_health = 6;
    float start = time;
    HeroActions_RequestSlot(arch, 0, "groove");
    EXE(arch.m_archSlam == ARCH_SLAM_VAULT, "vault up");
    /* too early: still rising fast, primary does nothing */
    input_buttons = INPUT_PRIMARY; input_movevalues = [0, 0, 0];
    ArchSlam_PreMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_VAULT, "primary on the way up does nothing");
    EXE(!(input_buttons & INPUT_PRIMARY), "and doesn't fire the gun");
    /* near the top */
    arch.velocity = [0, 0, 200];
    input_buttons = INPUT_PRIMARY;
    ArchSlam_PreMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_CLEAVE_SPIN, "primary near the apex starts the spin");
    EXE(vlen(arch.velocity) < 1, "hangs in the air for the spin");
    EXE(ArchVault_Armored(arch), "armored in the spin");
    EXE(HeroActions_InMovementAbility(arch), "no guard in the spin");
    input_buttons = 0;
    ArchSlam_PostMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_CLEAVE_SPIN, "spin lasts ex_cleave_spin");
    time = arch.m_archSlamStart + autocvar_ex_cleave_spin + 0.01;
    ArchSlam_PostMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_CLEAVE_DROP && arch.velocity[2] < -1000, "then drops fast");
    EXE(ArchVault_Armored(arch), "armored in the drop");
    ncDict hit = spawn(ncDict);
    hit.AddKey("damage", "1");
    arch.Damage(below, below, hit, 1.0, [1, 0, 0], arch.origin);
    EXE(arch.health == 6, "a hit during the drop is absorbed");
    remove(hit);
    /* the blade passes the enemy in front, below him */
    setorigin(arch, at + [0, 0, -170]);
    ArchSlam_PostMove(arch);
    EXE(below.health == 4, "blade hits the enemy in front on the way down");
    ArchSlam_PostMove(arch);
    EXE(below.health == 4, "once per cleave");
    /* lands: shock around the impact */
    setorigin(arch, at + [0, 0, -200]);
    arch.flags |= FL_ONGROUND;
    ArchSlam_PostMove(arch);
    EXE(arch.m_archSlam == ARCH_SLAM_NONE, "landing ends it");
    EXE(side.health == 4, "landing shock hits enemies next to him");
    EXE(below.health == 4, "no second hit from the shock");
    EXE(!ArchVault_Armored(arch), "no armor in the recovery");
    EXE(arch.m_timeUntilNextAttack >= autocvar_ex_cleave_recovery - 0.01, "can't attack during the recovery");
    EXE(HeroActions_GuardLocked(arch), "can't guard during the recovery");
    time = start + 10;
    EXE(!HeroActions_GuardLocked(arch), "recovery ends");
    time = start;
    /* Guard stops the cleave */
    arch.m_ex = arch.m_exMax; arch.m_heroActionNextTime = 0; arch.m_timeUntilNextAttack = 0;
    arch.m_archCleaveRecoverEnd = 0;
    setorigin(arch, at);
    arch.flags &= ~FL_ONGROUND;
    HeroActions_RequestSlot(arch, 0, "groove");
    arch.velocity = [0, 0, 100];
    input_buttons = INPUT_PRIMARY;
    ArchSlam_PreMove(arch);
    input_buttons = 0;
    arch.m_archSlam = ARCH_SLAM_CLEAVE_DROP;
    side.health = 6;
    side.m_heroGuardHeld = true; side.m_heroGuardExpire = time + 5; side.m_heroGuardState = HERO_GUARD_HELD;
    side.m_heroGuardParryEnd = 0; side.m_heroGuardHP = side.m_heroGuardHPMax = 3; side.m_heroGrooveType = HERO_GROOVE_EX;
    EXE(HeroActions_IsGuardActive(side), "side guards");
    setorigin(arch, at + [0, 0, -200]);
    arch.flags |= FL_ONGROUND;
    ArchSlam_PostMove(arch);
    EXE(side.health == 6, "Guard blocks the cleave");
    arch.Destroy(); below.Destroy(); side.Destroy();
}

void EXNova(void) {
    vector at = EXLane();
    ncPlayer jul = EXPlayer("hero_juliet", at, 0);
    ncPlayer foe = EXPlayer("hero_vagrant", at + [100, 0, 0], 180);
    jul.team = 1; foe.team = 2;
    EXE(jul.GetDefString("groove_action_z") == "psycho_nova", "Juliet's EX slot is Psycho Nova");
    ncProjectile shot = ncProjectile_SpawnDef("projectile_vagrant_throwknife", foe);
    setorigin(shot, at + [60, 0, 0]);
    shot.SetVelocity('0 0 0');
    HeroActions_RequestSlot(jul, 0, "groove");
    EXE(jul.m_ex == 0, "bar spent");
    EXE(jul.m_heroGrooveActionKind == HERO_GROOVE_ACTION_PSYCHO_NOVA, "repulse when no Full Orb is out");
    EXE(foe.health == 3, "1 damage");
    EXE(foe.velocity[0] > 600 && foe.velocity[2] > 200, "heavy knockback away from her");
    EXE(wasfreed(shot) || shot.removed, "enemy shot in the wave destroyed");
    EXE(Juliet_StoredStage(jul.m_julietStoredCharge) == 3i, "Stage 3 banked");
    EXE(Juliet_MeleeDef(jul) == jul.GetDefString("hero_melee_weapon_stage3"), "melee is the Stage 3 Psycho Blade");

    /* with a Full Orb out: gravity well */
    jul.m_ex = jul.m_exMax; jul.m_heroActionNextTime = 0;
    ncProjectile orb = ncProjectile_SpawnDef("projectile_juliet_full", jul);
    setorigin(orb, at + [300, 0, 0]);
    orb.SetVelocity('0 0 0');
    setorigin(foe, at + [420, 0, 0]);
    foe.velocity = '0 0 0';
    foe.health = 4; foe.m_stilettoInvulnEnd = 0;
    HeroActions_RequestSlot(jul, 0, "groove");
    EXE(jul.m_heroGrooveActionKind == HERO_GROOVE_ACTION_GRAVITY_WELL, "with a Full Orb out it becomes a well");
    EXE(wasfreed(orb) || orb.removed, "the orb is spent");
    ncEXGravityWell well = (ncEXGravityWell)find(world, ::classname, "ex_gravity_well");
    EXE(well != __NULL__, "well spawned");
    HeroEX_UpdateSnare(foe);
    EXE(foe.m_stilettoSnareInside == 1, "well snares");
    float start = time;
    time = start + 0.1;
    well.WellThink();
    EXE(foe.velocity[0] < 0, "pulls toward the centre");
    time = well.m_wellEnd + 0.01;
    well.WellThink();
    EXE(foe.health == 2, "burst does 2");
    time = start;
    jul.Destroy(); foe.Destroy();
}

void EXDefault(void) {
    vector at = EXLane();
    ncPlayer b = EXPlayer("hero_beaumont", at, 0);
    EXE(b.GetDefString("groove_action_z") == "double_laser", "heroes without their own keep Double Lasers");
    b.Destroy();
}

void EXRun(void) {
    EXMagnum();
    EXTether();
    EXVault();
    EXCleave();
    EXNova();
    EXDefault();
    if (exFails == 0) print(sprintf("EX_HERO_MOVES_PASS: %i assertions\n", exChecks));
    else print(sprintf("EX_HERO_MOVES_FAILED: %i of %i\n", exFails, exChecks));
    localcmd("quit\n");
}
bool exRan;
__wrap void StartFrame(void){prior();if(!exRan&&time>2){exRan=true;EXRun();}}
