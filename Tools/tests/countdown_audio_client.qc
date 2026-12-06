/* Observe real network sound events without suppressing mixer playback. */
float CSQC_Event_Sound(float ent, float channel, string sample, float volume,
    float attenuation, vector position, float pitch, float flags)
{
    if (substring(sample, 0, 16) == "common/countdown") {
        print(sprintf("COUNTDOWN_AUDIO %s volume=%g attenuation=%g recipient=%g local=%g\n",
            sample, volume, attenuation, ent, player_localentnum));
        if (volume != 1 || attenuation != 0 || ent != player_localentnum)
            print("COUNTDOWN_AUDIO_FAIL volume_or_recipient\n");
    }
    return false;
}
