/* Put Juliet and seven bots in the same first round, with a bot as boss. */
bool lfRosterReady;
__wrap void ArenaBots_Frame(void)
{
    prior();
    if(lfRosterReady || Arena_GetState(0)!=ARENA_WARMUP)return;
    entity human=world, firstBot=world;
    int bots=0;
    for(entity e=world;(e=next.Player(e));){
        if(is.Bot(e)){bots++;if(!firstBot)firstBot=e;}
        else if(userinfo.GetString(e,"*hero")=="hero_juliet")human=e;
    }
    if(!human || bots<7)return;
    Arena_SetReady(0,firstBot);
    Arena_SetReady(0,human);
    for(entity e=world;(e=next.Player(e));)
        if(is.Bot(e) && e!=firstBot)Arena_SetReady(0,e);
    lfRosterReady=true;
    cvar_set("bot_autoReady","1");
    print("LOOK_FPS_ROSTER Juliet + seven bots ready\n");
}
