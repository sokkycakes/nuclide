/*
 * Groove slow motion: when someone commits an EX or Drive action (anything
 * that reaches HeroActions_MarkGrooveAction), the game slows down and the
 * screen darkens, except the HUD and the players, for a short real-time
 * window.
 *
 * Server: sets the engine's sv_timescale, which Bulwark puts in serverinfo
 * so clients slow their clocks and commands to match (prediction agrees).
 * The window is measured in real seconds (gettime), so a slower game still
 * gets 0.75 s on the wall clock. Another action inside the window restarts it.
 * With Parallel Play and players in another arena, the time change would
 * slow that other match too, so only the darkening is sent then.
 *
 * Client: EV_GROOVE_SLOWMO starts the darkening; ncView::RenderView passes
 * GrooveSlowmo_DimAmount() to the renderer as VF_DIM. Players are drawn with
 * RF_NODIM, so the engine draws them again at full brightness on top, and
 * the HUD is drawn after the scene.
 *
 * Cvars (server):
 *   groove_slowmo        1 on, 0 off (no slow motion and no darkening)
 *   groove_slowmo_time   real seconds the effect lasts (0.75)
 *   groove_slowmo_scale  game speed during it (0.3 = 30%)
 *   groove_slowmo_dim    how dark the world gets, 0-1 (0.6)
 * Cvar (client): cg_grooveDim 0 turns the darkening off on that screen.
 */

var float autocvar_groove_slowmo = 1;
var float autocvar_groove_slowmo_time = 0.75f;
var float autocvar_groove_slowmo_scale = 0.3f;
var float autocvar_groove_slowmo_dim = 0.6f;

#ifdef SERVER
var float g_grooveSlowmoEnd;       /* gettime(1) at which time goes back */
var float g_grooveSlowmoRestore;   /* the sv_timescale we found */
var bool g_grooveSlowmoActive;

/* Would slowing the server slow a match this player is not in? */
static bool
GrooveSlowmo_OtherArenasPlaying(entity user)
{
	if (!g_ppInitialized) return (false);
	for (entity p = world; (p = next.Player(p));) {
		ncPlayer other = (ncPlayer)p;
		if (other.IsRealSpectator() || other.IsFakeSpectator()) continue;
		if (other.pp_instance != user.pp_instance) return (true);
	}
	return (false);
}

/* Does this client watch the arena the action happened in? */
static bool
GrooveSlowmo_Sees(entity client, entity user)
{
	if (!g_ppInitialized) return (true);
	return (((int)client.dimension_see & (1i << user.pp_instance)) != 0i);
}

void
GrooveSlowmo_Start(entity user)
{
	float duration = max(0, autocvar_groove_slowmo_time);
	if (!user || autocvar_groove_slowmo == 0 || duration <= 0) return;

	for (entity c = world; (c = next.Player(c));) {
		if (clienttype(c) != CLIENTTYPE_REAL || !GrooveSlowmo_Sees(c, user)) continue;
		WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
		WriteByte(MSG_MULTICAST, EV_GROOVE_SLOWMO);
		WriteFloat(MSG_MULTICAST, duration);
		WriteByte(MSG_MULTICAST, rint(bound(0, autocvar_groove_slowmo_dim, 1) * 255));
		msg_entity = c;
		multicast([0, 0, 0], MULTICAST_ONE_R);
	}

	float scale = bound(0.05f, autocvar_groove_slowmo_scale, 1);
	if (scale >= 1 || GrooveSlowmo_OtherArenasPlaying(user)) return;
	if (!g_grooveSlowmoActive) {
		g_grooveSlowmoRestore = cvar("sv_timescale");
		if (g_grooveSlowmoRestore <= 0) g_grooveSlowmoRestore = 1;
		g_grooveSlowmoActive = true;
		/* remembered outside the progs too, for a map change mid-effect */
		registercvar("_groove_slowmo_restore", "");
		cvar_set("_groove_slowmo_restore", ftos(g_grooveSlowmoRestore));
	}
	g_grooveSlowmoEnd = gettime(1) + duration;
	cvar_set("sv_timescale", ftos(scale * g_grooveSlowmoRestore));
}

void
GrooveSlowmo_Stop(void)
{
	if (!g_grooveSlowmoActive) return;
	g_grooveSlowmoActive = false;
	cvar_set("sv_timescale", ftos(g_grooveSlowmoRestore));
	cvar_set("_groove_slowmo_restore", "");
}

/* Once per server tick (StartFrame). */
void
GrooveSlowmo_ServerFrame(void)
{
	if (g_grooveSlowmoActive && gettime(1) >= g_grooveSlowmoEnd)
		GrooveSlowmo_Stop();
}

/* A new map: sv_timescale outlives the progs, so a map change in the middle
 * of the effect would leave the server slowed. Put back what we found. */
void
GrooveSlowmo_Init(void)
{
	string restore = cvar_string("_groove_slowmo_restore");
	if (restore == "") return;
	cvar_set("sv_timescale", restore);
	cvar_set("_groove_slowmo_restore", "");
}
#endif

#ifdef CLIENT
var bool autocvar_cg_grooveDim = true;
var float g_grooveDimStart;
var float g_grooveDimEnd;
var float g_grooveDimAmount;

void
GrooveSlowmo_Parse(void)
{
	float duration = readfloat();
	float amount = readbyte() / 255;
	float now = gettime(1);
	/* a second action inside the window keeps it dark rather than fading in again */
	if (now >= g_grooveDimEnd) g_grooveDimStart = now;
	g_grooveDimEnd = now + duration;
	g_grooveDimAmount = amount;
}

/* 0-1 darkness for this frame: a quick fade in and out at the window's ends. */
float
GrooveSlowmo_DimAmount(void)
{
	if (!autocvar_cg_grooveDim || g_grooveDimAmount <= 0) return (0);
	float now = gettime(1);
	if (now >= g_grooveDimEnd || now < g_grooveDimStart) return (0);
	float k = min(1, (now - g_grooveDimStart) / 0.06f);
	k = min(k, (g_grooveDimEnd - now) / 0.12f);
	return (g_grooveDimAmount * bound(0, k, 1));
}
#endif
