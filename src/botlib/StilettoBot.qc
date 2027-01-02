/*
 * Stiletto arena bot brain.
 *
 * The stock ncBot::RunAI is a Half-Life style deathmatch brain: it crouches,
 * stands still against healthy enemies and only ever presses PRIMARY/JUMP/
 * CROUCH. Stiletto heroes are 4 HP platform fighters with melee, thrown
 * projectiles, guard/parry, hero tools, air dashes, wall jumps, goomba stomps
 * and a duel reaper that kills anyone who stops moving. This brain replaces
 * RunAI for any player spawned from a hero_* entityDef.
 *
 * Phase 1: line-of-sight chase, constant movement, orbit strafing, melee
 *          inside reach, thrown-weapon volleys with gravity lead, reactive
 *          jumps / wall jumps / air dashes, stuck recovery, spawn roaming.
 * Phase 2: threat reads (incoming projectiles, melee lunges) that raise guard
 *          after a human-like reaction time, only sometimes timed for the
 *          parry window, and only while guard HP can still absorb
 *          a hit (guard HP is per-life, no regen); per-hero kits — Vagrant warpknife
 *          throw/teleport/charge, Collier reloads + grapple, Archstiletto
 *          lunge charge + axe, Juliet stored charge with dodge cancel;
 *          goomba stomp attempts and avoidance; Freeze Tag rescue of frozen
 *          teammates.
 *
 * Tuning cvars (server side):
 *   bot_stiletto            1   master switch; 0 falls back to the stock brain
 *   bot_stiletto_meleeRange 0   override melee reach (0 = per-hero table)
 *   bot_stiletto_rangedMin  140 do not fire the primary when closer than this
 *   bot_stiletto_rangedMax  900 do not fire the primary when further than this
 *   bot_stiletto_orbit      260 preferred fighting distance for strafing
 *   bot_stiletto_useTool    1   hero tool use (warpknife / grapple / lunge)
 *   bot_stiletto_guard      1   guard / parry reads
 *   bot_stiletto_guardChance   -1  chance to guard a projectile it sees coming
 *                                  (-1 = by bot_skill: 0.55 / 0.75 / 0.9)
 *   bot_stiletto_parryChance   -1  chance a guard is timed for a Perfect Guard;
 *                                  the rest go up early and only block
 *                                  (-1 = by bot_skill: 0.05 / 0.15 / 0.3)
 *   bot_stiletto_guardReaction -1  seconds before the bot can react to a new
 *                                  projectile, +-30% per threat
 *                                  (-1 = by bot_skill: 0.32 / 0.22 / 0.15)
 *   bot_stiletto_followDelay   -1  Vagrant: seconds (+-40%) before acting on a
 *                                  new opening: a warpknife stuck in the
 *                                  target, or the end of a warp lockout
 *                                  (-1 = by bot_skill: 0.55 / 0.4 / 0.25)
 *   bot_stiletto_phaseChance   -1  Vagrant: chance to take a phase charge when
 *                                  it gets the opening; otherwise it waits
 *                                  1.2 to 2.5 s and rolls again
 *                                  (-1 = by bot_skill: 0.4 / 0.65 / 0.85)
 *   bot_stiletto_actionGap     -1  Vagrant: seconds (+-30%) between two
 *                                  different attacks (throw, warpknife, melee)
 *                                  (-1 = by bot_skill: 0.7 / 0.45 / 0.27)
 *   bot_stiletto_aimTrack      -1  Vagrant: how often the throw lead re-reads
 *                                  the target's velocity, +-20%, with +-20%
 *                                  error per read (-1 = by bot_skill:
 *                                  0.5 / 0.35 / 0.2)
 *   bot_stiletto_stomp      1   goomba stomp attempts
 *   bot_stiletto_debug      0   console trace
 *   bot_skill               1-3 reaction time, aim error, parry timing
 */

#ifdef SERVER
var bool autocvar_bot_stiletto = true;
var float autocvar_bot_stiletto_meleeRange = 0.0f;
var float autocvar_bot_stiletto_rangedMin = 140.0f;
var float autocvar_bot_stiletto_rangedMax = 900.0f;
var float autocvar_bot_stiletto_orbit = 260.0f;
var bool autocvar_bot_stiletto_useTool = true;
var bool autocvar_bot_stiletto_guard = true;
var float autocvar_bot_stiletto_guardChance = -1.0f;
var float autocvar_bot_stiletto_parryChance = -1.0f;
var float autocvar_bot_stiletto_guardReaction = -1.0f;
var bool autocvar_bot_stiletto_stomp = true;
var float autocvar_bot_stiletto_followDelay = -1.0f;
var float autocvar_bot_stiletto_phaseChance = -1.0f;
var float autocvar_bot_stiletto_actionGap = -1.0f;
var float autocvar_bot_stiletto_aimTrack = -1.0f;
var bool autocvar_bot_stiletto_debug = false;

#define STB_WISHSPEED		400.0f
#define STB_KNIFE_SPEED		1100.0f
#define STB_KNIFE_GRAVITY	(800.0f * 0.8f)
#define STB_MEMORY_TIME		4.0f
#define STB_GOAL_REACHED	72.0f
#define STB_ROAM_TIMEOUT	8.0f
#define STB_STUCK_SPEED		60.0f
#define STB_STUCK_TIME		0.45f
#define STB_THREAT_SCAN		0.05f
#define STB_GUARD_MAX_HOLD	0.6f

/* hero kits */
#define STB_HERO_GENERIC	0
#define STB_HERO_COLLIER	1
#define STB_HERO_VAGRANT	2
#define STB_HERO_ARCH		3
#define STB_HERO_JULIET		4

/* tools */
#define STB_TOOL_NONE		0
#define STB_TOOL_GRAPPLE	1
#define STB_TOOL_LUNGE		2
#define STB_TOOL_WARPKNIFE	3

/* Juliet charge state */
#define STB_JUL_IDLE		0
#define STB_JUL_CHARGING	1

#define STBLog(...) if (autocvar_bot_stiletto_debug) print(sprintf("%f ^xF50stiletto-bot^7 %s: %s\n", time, netname, sprintf(__VA_ARGS__)))

bool
ncBot::StilettoBotEnabled(void)
{
	if (autocvar_bot_stiletto == false) {
		return (false);
	}

	/* every roster hero inherits hero_base; plain "player" keeps the stock brain */
	return (substring(classname, 0, 5) == "hero_") ? true : false;
}

/* skill 1..3 -> reaction delay in seconds */
static float
StilettoBot_ReactionTime(void)
{
	switch (cvar("bot_skill")) {
	case 1:
		return (0.45f);
	case 3:
		return (0.12f);
	default:
		return (0.25f);
	}
}

/* skill 1..3 -> aim wobble in world units at 512 units */
static float
StilettoBot_AimError(void)
{
	switch (cvar("bot_skill")) {
	case 1:
		return (56.0f);
	case 3:
		return (10.0f);
	default:
		return (28.0f);
	}
}

/* Guard timing (sokky 2026-12-30: the bot Perfect Guarded far too often and
   too consistently). It used to raise guard a fixed lead before every
   projectile it could see, with no reaction time, so most shots landed in the
   HERO_GUARD_PARRY_TIME (0.1 s) window. Now each new threat gets one plan:
   whether to guard at all, how soon it can react, and whether this guard is
   timed for a Perfect Guard or goes up early and just blocks. */

/* chance to guard a projectile at all */
static float
StilettoBot_GuardChance(void)
{
	if (autocvar_bot_stiletto_guardChance >= 0.0f) {
		return (bound(0.0f, autocvar_bot_stiletto_guardChance, 1.0f));
	}
	switch (cvar("bot_skill")) {
	case 1:
		return (0.55f);
	case 3:
		return (0.9f);
	default:
		return (0.75f);
	}
}

/* chance a guard is timed to land inside the perfect-parry window */
static float
StilettoBot_ParryChance(void)
{
	if (autocvar_bot_stiletto_parryChance >= 0.0f) {
		return (bound(0.0f, autocvar_bot_stiletto_parryChance, 1.0f));
	}
	switch (cvar("bot_skill")) {
	case 1:
		return (0.05f);
	case 3:
		return (0.3f);
	default:
		return (0.15f);
	}
}

/* seconds from first seeing a projectile to being able to react */
static float
StilettoBot_GuardReaction(void)
{
	if (autocvar_bot_stiletto_guardReaction >= 0.0f) {
		return (autocvar_bot_stiletto_guardReaction);
	}
	switch (cvar("bot_skill")) {
	case 1:
		return (0.32f);
	case 3:
		return (0.15f);
	default:
		return (0.22f);
	}
}

/* Vagrant fairness (sokky 2027-01-01: the Vagrant bot felt too hard).
   Measured: it obeyed every cooldown, but it took each opening on the first
   legal frame (phase charge 0.2 to 0.4 s after the warpknife stuck, the next
   hit on the frame the lockout ended), threw knife and warpknife on the same
   frame, led throws with the target's exact velocity, and bot_skill changed
   none of that. These give it a human-ish delay, a chance to pass on the
   phase, one attack per decision and a lagging read of the target's motion.
   Report: https://claude.ai/artifact/Nw49Vri6tdEu7YrkGDhHHT */
#define STB_ACT_NONE	0
#define STB_ACT_THROW	1
#define STB_ACT_WARP	2
#define STB_ACT_MELEE	3

static float
StilettoBot_BySkill(float overrideValue, float s1, float s2, float s3)
{
	if (overrideValue >= 0.0f) {
		return (overrideValue);
	}
	switch (cvar("bot_skill")) {
	case 1:
		return (s1);
	case 3:
		return (s3);
	default:
		return (s2);
	}
}

static float
StilettoBot_FollowDelay(void)
{
	return (StilettoBot_BySkill(autocvar_bot_stiletto_followDelay, 0.55f, 0.4f, 0.25f) * random(0.6f, 1.4f));
}

static float
StilettoBot_PhaseChance(void)
{
	return (bound(0.0f, StilettoBot_BySkill(autocvar_bot_stiletto_phaseChance, 0.4f, 0.65f, 0.85f), 1.0f));
}

static float
StilettoBot_ActionGap(void)
{
	return (StilettoBot_BySkill(autocvar_bot_stiletto_actionGap, 0.7f, 0.45f, 0.27f) * random(0.7f, 1.3f));
}

static float
StilettoBot_AimTrack(void)
{
	return (StilettoBot_BySkill(autocvar_bot_stiletto_aimTrack, 0.5f, 0.35f, 0.2f) * random(0.8f, 1.2f));
}

/* may a Vagrant bot start an attack of this kind now? */
static bool
StilettoBot_ActReady(ncBot me, int kind)
{
	if (time < me.m_stbFollowAt) {
		return (false);
	}
	if (me.m_stbLastActKind != STB_ACT_NONE && me.m_stbLastActKind != kind
		&& time < me.m_stbActGapUntil) {
		return (false);
	}
	return (true);
}

static void
StilettoBot_ActUsed(ncBot me, int kind)
{
	me.m_stbLastActKind = kind;
	me.m_stbActGapUntil = time + StilettoBot_ActionGap();
}

/* Roll the plan for a newly seen threat. The predicted impact is to the
   bot's centre, a little after the real touch, so the parry lead (0.04 to
   0.09 s) lands inside the 0.1 s window and the early lead (0.17 to 0.4 s)
   lands outside it. */
static void
StilettoBot_PlanGuard(ncBot me, float eta, bool meleeRead)
{
	me.m_stbPlanEnt = me.m_stbThreatEnt;
	me.m_stbPlanImpact = time + eta;
	me.m_stbPlanDone = 0.0f;

	/* melee reads are already a gamble on position, not a reaction to a
	   swing, so they go up at once and are not timed for a parry */
	if (meleeRead) {
		me.m_stbPlanReactAt = time;
		me.m_stbPlanLead = 1.0f;
		return;
	}

	if (random() >= StilettoBot_GuardChance()) {
		me.m_stbPlanDone = 1.0f;
		if (autocvar_bot_stiletto_debug) {
			print(sprintf("%f ^xF50stiletto-bot^7 %s: guard: letting projectile through (eta %.2fs)\n",
				time, me.netname, eta));
		}
		return;
	}

	me.m_stbPlanReactAt = time + StilettoBot_GuardReaction() * random(0.7f, 1.3f);

	if (random() < StilettoBot_ParryChance()) {
		me.m_stbPlanLead = random(0.04f, 0.09f);
	} else {
		me.m_stbPlanLead = random(0.17f, 0.4f);
	}
}

/* A raised guard only absorbs a hit for free while guard HP remains (and, on
   the Drive groove, a Drive pip to pay for it). With no guard HP left the next
   blocked hit is a Guard Break stun, so the bot must not raise guard then. */
static bool
StilettoBot_CanBlock(ncPlayer pl)
{
	if (pl.m_heroGuardHP <= 0) {
		return (false);
	}
	if (pl.m_heroGrooveType == HERO_GROOVE_DRIVE && autocvar_groove_drive_guardCost != 0
	    && pl.m_drive < HERO_DRIVE_PIP_COST) {
		return (false);
	}
	return (true);
}

static int
StilettoBot_HeroKit(string heroClass)
{
	switch (heroClass) {
	case "hero_collier":
		return (STB_HERO_COLLIER);
	case "hero_vagrant":
		return (STB_HERO_VAGRANT);
	case "hero_archstiletto":
	case "hero_archstiletto_boss":
		return (STB_HERO_ARCH);
	case "hero_juliet":
		return (STB_HERO_JULIET);
	default:
		return (STB_HERO_GENERIC);
	}
}

static float
StilettoBot_MeleeReach(int kit)
{
	if (autocvar_bot_stiletto_meleeRange > 0.0f) {
		return (autocvar_bot_stiletto_meleeRange);
	}

	switch (kit) {
	case STB_HERO_COLLIER:
		return (60.0f);
	case STB_HERO_VAGRANT:
		return (80.0f);
	case STB_HERO_ARCH:
		return (115.0f);
	case STB_HERO_JULIET:
		return (0.0f);	/* no auxiliary melee */
	default:
		return (72.0f);
	}
}

static bool
StilettoBot_Teamplay(void)
{
	ncRuleDelegate rules = (ncRuleDelegate)g_grMode;

	if (rules && rules.IsTeamplay()) {
		return (true);
	}
	return (cvar("teamplay") > 0) ? true : false;
}

static bool
StilettoBot_ValidTarget(entity me, entity w)
{
	ncEntity target = (ncEntity)w;

	if (w == me || w == world) {
		return (false);
	}
	if (!(w.flags & FL_CLIENT)) {
		return (false);
	}
	if (is.Player(w) == false) {
		return (false);
	}
	if (w.health <= 0) {
		return (false);
	}
	/* waiting / fake spectators are non-solid ghosts */
	if (w.solid == SOLID_NOT || w.takedamage != DAMAGE_YES) {
		return (false);
	}
	if (target.HasVFlags(VFL_FAKESPEC)) {
		return (false);
	}
	/* frozen freeze-tag bodies are not worth hitting */
	if (target.HasVFlags(VFL_INCAPACITATED)) {
		return (false);
	}
	/* every arena mode registers teams (duel: internal duelist slots,
	   archstiletto: boss vs challengers, freeze tag: 2v2), so ask the rules
	   rather than the classic teamplay cvar. Warmup parks everyone on the
	   waiting team, which also means no pointless warmup brawling. */
	if (StilettoBot_Teamplay() && w.team == me.team) {
		return (false);
	}

	return (true);
}

static bool
StilettoBot_CanSee(ncBot me, entity w)
{
	traceline(me.GetEyePos(), w.origin + [0, 0, 8], MOVE_NORMAL, me);

	if (trace_ent == w || trace_fraction >= 1.0f) {
		return (true);
	}

	/* try the head, players peek over ledges */
	traceline(me.GetEyePos(), w.origin + [0, 0, 28], MOVE_NORMAL, me);
	return (trace_ent == w || trace_fraction >= 1.0f) ? true : false;
}

static bool
StilettoBot_IsProjectile(entity e, entity me)
{
	if (e.owner == me || e == me) {
		return (false);
	}
	if (substring(e.classname, 0, 11) == "projectile_") {
		return (true);
	}
	if (e.owner != world && e.solid == SOLID_BBOX && e.modelindex) {
		if (e.movetype == MOVETYPE_FLYMISSILE || e.movetype == MOVETYPE_TOSS
			|| e.movetype == MOVETYPE_BOUNCE || e.movetype == MOVETYPE_FLY) {
			return (true);
		}
	}
	return (false);
}

entity
ncBot::StilettoBotFindTarget(void)
{
	entity best = __NULL__;
	float bestDist = COST_INFINITE;

	for (entity w = world; (w = next.Player(w));) {
		float dist;

		if (StilettoBot_ValidTarget(this, w) == false) {
			continue;
		}

		dist = vlen(w.origin - origin);

		/* visible enemies are strongly preferred */
		if (StilettoBot_CanSee(this, w) == false) {
			dist += 4096.0f;
		}

		if (dist < bestDist) {
			bestDist = dist;
			best = w;
		}
	}

	return (best);
}

/* Freeze Tag: nearest frozen teammate we could thaw. */
static entity
StilettoBot_FrozenTeammate(ncBot me)
{
	entity best = __NULL__;
	float bestDist = COST_INFINITE;

	if (StilettoBot_Teamplay() == false) {
		return (__NULL__);
	}

	for (entity w = world; (w = next.Player(w));) {
		ncEntity body = (ncEntity)w;
		float dist;

		if (w == me || w.team != me.team) {
			continue;
		}
		if (body.HasVFlags(VFL_INCAPACITATED) == false) {
			continue;
		}
		dist = vlen(w.origin - me.origin);
		if (dist < bestDist) {
			bestDist = dist;
			best = w;
		}
	}

	return (best);
}

vector
ncBot::StilettoBotPickRoamGoal(void)
{
	entity candidates[32];
	int count = 0i;

	/* prefer the waypoint graph when the map has a real one */
	if (g_nodeCount > 3i) {
		return (Route_SelectDestination(this));
	}

	/* prefer spawns a real distance away so we cross the arena instead of
	   shuffling between neighbouring pads */
	for (entity e = world; (e = find(e, ::classname, "info_player_deathmatch"));) {
		if (vlen(e.origin - origin) < 384.0f) {
			continue;
		}
		if (count < 32i) {
			candidates[count] = e;
			count++;
		}
	}

	if (count == 0i) {
		for (entity e = world; (e = find(e, ::classname, "info_player_deathmatch"));) {
			if (vlen(e.origin - origin) < 128.0f) {
				continue;
			}
			if (count < 32i) {
				candidates[count] = e;
				count++;
			}
		}
	}

	if (count > 0i) {
		int pick = (int)floor(random(0, count));
		if (pick >= count) {
			pick = count - 1i;
		}
		return (candidates[pick].origin);
	}

	/* no spawns: wander somewhere in front of us */
	makevectors([0, random(0, 360), 0]);
	return (origin + v_forward * 512.0f);
}

void
ncBot::StilettoBotOnPain(entity attacker)
{
	m_stbPainTime = time;
	STBLog("took a hit, health now %d", health);
	/* break the current orbit so we do not eat the follow-up */
	m_stbStrafeTime = 0.0f;
	m_stbNextHop = 0.0f;

	if (attacker && attacker != this && StilettoBot_ValidTarget(this, attacker)) {
		m_stbLastSeen = attacker.origin;
		m_stbLastSeenTime = time;
	}
}

/* Scan for things about to hit us. Returns seconds until impact, or -1.
   Sets m_stbThreatFrom to the attacker's/projectile's position. */
static float
StilettoBot_ThreatETA(ncBot me, entity target, float meleeReachOfEnemy)
{
	float best = -1.0f;
	vector myCenter = me.origin + [0, 0, 16];

	/* projectiles heading our way */
	for (entity e = world; (e = nextent(e));) {
		vector toMe;
		vector dir;
		float speed, dist, closing, eta, miss;

		if (StilettoBot_IsProjectile(e, me) == false) {
			continue;
		}

		speed = vlen(e.velocity);
		if (speed < 120.0f) {
			continue;
		}

		toMe = myCenter - e.origin;
		dist = vlen(toMe);
		if (dist > 1200.0f || dist < 1.0f) {
			continue;
		}

		dir = normalize(e.velocity);
		closing = dir * normalize(toMe);
		if (closing < 0.85f) {
			continue;
		}

		/* perpendicular miss distance at closest approach */
		miss = vlen(toMe - dir * (toMe * dir));
		if (miss > 56.0f) {
			continue;
		}

		eta = dist / speed;
		if (best < 0.0f || eta < best) {
			best = eta;
			me.m_stbThreatFrom = e.origin;
			me.m_stbThreatEnt = e;
		}
	}

	me.m_stbThreatMelee = 0.0f;

	/* enemy closing in for a melee: inside their reach plus one step, facing
	   us. We cannot see their inputs, so this is a read, not a reaction:
	   gamble on it some of the time (skill scaled) rather than turtling. */
	if (target && best < 0.0f) {
		vector toMeFlat = me.origin - target.origin;
		float dist = vlen(toMeFlat);

		if (dist < meleeReachOfEnemy + 48.0f) {
			float facing = normalize(toMeFlat) * anglesToForward(target.v_angle);
			float closingSpeed = normalize(toMeFlat) * target.velocity;
			float gamble = 0.3f;

			switch (cvar("bot_skill")) {
			case 1:
				gamble = 0.15f;
				break;
			case 3:
				gamble = 0.5f;
				break;
			default:
				gamble = 0.3f;
			}

			if (facing > 0.8f && (closingSpeed > 60.0f || dist < meleeReachOfEnemy) && random() < gamble) {
				best = (dist < meleeReachOfEnemy) ? 0.08f : 0.2f;
				me.m_stbThreatFrom = target.origin;
				me.m_stbThreatEnt = target;
				me.m_stbThreatMelee = 1.0f;
			}
		}
	}

	return (best);
}

void
ncBot::StilettoRunAI(void)
{
	ncPlayer pl = (ncPlayer)this;
	entity target;
	bool targetVisible = false;
	bool haveGoal = false;
	bool guarding = false;
	bool holdStill = false;
	bool onGround, onWall;
	vector goal = g_vec_null;
	vector aimPos = g_vec_null;
	vector wishDir = g_vec_null;
	vector toTarget = g_vec_null;
	float dist = -1.0f;
	float horizDist = -1.0f;
	float heightDiff = 0.0f;
	float speed;
	float lerp;
	int kit;
	int tool;
	float meleeReach;
	string toolName;

	/* start every frame from a clean input set; keep our view angles */
	input_buttons = 0;
	input_movevalues = g_vec_null;
	input_angles = v_angle;

	/* dead or a waiting spectator: the arena director owns respawns, but it
	   only answers a fresh PRIMARY press (see ncPlayer::SharedInputFrame),
	   so tap it on alternating frames */
	if (IsAlive() == false) {
		SetEnemy(__NULL__);
		m_stbStuckTime = 0.0f;
		m_stbGoalTime = 0.0f;
		m_stbGuardUntil = 0.0f;
		m_stbPlanImpact = 0.0f;
		m_stbToolHoldUntil = 0.0f;
		m_stbJulietState = 0;
		m_stbFollowAt = 0.0f;
		m_stbWasLocked = 0.0f;
		m_stbLastActKind = STB_ACT_NONE;
		m_stbPhaseKnife = __NULL__;
		m_stbLeadEnt = __NULL__;
		if (m_stbGuardActive) {
			HeroActions_SetGuardHeld(pl, false);
			m_stbGuardActive = 0.0f;
		}
		m_iAttackMode = 1 - m_iAttackMode;
		if (m_iAttackMode) {
			input_buttons |= INPUT_PRIMARY;
		}
		button0 = input_buttons & INPUT_PRIMARY;
		button2 = 0;
		movement = g_vec_null;
		return;
	}

	/* frozen (freeze tag): nothing to do until a teammate thaws us */
	if (HasVFlags(VFL_INCAPACITATED)) {
		button0 = 0;
		button2 = 0;
		movement = g_vec_null;
		return;
	}

	if (autocvar_bot_pause) {
		return;
	}

	kit = StilettoBot_HeroKit(classname);
	/* The def lookup re-tokenizes the hero def; resolve once per hero class
	   rather than every AI tick (server-side temp-string churn). */
	if (m_stbToolClass != classname) {
		toolName = GetDefString("hero_tool");
		if (toolName == "warpknife") {
			m_stbToolKind = STB_TOOL_WARPKNIFE;
		} else if (toolName == "lunge") {
			m_stbToolKind = STB_TOOL_LUNGE;
		} else if (toolName == "none" || toolName == "" || toolName == "juliet") {
			/* juliet: bank-charge tool has no bot logic yet. */
			m_stbToolKind = STB_TOOL_NONE;
		} else {
			m_stbToolKind = STB_TOOL_GRAPPLE;
		}
		m_stbToolClass = classname;
	}
	tool = m_stbToolKind;
	meleeReach = StilettoBot_MeleeReach(kit);
	/* Vagrant without the knife in hand swings unarmed, much shorter */
	if (kit == STB_HERO_VAGRANT && autocvar_bot_stiletto_meleeRange <= 0.0f
		&& !HeroActions_VagrantArmed(pl)) {
		meleeReach = min(meleeReach, autocvar_vagrant_unarmedRange * 0.9f);
	}

	/* Vagrant: the end of a warp transit or its recovery is an opening; a
	   person needs a moment to see it before acting on it */
	if (kit == STB_HERO_VAGRANT) {
		float warpLocked = (pl.m_heroWarpTime > 0.0f || pl.m_heroWarpRecovery > 0.0f) ? 1.0f : 0.0f;

		if (m_stbWasLocked && !warpLocked) {
			m_stbFollowAt = time + StilettoBot_FollowDelay();
			STBLog("warp lockout over, next attack in %.2fs", m_stbFollowAt - time);
		}
		m_stbWasLocked = warpLocked;
	}

	/* ncPlayer::Pain does not chain to ncBot::Pain, so detect hits by health */
	if (health < m_stbLastHealth) {
		StilettoBotOnPain(m_eTarget);
	}
	m_stbLastHealth = health;

	onGround = (flags & FL_ONGROUND) ? true : false;
	onWall = (m_nuclideFlags & VFL_STILETTO_WALL) ? true : false;
	speed = vlen([velocity[0], velocity[1], 0]);

	/* -------- 1. target acquisition, gated by reaction time -------- */
	target = m_eTarget;

	if (target && StilettoBot_ValidTarget(this, target) == false) {
		target = __NULL__;
		SetEnemy(__NULL__);
	}

	if (time >= m_stbNextScan) {
		entity found = StilettoBotFindTarget();
		m_stbNextScan = time + StilettoBot_ReactionTime();

		if (found) {
			/* switch when we have nobody, or the new one is visible and ours is not */
			if (!target) {
				SetEnemy(found);
				target = found;
				STBLog("target %s (%s, team %d vs mine %d)", found.netname, found.classname, found.team, team);
			} else if (found != target && StilettoBot_CanSee(this, found)
				&& StilettoBot_CanSee(this, target) == false) {
				SetEnemy(found);
				target = found;
			}
		}
	}

	if (target) {
		targetVisible = StilettoBot_CanSee(this, target);
		toTarget = target.origin - origin;
		dist = vlen(toTarget);
		horizDist = vlen([toTarget[0], toTarget[1], 0]);
		heightDiff = toTarget[2];
		m_flEnemyDist = dist;

		if (targetVisible) {
			m_stbLastSeen = target.origin;
			m_stbLastSeenTime = time;
		}
	} else {
		m_flEnemyDist = -1.0f;
	}

	/* -------- 2. threat reads -> guard / parry -------- */
	if (autocvar_bot_stiletto_guard && time >= m_stbNextThreatScan) {
		float eta;
		float enemyReach = 90.0f;

		m_stbNextThreatScan = time + STB_THREAT_SCAN;

		if (target) {
			enemyReach = StilettoBot_MeleeReach(StilettoBot_HeroKit(target.classname));
			if (enemyReach <= 0.0f) {
				enemyReach = 64.0f;
			}
		}

		eta = StilettoBot_ThreatETA(this, target, enemyReach);

		if (eta < 0.0f) {
			m_stbPlanImpact = 0.0f;
		} else if (m_stbPlanImpact <= 0.0f || m_stbThreatEnt != m_stbPlanEnt
			|| m_stbThreatMelee > 0.0f) {
			/* a new threat (melee reads are re-rolled every scan) */
			StilettoBot_PlanGuard(this, eta, m_stbThreatMelee > 0.0f);
		} else {
			/* same projectile: refresh the impact estimate */
			m_stbPlanImpact = time + eta;
		}
	}

	/* act on the plan every frame, not only on scans: the parry window is
	   shorter than the scan interval */
	if (autocvar_bot_stiletto_guard && m_stbPlanImpact > 0.0f && !m_stbPlanDone
		&& time >= m_stbPlanReactAt && time >= m_stbPlanImpact - m_stbPlanLead
		&& time >= m_stbNextGuard && m_stbGuardUntil <= time && !m_stbToolHoldUntil
		&& pl.m_julietDashRecovery <= 0.0f) {
		bool meleeThreat = (m_stbThreatMelee > 0.0f);
		/* do not guard a melee read when our own swing is ready: trade instead */
		bool ownSwingReady = (meleeThreat && meleeReach > 0.0f
			&& dist >= 0.0f && dist <= meleeReach && time >= m_stbNextMelee);

		/* commit to a short guard only while a block can still absorb the
		   hit; with guard HP gone the gamble just costs attack time */
		if (StilettoBot_CanBlock(pl) && !ownSwingReady) {
			float toImpact = max(0.0f, m_stbPlanImpact - time);

			m_stbPlanDone = 1.0f;
			m_stbGuardUntil = time + min(STB_GUARD_MAX_HOLD, toImpact + random(0.18f, 0.32f));
			m_stbNextGuard = m_stbGuardUntil + 0.35f + (3 - bound(1, cvar("bot_skill"), 3)) * 0.2f;
			/* melee reads are guesses; space them out */
			if (meleeThreat) {
				m_stbNextGuard += 1.0f;
			}
			STBLog("guard: %s threat in %.2fs (lead %.2f)", meleeThreat ? "melee" : "projectile",
				toImpact, m_stbPlanLead);
		}
	}

	/* a block that spent the last guard HP ends the hold: staying up only
	   locks us out of attacking */
	if (m_stbGuardUntil > time && !StilettoBot_CanBlock(pl)) {
		m_stbGuardUntil = 0.0f;
		STBLog("guard: out of guard HP, releasing");
	}

	if (m_stbGuardUntil > time) {
		guarding = true;
	}

	if (guarding && !m_stbGuardActive) {
		HeroActions_SetGuardHeld(pl, true);
		m_stbGuardActive = 1.0f;
	} else if (!guarding && m_stbGuardActive) {
		HeroActions_SetGuardHeld(pl, false);
		m_stbGuardActive = 0.0f;
	} else if (guarding && pl.m_archGrabWindow > 0.0f && target && targetVisible
	    && vlen(target.origin - origin) < 240.0f) {
		/* ArchStiletto just blocked a hit: Guard straight into the grab */
		ArchCharge_ToolPress(pl);
	} else if (guarding) {
		/* the server expires guard 1.5 s after the last held update */
		HeroActions_SetGuardHeld(pl, true);
	}

	/* -------- 3. pick the movement goal -------- */
	if (target && targetVisible) {
		goal = target.origin;
		haveGoal = true;
	} else if (m_stbLastSeenTime > 0.0f && (time - m_stbLastSeenTime) < STB_MEMORY_TIME) {
		/* run to where we last saw them */
		goal = m_stbLastSeen;
		haveGoal = true;

		if (vlen([goal[0] - origin[0], goal[1] - origin[1], 0]) < STB_GOAL_REACHED) {
			m_stbLastSeenTime = 0.0f;
			haveGoal = false;
		}
	}

	if (haveGoal == false) {
		entity frozen = StilettoBot_FrozenTeammate(this);

		if (frozen) {
			/* stand on the frozen teammate until they thaw */
			goal = frozen.origin;
			haveGoal = true;
			if (vlen(goal - origin) < 48.0f) {
				holdStill = true;
			}
		}
	}

	if (haveGoal == false) {
		/* roam between spawn points so the reaper never catches us idle */
		if (time >= m_stbGoalTime
			|| vlen([m_stbGoal[0] - origin[0], m_stbGoal[1] - origin[1], 0]) < STB_GOAL_REACHED) {
			m_stbGoal = StilettoBotPickRoamGoal();
			m_stbGoalTime = time + STB_ROAM_TIMEOUT;
			STBLog("new roam goal %v", m_stbGoal);
		}
		goal = m_stbGoal;
		haveGoal = true;
	}

	/* -------- 4. steering -------- */
	wishDir = [goal[0] - origin[0], goal[1] - origin[1], 0];

	if (vlen(wishDir) > 1.0f) {
		wishDir = normalize(wishDir);
	} else {
		wishDir = g_vec_null;
	}

	if (target && targetVisible) {
		vector side;
		bool stompLane = false;

		/* re-roll the orbit direction now and then, and after taking a hit */
		if (time >= m_stbStrafeTime) {
			m_stbStrafeDir = (random() < 0.5f) ? -1.0f : 1.0f;
			m_stbStrafeTime = time + random(0.6f, 1.5f);
		}

		side = [-wishDir[1], wishDir[0], 0] * m_stbStrafeDir;

		if (autocvar_bot_stiletto_stomp) {
			/* they are below us: line up over their head */
			if (heightDiff < -80.0f && horizDist < 220.0f && !onGround) {
				stompLane = true;
			}
			/* they are above and coming down on us: get out from under */
			if (heightDiff > 64.0f && horizDist < 96.0f && target.velocity[2] < -150.0f) {
				wishDir = normalize(side * 1.0f - wishDir * 0.6f);
				m_stbStrafeTime = time + 0.4f;
				STBLog("stomp incoming, sidestep");
			}
		}

		if (stompLane) {
			/* pure pursuit of their xy while falling */
			wishDir = (vlen(wishDir) > 0.1f) ? wishDir : g_vec_null;
		} else if (guarding || ArchGrab_EscapeLocked(pl)) {
			/* hold ground while blocking, or while an escaped grab keeps us
			   from attacking; back off slightly */
			wishDir = normalize(side * 0.6f - wishDir * 0.4f);
		} else if (dist <= meleeReach * 1.1f && meleeReach > 0.0f) {
			/* inside reach: keep pressing in with a little sidestep */
			wishDir = normalize(wishDir * 1.0f + side * 0.35f);
		} else if (kit == STB_HERO_JULIET && pl.m_julietChargeLevel < 0.85f
			&& horizDist < 300.0f && fabs(heightDiff) < 64.0f) {
			/* Juliet has no melee: keep range unless carrying a full orb,
			   which is a close-range zoning shot */
			wishDir = normalize(side * 1.0f - wishDir * 0.5f);
		} else if (horizDist < autocvar_bot_stiletto_orbit && fabs(heightDiff) < 64.0f) {
			/* orbit at fighting distance, drifting inwards */
			wishDir = normalize(wishDir * 0.55f + side * 1.0f);
		} else {
			/* close the gap with a slight weave */
			wishDir = normalize(wishDir * 1.0f + side * 0.4f);
		}
	}

	/* -------- 5. jumps: ledges, wall jumps, air dashes, dodges, stomps -------- */
	{
		bool tapJump = false;
		float goalHeight = goal[2] - origin[2];
		float goalHoriz = vlen([goal[0] - origin[0], goal[1] - origin[1], 0]);

		if (onGround) {
			/* goal is above us and close: hop up towards it */
			if (goalHeight > 40.0f && goalHoriz < 420.0f) {
				tapJump = true;
			}

			/* stomp setup: enemy right below a ledge we stand on -> hop off toward them */
			if (autocvar_bot_stiletto_stomp && target && targetVisible
				&& heightDiff < -120.0f && horizDist < 200.0f && horizDist > 40.0f) {
				tapJump = true;
			}

			/* dodge hop while trading blows */
			if (target && targetVisible && time >= m_stbNextHop && dist < 600.0f && !guarding) {
				if (random() < 0.5f) {
					tapJump = true;
				}
				m_stbNextHop = time + random(1.0f, 2.2f);
			}

			/* stuck against geometry: jump and turn */
			if (speed < STB_STUCK_SPEED && !holdStill && !guarding && m_stbJulietState == STB_JUL_IDLE) {
				m_stbStuckTime += frametime;
				if (m_stbStuckTime > STB_STUCK_TIME) {
					tapJump = true;
					m_stbStrafeDir = -m_stbStrafeDir;
					m_stbStrafeTime = time + 1.0f;
					if (haveGoal && !(target && targetVisible)) {
						/* give up on this roam goal */
						m_stbGoalTime = 0.0f;
					}
					m_stbStuckTime = 0.0f;
					STBLog("stuck, hopping");
				}
			} else {
				m_stbStuckTime = 0.0f;
			}
		} else if (onWall) {
			/* on a wall the jump press is a wall jump; take it if the goal is
			   above us or we are sliding down towards nothing */
			if (goalHeight > 16.0f || velocity[2] < -100.0f) {
				tapJump = true;
			}
		} else {
			/* airborne, off wall: a fresh jump press with movement wish is an
			   air dash. Spend it to close distance or to dodge. Not while
			   lining up a stomp: the dash would fling us past them. */
			bool stomping = (autocvar_bot_stiletto_stomp && target && targetVisible
				&& heightDiff < -80.0f && horizDist < 160.0f);

			if (!stomping && pl.m_stilettoAirDodgeCharges >= 1.0f && time >= m_stbAirDashTime + 0.5f) {
				if (target && targetVisible && dist < 700.0f && random() < 0.35f) {
					tapJump = true;
				} else if (goalHoriz > 300.0f && velocity[2] < 0.0f) {
					tapJump = true;
				}
				if (tapJump) {
					m_stbAirDashTime = time;
				}
			}
		}

		/* Juliet: a jump press stores the charge; do not waste it */
		if (kit == STB_HERO_JULIET && m_stbJulietState == STB_JUL_CHARGING) {
			tapJump = false;
		}

		/* jump is edge-triggered by the movement code; never hold it */
		if (tapJump && (time - m_stbJumpTime) > 0.15f) {
			input_buttons |= INPUT_JUMP;
			m_stbJumpTime = time;
		}
	}

	/* -------- 6. aiming -------- */
	if (m_stbToolHoldUntil > time && tool == STB_TOOL_GRAPPLE) {
		/* keep looking at the anchor while the hook is out */
		aimPos = m_stbToolAim;
	} else if (target && targetVisible) {
		aimPos = target.origin + [0, 0, 8];

		/* thrown weapons arc: lead the target and lift for gravity */
		if (dist > meleeReach) {
			float projSpeed = STB_KNIFE_SPEED;
			float flight;

			if (kit == STB_HERO_JULIET) {
				float lvl = max(pl.m_julietChargeLevel, m_stbJulietWant);
				if (lvl >= 0.85f) projSpeed = 70.0f;
				else if (lvl >= 0.55f) projSpeed = 400.0f;
				else if (lvl >= 0.25f) projSpeed = 700.0f;
				else projSpeed = 1380.0f;
			} else if (kit == STB_HERO_COLLIER) {
				projSpeed = 1200.0f;
			}
			flight = dist / projSpeed;
			if (flight > 1.2f) {
				flight = 1.2f;
			}
			if (kit == STB_HERO_VAGRANT) {
				/* read their motion now and then, with error, like a
				   person would, instead of every frame */
				if (m_stbLeadEnt != target || time >= m_stbLeadTime) {
					m_stbLeadEnt = target;
					m_stbLeadVel = [target.velocity[0] * random(0.8f, 1.2f),
						target.velocity[1] * random(0.8f, 1.2f),
						target.velocity[2] * random(0.8f, 1.2f)];
					m_stbLeadTime = time + StilettoBot_AimTrack();
				}
				aimPos += m_stbLeadVel * flight * 0.85f;
			} else {
				aimPos += target.velocity * flight * 0.85f;
			}
			if (kit == STB_HERO_VAGRANT) {
				aimPos[2] += 0.5f * STB_KNIFE_GRAVITY * flight * flight;
			}
		}

		/* skill based wobble, re-rolled a few times a second */
		if (time >= m_stbAimErrorTime) {
			float err = StilettoBot_AimError() * (dist / 512.0f);
			m_stbAimError = [random(-err, err), random(-err, err), random(-err, err) * 0.5f];
			m_stbAimErrorTime = time + random(0.15f, 0.35f);
		}
		aimPos += m_stbAimError;
	} else if (guarding && m_stbThreatFrom != g_vec_null) {
		/* face the threat so the directional block counts */
		aimPos = m_stbThreatFrom;
	} else {
		aimPos = [goal[0], goal[1], origin[2] + 24.0f];
	}

	{
		vector curFwd = anglesToForward(v_angle);
		vector wantFwd = normalize(aimPos - GetEyePos());

		if (target && targetVisible) {
			lerp = bound(0.0f, frametime * 14.0f, 1.0f);
		} else {
			lerp = bound(0.0f, frametime * 8.0f, 1.0f);
		}

		if (vlen(aimPos - GetEyePos()) > 1.0f) {
			curFwd = normalize(vectorLerp(curFwd, wantFwd, lerp));
			input_angles = vectorToAngles(curFwd);
		}
		input_angles[2] = 0.0f;
		v_angle = input_angles;
		angles = [0, input_angles[1], 0];
	}

	/* -------- 7. hero tool (held / released) -------- */
	if (m_stbToolHoldUntil > 0.0f) {
		if (tool == STB_TOOL_LUNGE) {
			/* Charged lunge: crouch builds the charge, a right click
			   while still crouched lets it go. */
			input_buttons |= INPUT_CROUCH;
			if (time >= m_stbToolHoldUntil) {
				input_buttons |= INPUT_HERO_TOOL;
				m_stbToolHoldUntil = 0.0f;
				STBLog("lunge: release charge");
			}
		} else if (time < m_stbToolHoldUntil) {
			input_buttons |= INPUT_HERO_TOOL;
		} else {
			/* release frame: grapple hops */
			m_stbToolHoldUntil = 0.0f;
			STBLog("tool release");
		}
	} else if (autocvar_bot_stiletto_useTool && target && targetVisible && !guarding
		&& time >= m_stbNextTool && HeroActions_CanAttack(pl) && !pl.m_stilettoPunishState) {
		float facing = normalize(toTarget) * anglesToForward(v_angle);

		switch (tool) {
		case STB_TOOL_WARPKNIFE:
			if (pl.m_heroWarpKnife && !wasfreed(pl.m_heroWarpKnife)) {
				ncProjectile knife = (ncProjectile)pl.m_heroWarpKnife;
				float knifeToTarget = vlen(knife.origin - target.origin);

				if (time >= pl.m_heroWarpNextTime && pl.m_heroWarpTime <= 0.0f) {
					if (knife.m_warpAttachedPlayer) {
						/* stuck in them: phase in behind and stab, after a
						   reaction delay and only some of the time */
						if (m_stbPhaseKnife != knife) {
							m_stbPhaseKnife = knife;
							m_stbPhaseAt = time + StilettoBot_FollowDelay();
							m_stbPhaseGo = (random() < StilettoBot_PhaseChance()) ? 1.0f : 0.0f;
							STBLog("warpknife: stuck in them, phase %s in %.2fs",
								m_stbPhaseGo ? "planned" : "passed", m_stbPhaseAt - time);
						}
						if (time >= m_stbPhaseAt) {
							if (!m_stbPhaseGo) {
								/* passed on it: look again a bit later */
								m_stbPhaseAt = time + random(1.2f, 2.5f);
								m_stbPhaseGo = (random() < StilettoBot_PhaseChance()) ? 1.0f : 0.0f;
							} else if (StilettoBot_ActReady(this, STB_ACT_WARP)) {
								input_buttons |= INPUT_HERO_TOOL;
								m_stbNextTool = time + 1.0f;
								StilettoBot_ActUsed(this, STB_ACT_WARP);
								STBLog("warpknife: phase charge");
							}
						}
					} else if (knifeToTarget < 320.0f && dist > 360.0f) {
						/* stuck in the world near them: teleport over */
						input_buttons |= INPUT_HERO_TOOL;
						m_stbNextTool = time + 1.0f;
						STBLog("warpknife: teleport");
					} else if (autocvar_vagrant_oneKnifeOut && knife.movetype == MOVETYPE_NONE
						&& time - pl.m_heroWarpThrowTime > 2.5f) {
						/* a missed warpknife holds his only knife: warp to it
						   to get the throw and the melee back */
						input_buttons |= INPUT_HERO_TOOL;
						m_stbNextTool = time + 1.0f;
						STBLog("warpknife: recall (missed, %d from them)", knifeToTarget);
					} else {
						m_stbNextTool = time + 0.3f;
					}
				}
			} else if (dist > 220.0f && dist < 800.0f && facing > 0.95f && time >= pl.m_heroWarpNextTime
				&& !HeroActions_VagrantKnifeBusy(pl) && StilettoBot_ActReady(this, STB_ACT_WARP)) {
				input_buttons |= INPUT_HERO_TOOL;
				m_stbNextTool = time + 0.6f;
				StilettoBot_ActUsed(this, STB_ACT_WARP);
				STBLog("warpknife: throw at %d", dist);
			}
			break;
		case STB_TOOL_LUNGE:
			if (pl.m_stilettoLungeCooldown <= 0.0f && dist > 180.0f && dist < 620.0f
				&& facing > 0.92f && fabs(heightDiff) < 160.0f) {
				if (dist > 340.0f) {
					/* far: crouch to charge, then right click to release */
					float chargeFor = (dist > 460.0f) ? 0.9f : 0.6f;
					m_stbToolHoldUntil = time + chargeFor;
					m_stbToolAim = target.origin;
					m_stbNextTool = time + chargeFor + 2.0f;
					input_buttons |= INPUT_CROUCH;
					STBLog("lunge: crouch charging %.2fs at %d", chargeFor, dist);
				} else {
					/* mid range: standing shoulder charge */
					m_stbNextTool = time + 2.0f;
					input_buttons |= INPUT_HERO_TOOL;
					STBLog("lunge: quick at %d", dist);
				}
			}
			break;
		case STB_TOOL_GRAPPLE:
			if (pl.m_stilettoGrappleCharges >= 1 && !onWall
				&& ((heightDiff > 110.0f && horizDist < 700.0f) || (dist > 520.0f && dist < 1200.0f))
				&& facing > 0.9f) {
				/* hook a point at/above them, ride it briefly, release into a hop */
				m_stbToolAim = target.origin + [0, 0, 48];
				m_stbToolHoldUntil = time + ((heightDiff > 110.0f) ? 0.8f : 0.5f);
				m_stbNextTool = time + 2.5f;
				input_buttons |= INPUT_HERO_TOOL;
				STBLog("grapple: firing, height %d dist %d", heightDiff, dist);
			}
			break;
		default:
			break;
		}
	}

	/* -------- 8. attacks (never on the same frame as a tool press) -------- */
	if ((input_buttons & INPUT_HERO_TOOL) || (tool == STB_TOOL_LUNGE && m_stbToolHoldUntil > 0.0f)) {
		/* tool has the frame (or a crouch lunge charge is building) */
	} else if (kit == STB_HERO_JULIET) {
		/* Stored charge shot: PRIMARY starts charging (movement is frozen
		   while it charges), PRIMARY again fires with the level reached. A
		   movement press while charging is a dodge dash that stores the level
		   for later, so the level only ever climbs until a shot spends it.
		   Higher charge = slower, shorter, bigger orb: min is a 1380 u/s dart,
		   mid 700 u/s, near 400 u/s, full a 70 u/s zoning ball. Drive the
		   state off the player's own charging flag, never a private copy. */
		bool julCharging = pl.m_julietCharging ? true : false;
		float julLevel = pl.m_julietChargeLevel;
		bool julCanPress = (HeroActions_CanAttack(pl) && m_activeWeapon && m_activeWeapon.CanFire()
			&& time >= m_stbNextRanged && !autocvar_bot_dont_shoot);

		if (julCharging) {
			bool fire = false;
			bool cancel = false;

			if (m_stbJulietState != STB_JUL_CHARGING) {
				/* charge started outside our bookkeeping (stored + restarted) */
				m_stbJulietState = STB_JUL_CHARGING;
				m_stbChargeStart = time;
			}

			if (target && targetVisible && julLevel >= m_stbJulietWant
				&& (julLevel < 0.85f || dist < 260.0f)) {
				fire = true;
			} else if (julLevel >= 0.85f && dist >= 260.0f) {
				/* full orb is a 70 u/s zoning ball: carry it closer */
				cancel = true;
			} else if ((time - m_stbChargeStart) > 2.8f) {
				if (target && targetVisible) {
					fire = true;
				} else {
					cancel = true;
				}
			}
			/* a projectile read while rooted: dodge out of it, keep the charge */
			if (guarding) {
				cancel = true;
				fire = false;
			}

			if (fire && julCanPress) {
				/* movement must stay neutral on the fire frame: the pmove
				   charge code runs first and would turn any wish into a
				   dodge dash that stores the charge instead of firing it */
				holdStill = true;
				input_buttons |= INPUT_PRIMARY;
				m_stbNextRanged = time + 0.3f;
				m_stbJulietState = STB_JUL_IDLE;
				STBLog("juliet: fire at level %.2f dist %d", julLevel, dist);
			} else if (cancel) {
				/* a fresh move press dodge-cancels and stores the charge */
				holdStill = false;
				m_stbJulietState = STB_JUL_IDLE;
				STBLog("juliet: dodge cancel at %.2f", julLevel);
			} else {
				holdStill = true;
			}
		} else {
			m_stbJulietState = STB_JUL_IDLE;

			/* two of her orbs still out: the gun won't start a charge */
			if (target && targetVisible && !guarding && julCanPress
				&& !Juliet_OrbCapReached(pl)
				&& dist > 120.0f && dist <= autocvar_bot_stiletto_rangedMax
				&& (julLevel < 0.85f || dist < 260.0f) && onGround) {
				input_buttons |= INPUT_PRIMARY;
				holdStill = true;
				m_stbJulietState = STB_JUL_CHARGING;
				m_stbChargeStart = time;
				if (dist > 600.0f) {
					m_stbJulietWant = 0.0f;		/* dart: fire as soon as it lets us */
				} else if (dist > 380.0f) {
					m_stbJulietWant = 0.3f;
				} else if (dist > 220.0f) {
					m_stbJulietWant = 0.6f;
				} else {
					m_stbJulietWant = 0.88f;
				}
				m_stbNextRanged = time + 0.3f;
				STBLog("juliet: charging for %.2f at %d (have %.2f)", m_stbJulietWant, dist, julLevel);
			}
		}
	} else if (target && targetVisible && !guarding && HeroActions_CanAttack(pl)
	    && !ArchGrab_EscapeLocked(target)) {
		float atkFacing = normalize(toTarget) * anglesToForward(v_angle);

		/* melee when inside reach and roughly facing them */
		if (meleeReach > 0.0f && dist <= meleeReach && atkFacing > 0.6f && time >= m_stbNextMelee
			&& (kit != STB_HERO_VAGRANT || (pl.m_heroMeleeCooldown <= 0.0f
				&& StilettoBot_ActReady(this, STB_ACT_MELEE)))) {
			input_buttons |= INPUT_MELEE;
			m_stbNextMelee = time + 0.55f;
			if (kit == STB_HERO_VAGRANT) {
				StilettoBot_ActUsed(this, STB_ACT_MELEE);
			}
			STBLog("melee at %d", dist);
		}

		if (kit == STB_HERO_ARCH && pl.m_archMove == ARCHMOVE_CHARGE && time < m_stbArchHold) {
			/* charging: the grab as soon as it is ready, else let go in reach */
			input_buttons |= INPUT_PRIMARY;
			if (atkFacing > 0.9f && dist < 300.0f && ArchCharge_GrabReady(pl)) {
				input_buttons |= INPUT_HERO_TOOL;
				STBLog("grab at %d", dist);
			} else if (dist <= 128.0f && pl.m_archMoveTime >= ARCHCHARGE_THRUST) {
				m_stbArchHold = 0.0f;
			}
		} else if (kit == STB_HERO_ARCH) {
			if (dist > 160.0f && dist < 480.0f && atkFacing > 0.8f && time >= m_stbNextRanged
			    && !autocvar_bot_dont_shoot) {
				/* out of reach: charge a thrust, or wind up while closing in */
				input_buttons |= INPUT_PRIMARY;
				m_stbArchHold = time + ((dist < 280.0f) ? 0.4f : 1.0f + random() * 2.0f);
				m_stbNextRanged = m_stbArchHold + 1.2f;
				STBLog("charging at %d", dist);
			}
			/* the axe is the primary; swing it inside its reach */
			if (dist <= 128.0f && atkFacing > 0.7f && time >= m_stbNextRanged && !autocvar_bot_dont_shoot) {
				input_buttons |= INPUT_PRIMARY;
				m_stbNextRanged = time + 1.0f;
				STBLog("axe at %d", dist);
			}
		} else if (dist >= autocvar_bot_stiletto_rangedMin && dist <= autocvar_bot_stiletto_rangedMax
			&& atkFacing > 0.94f && time >= m_stbNextRanged && !autocvar_bot_dont_shoot
			&& (kit != STB_HERO_VAGRANT || (!HeroActions_VagrantKnifeBusy(pl)
				&& StilettoBot_ActReady(this, STB_ACT_THROW)))) {
			/* thrown / fired primary at mid range */
			input_buttons |= INPUT_PRIMARY;
			if (kit == STB_HERO_VAGRANT) {
				StilettoBot_ActUsed(this, STB_ACT_THROW);
			}
			if (kit == STB_HERO_COLLIER) {
				m_stbNextRanged = time + 0.5f + (3 - bound(1, cvar("bot_skill"), 3)) * 0.2f;
			} else {
				m_stbNextRanged = time + 2.1f + (3 - bound(1, cvar("bot_skill"), 3)) * 0.4f;
			}
			STBLog("fire at %d", dist);
		}
	}

	/* reload a clip weapon when it runs dry (Collier) */
	if (m_activeWeapon && m_activeWeapon.m_weaponClipSize > 0i && m_activeWeapon.m_weaponClip <= 0i
		&& time >= m_stbNextReload && !guarding) {
		input_buttons |= INPUT_RELOAD;
		m_stbNextReload = time + 1.0f;
	}

	/* -------- 9. write the movement -------- */
	if (holdStill) {
		input_movevalues = g_vec_null;
	} else {
		vector wishVel = wishDir * STB_WISHSPEED;

		makevectors(input_angles);
		input_movevalues = [v_forward * wishVel, v_right * wishVel, 0];
		input_movevalues[2] = 0.0f;
	}

	SetMoveSpeedScale(1.0f);

	/* mirror into the engine's bot fields */
	button0 = input_buttons & INPUT_PRIMARY;
	button2 = input_buttons & INPUT_JUMP;
	button3 = input_buttons & INPUT_PRONE;
	button4 = input_buttons & INPUT_RELOAD;
	button5 = input_buttons & INPUT_SECONDARY;
	button6 = input_buttons & INPUT_USE;
	button7 = input_buttons & INPUT_SPRINT;
	button8 = input_buttons & INPUT_CROUCH;
	movement = input_movevalues;
}
#endif
