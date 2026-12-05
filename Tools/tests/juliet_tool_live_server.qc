/* Live repro: a real client presses primary then the ability through its own
 * input path (stuffcmd'd binds); the server logs every tool press and state. */
float jtStart;
var int jtStep = -1;
ncPlayer jtOwner;
void JtState(string label) {
    print(sprintf("JT_STATE %s t=%g charging=%i level=%g stored=%g held=%i prev=%i\n", label,
        time - jtStart, jtOwner.m_julietCharging, jtOwner.m_julietChargeLevel,
        jtOwner.m_julietStoredCharge, jtOwner.m_stilettoGrappleActionHeld, jtOwner.m_stilettoPrevButtons));
}
__wrap void HeroActions_HeroToolPress(entity player) {
    print(sprintf("JT_PRESS fromInput=%i buttons=%i prev=%i held=%i canAttack=%i\n",
        (int)g_heroToolFromInputFrame, input_buttons, ((ncPlayer)player).m_stilettoPrevButtons,
        ((ncPlayer)player).m_stilettoGrappleActionHeld, (int)HeroActions_CanAttack(player)));
    prior(player);
}
__wrap void HeroActions_InputFrame(entity player, int currentButtons, int previousButtons) {
    if (player == jtOwner && currentButtons != previousButtons)
        print(sprintf("JT_INPUT cur=%i prev=%i weapon=%s lock=%g gflags=%i\n", currentButtons, previousButtons,
            jtOwner.m_activeWeapon ? jtOwner.m_activeWeapon.declclass : "none",
            jtOwner.m_timeUntilNextAttack, jtOwner.gflags));
    prior(player, currentButtons, previousButtons);
}
__wrap void Juliet_ToolPress(entity player, vector move) {
    print(sprintf("JT_TOOLPRESS move=%v\n", move));
    prior(player, move);
}
__wrap void StartFrame(void)
{
    prior();
    if (!jtStart) {
        jtOwner = (ncPlayer)find(world, ::netname, "toolOwner");
        if (time < 8 || !jtOwner._isPlayer) return;
        changeClass(jtOwner, "hero_juliet"); jtOwner.MakePlayer();
        /* No MakeInvulnerable: takedamage NO makes is.Alive() false, and
         * ProcessInput then clears the semi-auto latch every frame. */
        jtStart = time;
    }
    float t = time - jtStart;
    float marks[9] = { 2.0, 2.2, 4.0, 4.3, 5.0, 5.5, 5.8, 6.5, 7.0 };
    int step = -1;
    for (int i = 0; i < 9; i++) if (t > marks[i]) step = i;
    if (step == jtStep) return;
    jtStep = step;
    switch (step) {
    case 0: JtState("before"); stuffcmd(jtOwner, "+attack\n"); break;
    case 1: stuffcmd(jtOwner, "-attack\n"); break;
    case 2: JtState("charged"); stuffcmd(jtOwner, "+hero_tool\n"); break;
    case 3: stuffcmd(jtOwner, "-hero_tool\n"); break;
    case 4: JtState("banked"); break;
    case 5: stuffcmd(jtOwner, "+hero_tool\n"); break;
    case 6: stuffcmd(jtOwner, "-hero_tool\n"); break;
    case 7: JtState("reloaded"); break;
    case 8: localcmd("quit\n"); break;
    }
}
