/* Run the real gauge code in the native server VM. */
int gaugeChecks;
void GaugeExpect(bool ok, string label) {
    if (!ok) error(strcat("EX_GAUGE_FAIL: ", label));
    gaugeChecks++;
}
void GaugeRun(void) {
    ncPlayer pl = spawn(ncPlayer);
    pl.classname = "hero_collier";
    pl._isPlayer = true;
    pl.team = 1;
    pl.health = 100;
    HeroActions_InitResources(pl);
    GaugeExpect(pl.m_heroGrooveType == HERO_GROOVE_EX && pl.m_ex == 0 && pl.m_exMax == 100, "default EX starts empty with one 100-point charge");
    GaugeExpect(fabs(HeroActions_EXRegenRate(255) - 1.3) < 0.0001, "analogue distance curve");
    GaugeExpect(HeroActions_EXRegenRate(0) == 3 && HeroActions_EXRegenRate(300) == 1 && HeroActions_EXRegenRate(900) == 1, "rate bounds");
    HeroActions_UpdateGauge(pl, 0.25);
    GaugeExpect(fabs(pl.m_ex - 0.25) < 0.0001, "fractional base regen without opponent");
    ncPlayer opponent = spawn(ncPlayer);
    opponent.classname = "hero_vagrant";
    opponent._isPlayer = true;
    opponent.team = 2;
    opponent.health = 100;
    opponent.origin = pl.origin + '150 0 0';
    HeroActions_UpdateGauge(pl, 0.5);
    GaugeExpect(fabs(pl.m_ex - 1.25) < 0.0001, "nearest opponent boosts regen");
    opponent.health = 0;
    HeroActions_UpdateGauge(pl, 0.5);
    GaugeExpect(fabs(pl.m_ex - 1.75) < 0.0001, "dead opponent ignored");
    opponent.health = 100;
    opponent.classname = "spectator";
    HeroActions_UpdateGauge(pl, 0.5);
    GaugeExpect(fabs(pl.m_ex - 2.25) < 0.0001, "spectator ignored");
    pl.health = 0;
    HeroActions_UpdateGauge(pl, 10);
    GaugeExpect(fabs(pl.m_ex - 2.25) < 0.0001, "dead player does not regenerate");
    pl.health = 100;
    pl.m_heroGrooveType = HERO_GROOVE_DRIVE;
    HeroActions_UpdateGauge(pl, 10);
    GaugeExpect(fabs(pl.m_ex - 2.25) < 0.0001, "Drive does not regenerate EX");
    pl.m_heroGrooveType = HERO_GROOVE_EX;
    pl.m_ex = 99.75;
    GaugeExpect(!HeroActions_SpendEX(pl, 100), "partial meter cannot spend full charge");
    HeroActions_UpdateGauge(pl, 10);
    GaugeExpect(pl.m_ex == 100, "charge clamps at 100");
    GaugeExpect(HeroActions_SpendEX(pl, 100) && pl.m_ex == 0, "spend one full charge");
    HeroActions_UpdateGauge(pl, 0.1);
    GaugeExpect(fabs(pl.m_ex - 0.1) < 0.0001, "no overflow banked at cap");
    /* sokky 2027-01-02: a death is a lost round outside arena rounds
     * (+50, once), and the meter carries over respawns */
    pl.m_ex = 12.5;
    pl.Death(world, world, 1, '0 0 1', pl.origin, 0);
    GaugeExpect(pl.m_ex == 62.5 && pl.m_exDeathAwardPending,
        "death adds 50");
    HeroActions_Reset(pl);
    GaugeExpect(pl.m_ex == 62.5 && pl.m_exDeathAwardPending,
        "death award survives temporary spectator reset");
    pl.health = 100;
    HeroActions_InitResources(pl);
    GaugeExpect(pl.m_ex == 62.5 && !pl.m_exDeathAwardPending,
        "respawn keeps the meter and consumes carry state");
    HeroActions_InitResources(pl);
    GaugeExpect(pl.m_ex == 62.5, "same hero keeps the meter");
    pl.classname = "hero_juliet";
    HeroActions_InitResources(pl);
    GaugeExpect(pl.m_ex == 0, "a different hero starts empty");
    pl.m_ex = 37;
    pl.Input(world, "Incapacitate", "");
    GaugeExpect(pl.m_ex == 87 && pl.m_exDeathAwardPending,
        "recoverable frozen death also adds 50, once");
    pl.Input(world, "Revive", "");
    GaugeExpect(pl.m_ex == 87 && !pl.m_exDeathAwardPending,
        "thaw keeps the charge");
    pl.Destroy();
    opponent.Destroy();
    print(sprintf("EX_GAUGE_PASS: %i native assertions\n", gaugeChecks));
    localcmd("quit\n");
}
bool gaugeRan;
__wrap void StartFrame(void) {
    prior();
    if (!gaugeRan && time > 2) { gaugeRan = true; GaugeRun(); }
}
