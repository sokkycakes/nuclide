/* Capture-only: retain a constant live roster while bots keep attacking. */
__wrap void StartFrame(void)
{
    prior();
    for(entity e=world;(e=next.Player(e));){
        ncPlayer p=(ncPlayer)e;
        if(p.health>0)
            p.flags |= FL_GODMODE;
    }
}
