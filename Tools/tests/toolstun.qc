int toolstunChecks;
class ToolstunPlayer:ncPlayer {
    virtual void Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body);
};
void ToolstunPlayer::Pain(entity inflictor, entity attacker, int points, vector dir, vector pos, int body) {}
void ToolExpect(bool ok, string label) {
    if (!ok) error(strcat("TOOLSTUN_FAIL: ", label));
    toolstunChecks++;
}
void ToolReset(ToolstunPlayer pl) {
    pl.classname = pl.declclass = "hero_vagrant";
    pl.health = pl.max_health = 100;
    pl.flags = FL_CLIENT;
    pl.MakeVulnerable();
    Stiletto_Combat_Respawn(pl);
    pl.m_stilettoAirDodgeCharges = STILETTO_MAX_AIR_DODGES;
    pl.m_stilettoAirStallCharges = STILETTO_MAX_AIR_STALLS;
    pl.m_stilettoAirStallTime = 0;
    pl.m_heroToolHeld = false;
    pl.m_stilettoGrappleActionHeld = 0;
    pl.m_stilettoAirTime = 0;
    pl.velocity = '300 100 400';
    input_buttons = 0;
}
void ToolstunRun(void) {
    time = 32;
    input_timelength = 0.125;
    ToolstunPlayer pl = spawn(ToolstunPlayer);
    ncDict hit = spawn(ncDict);
    hit.AddKey("damage", "3");
    hit.AddKey("noArmor", "1");
    hit.AddKey("knockback", "500");
    ToolReset(pl);
    Stiletto_Combat_OnDamaged(pl, 3);
    ToolExpect(!pl.m_stilettoPunishState, "ordinary jump is not toolstunned");
    input_buttons = INPUT_HERO_TOOL;
    Stiletto_Combat_OnDamaged(pl, 3);
    ToolExpect(!pl.m_stilettoPunishState, "attacker input cannot mark the victim as using a tool");
    input_buttons = 0;
    Stiletto_Combat_MarkTool(pl);
    time += 5;
    pl.m_stilettoAirStallTime = 0.2;
    pl.m_stilettoDashAddVel = '440 0 0';
    pl.m_stilettoLungeLaunch = 1;
    pl.Damage(world, world, hit, 1, '1 0 1', pl.origin);
    ToolExpect(pl.m_stilettoPunishState == STILETTO_PUNISH_STANDARD, "released tool remains vulnerable beyond grace");
    ToolExpect(pl.velocity == [0,0,-STILETTO_PUNISH_FALL_SPEED], "real damage redirects all momentum despite knockback");
    ToolExpect(!pl.m_stilettoAirStallTime && pl.m_stilettoDashAddVel == g_vec_null, "stall and dash are cancelled");
    ToolExpect(!pl.m_stilettoLungeLaunch, "pending lunge is cancelled");
    pl.gravity = 1;
    pl.AddVFlags(VFL_STILETTO_WALL | VFL_SLIDING);
    input_buttons = INPUT_JUMP | INPUT_CROUCH;
    input_movevalues = '400 400 400';
    Stiletto_ApplyMoveTuning(pl);
    ToolExpect(pl.gravity == 1, "wall cling cannot weaken crash gravity");
    Stiletto_Combat_PreMove(pl);
    Stiletto_Lunge_PreMove(pl);
    Stiletto_WallSlidePostMove(pl);
    ToolExpect(pl.velocity == [0,0,-STILETTO_PUNISH_FALL_SPEED], "movement tools cannot override crash");
    ToolExpect(input_movevalues == g_vec_null && !(input_buttons & INPUT_JUMP), "stun blocks steering and jumping");
    ToolExpect(!pl.HasVFlags(VFL_SLIDING), "stun cancels slide");
    Stiletto_Combat_PostMove(pl);
    ToolExpect(pl.m_stilettoPunishTime == 0 && Stiletto_Combat_IsFullyStunned(pl), "airtime does not consume landing stun");
    pl.flags |= FL_ONGROUND;
    Stiletto_Combat_PostMove(pl);
    ToolExpect(pl.m_stilettoPunishTime == 1 && pl.velocity == g_vec_null, "landing starts one full second and stops momentum");
    ToolExpect(!pl.m_stilettoToolAirborne && !pl.m_stilettoToolPunishUntil, "landing clears ability flight eligibility");
    for (int i = 0; i < 7; i++) Stiletto_Combat_PostMove(pl);
    ToolExpect(Stiletto_Combat_IsFullyStunned(pl), "still stunned at 0.875 seconds");
    Stiletto_Combat_PostMove(pl);
    ToolExpect(!pl.m_stilettoPunishState && Stiletto_Combat_MoveScale(pl) == 1, "full control returns at one second");
    ToolReset(pl);
    Stiletto_Combat_MarkTool(pl);
    pl.flags |= FL_ONGROUND;
    pl.velocity = g_vec_null;
    Stiletto_Combat_PostMove(pl);
    pl.flags &= ~FL_ONGROUND;
    Stiletto_Combat_OnDamaged(pl, 3);
    ToolExpect(!pl.m_stilettoPunishState, "next ordinary jump is not contaminated by previous tool flight");
    ToolReset(pl);
    pl.m_pmoveHookVelocity = pl.origin + '0 0 200';
    Stiletto_Combat_PostMove(pl);
    ToolExpect(pl.m_stilettoToolAirborne, "active grapple records flight");
    pl.m_pmoveHookVelocity = g_vec_null;
    time += 5;
    Stiletto_Combat_OnDamaged(pl, 3);
    ToolExpect(pl.m_stilettoPunishState != 0, "released grapple flight stays vulnerable");
    ToolReset(pl);
    Stiletto_Lunge_RequestLaunch(pl, 1);
    Stiletto_Lunge_PreMove(pl);
    time += 5;
    Stiletto_Combat_OnDamaged(pl, 3);
    ToolExpect(pl.velocity == [0,0,-STILETTO_PUNISH_FALL_SPEED], "actual lunge launch stays vulnerable until landing");
    ToolReset(pl);
    pl.classname = pl.declclass = "hero_archstiletto";
    Stiletto_Combat_Respawn(pl);
    Stiletto_Combat_MarkTool(pl);
    Stiletto_Combat_OnDamaged(pl, 1);
    ToolExpect(!pl.m_stilettoPunishState, "Arch retains initial armor buffer");
    Stiletto_Combat_OnDamaged(pl, 3);
    ToolExpect(pl.velocity == [0,0,-STILETTO_PUNISH_FALL_SPEED], "Arch crashes once armor is spent");
    ToolReset(pl);
    pl.classname = pl.declclass = "hero_archstiletto_boss";
    Stiletto_Combat_MarkTool(pl);
    Stiletto_Combat_OnDamaged(pl, 3);
    ToolExpect(!pl.m_stilettoPunishState, "boss mode retains toolstun immunity");
    pl.Destroy(); remove(hit);
    print(sprintf("TOOLSTUN_PASS: %i native assertions\n", toolstunChecks));
    localcmd("quit\n");
}
bool toolstunRan;
__wrap void StartFrame(void) {
    prior();
    if (!toolstunRan && time > 2) { toolstunRan = true; ToolstunRun(); }
}
