/* Groove Action callout open/close staging (Bulwark, listen server).
 * Build csprogs with this file inserted before #endlist in base/src/client/progs.src,
 * then: xvfb-run bulwark -basedir NUC -game base -enginedata ENG/data -width 1920 -height 1080
 *   with a cfg: cfg_save_auto 0, sv_cheats 1, g_gametype deathmatch, map duel_alley,
 *   in 3 "cmd selecthero hero_archstiletto"; quit after ~14 s.
 * Screenshots gla_00..11.png land in base/screenshots. Delete base/bulwark.cfg after. */
float glaNext;
int glaShot;
const float glaTimes[12] = {0.02, 0.05, 0.08, 0.11, 0.14, 0.5, 0.86, 0.89, 0.92, 0.94, 0.96, 0.98};
__wrap void CSQC_Update2D(float w,float h,bool focus){
 ncPlayer pl=(ncPlayer)pSeat->m_ePlayer;
 if(cvar("pm_thirdPerson")!=1) cvar_set("pm_thirdPerson","1");
 if(pl && cltime>=7 && glaShot<12){
  float t=glaTimes[glaShot];
  pl.m_grooveLabelKind=HERO_GROOVE_ACTION_DOUBLE_LASER;
  pl.m_grooveLabelUntil=cltime+HERO_GROOVE_LABEL_TIME-t;
  if(!glaNext) glaNext=cltime+0.4;
  if(cltime>=glaNext){
   localcmd(sprintf("screenshot gla_%02i.png\n",glaShot));
   print(sprintf("GLA shot=%i t=%g\n",glaShot,t));
   glaShot++;glaNext=cltime+0.4;
  }
 }
 prior(w,h,focus);
}
