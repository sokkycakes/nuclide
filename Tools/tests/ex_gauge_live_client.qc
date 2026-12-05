float gaugeLogAt;
__wrap void CSQC_Update2D(float w, float h, bool focus) {
 prior(w,h,focus);
 if (cltime < gaugeLogAt) return;
 gaugeLogAt = cltime + 2;
 ncPlayer p = (ncPlayer)pSeat->m_ePlayer;
 if (!p) return;
 print(sprintf("GAUGE_CLIENT t=%g ex=%g max=%i groove=%i cvar=%g\n",cltime,p.m_ex,p.m_exMax,p.m_heroGrooveType,cvar("webcore_hud_ex")));
}
