/* Exercise the actual predraw path during a recorded client demo. */
var string autocvar_demo_anim_actions = "";
bool demoAnimStarted;
float demoAnimNext;
float demoAnimUpdates;

__wrap void ncPlayer::UpdatePlayerAnimation(float dt)
{
    prior(dt);
    if (isdemo() != 0 && entnum == player_localnum + 1 && dt > 0)
        demoAnimUpdates++;
}

__wrap void ncPlayer::Physics_Run(void)
{
    if (isdemo() != 0)
        print("DEMO_ANIM_UNEXPECTED_PHYSICS\n");
    prior();
}

__wrap float ncPlayer::predraw(void)
{
    float result = prior();
    if (isdemo() != 0 && entnum == player_localnum + 1 && cltime >= demoAnimNext) {
        demoAnimNext = cltime + 0.2;
        print(sprintf("DEMO_ANIM owner=%g updates=%g frame=%g clock=%g speed=%g health=%g\n",
            entnum, demoAnimUpdates, frame, frame1time, vlen(velocity), health));
    }
    return result;
}

__wrap void CSQC_UpdateView(float w, float h, float focus)
{
    prior(w, h, focus);
    if (!demoAnimStarted && autocvar_demo_anim_actions != "") {
        for (entity e = world; (e = nextent(e));) {
            if (e.entnum == player_localnum + 1 && e._isPlayer) {
                demoAnimStarted = true;
                localcmd(sprintf("exec %s\n", autocvar_demo_anim_actions));
                break;
            }
        }
    }
}
