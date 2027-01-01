/* Groove Action callout open/close staging (Bulwark, listen server).
 * Build csprogs with this file inserted before #endlist in base/src/client/progs.src,
 * then: xvfb-run bulwark -basedir NUC -game base -enginedata ENG/data -width 1920 -height 1080
 *   with a cfg: cfg_save_auto 0, sv_cheats 1, g_gametype deathmatch, map duel_alley,
 *   in 3 "cmd selecthero hero_archstiletto"; quit after ~14 s.
 * Sets the callout state in CSQC_UpdateView, before the view draws it.
 * Screenshots gla_00..11.png land in base/screenshots. Delete base/bulwark.cfg after. */
float glaNext;
int glaShot;
const float glaTimes[12] = {0.005, 0.03, 0.06, 0.08, 0.11, 0.14, 0.5, 0.89, 0.92, 0.95, 0.98, 0.995};
bool glaShotTaken;
__wrap void CSQC_UpdateView(float w,float h,float focus){
 ncPlayer pl=(ncPlayer)pSeat->m_ePlayer;
 if(cvar("pm_thirdPerson")!=1) cvar_set("pm_thirdPerson","1");
 if(pl && cltime>=7 && glaShot<12){
  float t=glaTimes[glaShot];
  pl.m_grooveLabelKind=HERO_GROOVE_ACTION_DOUBLE_LASER;
  pl.m_grooveLabelUntil=cltime+HERO_GROOVE_LABEL_TIME-t;
  if(!glaNext) glaNext=cltime+0.4;
  /* the screenshot command runs later, so hold each moment past it */
  if(cltime>=glaNext && !glaShotTaken){
   localcmd(sprintf("screenshot gla_%02i.png\n",glaShot));
   print(sprintf("GLA shot=%i t=%g\n",glaShot,t));
   glaShotTaken=true;glaNext=cltime+0.3;
  } else if(cltime>=glaNext){
   glaShot++;glaShotTaken=false;glaNext=cltime+0.3;
  }
 }
 prior(w,h,focus);
}
