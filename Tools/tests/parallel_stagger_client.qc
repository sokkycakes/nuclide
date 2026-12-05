var bool staggerUIChecked;
__wrap void WebCoreArenaUI_Publish(void)
{
    prior();
    if (staggerUIChecked || getplayerkeyvalue(player_localnum, "name") != "stagger1"
        || getplayerkeyfloat(player_localnum, "*arena_state") != 2) return;
    staggerUIChecked = true;
    float savedView = player_localentnum;
    bool savedOpen = g_webcoreArenaSelectorOpen;
    bool savedHero = g_webcoreArenaChoosingHero;
    /* Simulate looking through someone else's camera while spectating. */
    player_localentnum = player_localnum == 0 ? 2 : 1;
    g_webcoreArenaSelectorOpen = true;
    g_webcoreArenaChoosingHero = true;
    prior();
    bool valid = g_webcoreArenaSelectorOpen && g_webcoreArenaChoosingHero
        && ArenaInfo_String("arena_state") == getplayerkeyvalue(player_localnum, "*pp_arena_state")
        && strstrofs(g_webcoreArenaSnapshot, "\"state\":2") >= 0;
    print(sprintf("STAGGER_UI %s\n", valid ? "PASS" : "FAIL"));
    player_localentnum = savedView;
    g_webcoreArenaSelectorOpen = savedOpen;
    g_webcoreArenaChoosingHero = savedHero;
    prior();
}
