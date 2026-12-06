int datServerAttacks;
bool datHeroReady;
ncPlayer datServerPlayer;
__wrap void StartFrame(void) {
    prior();
    if (time<2) return;
    if (!datServerPlayer) datServerPlayer=(ncPlayer)find(world,::classname,"player");
    ncPlayer p=datServerPlayer;
    if (!p || !p.m_activeWeapon) return;
    if (!datHeroReady) {
        changeClass(p,"hero_archstiletto");
        datHeroReady=true;
        return;
    }
    if (datServerAttacks>=3 || time<4+(float)datServerAttacks*3) return;
    if (p.m_activeWeapon.declclass!="weapon_archstiletto")
        error("AXE_TRAIL_SERVER_FAIL: test hero does not hold axe");
    p.m_activeWeapon.PrimaryAttack();
    datServerAttacks++;
    print(sprintf("AXE_TRAIL_SERVER: actual primary %i anim=%g\n",datServerAttacks,p.anim_top));
}
