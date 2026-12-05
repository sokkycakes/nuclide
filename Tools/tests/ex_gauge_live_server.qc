float gaugeLogAt;
__wrap void StartFrame(void) {
 prior();
 if (time < gaugeLogAt) return;
 gaugeLogAt = time + 2;
 for (entity e = world; (e = next.Player(e));) {
  ncPlayer p = (ncPlayer)e;
  print(sprintf("GAUGE_SERVER name=%s class=%s ex=%g max=%i groove=%i\n",p.netname,p.classname,p.m_ex,p.m_exMax,p.m_heroGrooveType));
 }
}
