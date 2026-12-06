int swServerAttacks;
ncPlayer swServerPlayer;
__wrap void StartFrame(void)
{
    prior();
    if (time<3) return;
    if (!swServerPlayer) swServerPlayer=(ncPlayer)find(world,::classname,"player");
    ncPlayer p=swServerPlayer;
    if (!p || !p.m_activeWeapon || swServerAttacks>=4 || time<4+swServerAttacks*2) return;
    string hero=swServerAttacks<2 ? "hero_collier" : "hero_vagrant";
    if (p.declclass!=hero) {
        changeClass(p,hero);p.MakePlayer();p.MakeInvulnerable();
        p.v_angle=p.angles='0 0 0';p.fixangle=true;
        return;
    }
    HeroActions_MeleePress(p);
    if (p.m_timeUntilNextAttack<=0) error("SENKO_WEAPON_SERVER_FAIL: actual melee refused");
    swServerAttacks++;
    print(sprintf("SENKO_WEAPON_SERVER: actual %s melee %i timer=%g\n",hero,swServerAttacks,p.m_heroMeleeHolster));
}
