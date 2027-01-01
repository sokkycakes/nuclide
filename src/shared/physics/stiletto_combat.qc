/*
 * Stiletto combat-reaction layer (sits beside the movement kit in
 * stiletto_tuning.qc). Ports two prototype systems and Archstiletto's duel
 * exceptions:
 *
 *   - Health pacing (player_health.gd): a hit grants a short invulnerability
 *     window, and going long enough without taking damage heals to full.
 *   - Tool punish (punish_state_machine.gd): getting hit while airborne and
 *     mid air-dodge / air-stall / RMB movement tool (grapple, lunge, warpknife)
 *     cancels movement, drives the hero straight down, then stuns for one
 *     second on landing. Tool vulnerability lasts until touchdown.
 *   - Archstiletto: a super-armor buffer absorbs the first chunk of damage
 *     before any punish applies; once spent, the same downward punish applies.
 *
 * Constants live here (no decl tuning layer), matching stiletto_tuning.qc.
 *
 * State fields are declared in Player.h. The two punish fields
 * (m_stilettoPunishState / m_stilettoPunishTime) are networked so the shared
 * Physics_Run movement lock predicts identically on client and server. The
 * i-frame / regen / arch-buffer fields are server-authoritative (damage is
 * applied server-side).
 */

#define STILETTO_IFRAME_TIME		1.3f	/* post-hit invulnerability */
#define STILETTO_REGEN_DELAY		12.0f	/* out-of-combat heal-to-full delay */

#define STILETTO_PUNISH_STUN		1.0f	/* full movement lock on landing */
#define STILETTO_PUNISH_FALL_SPEED	600.0f	/* immediate downward crash */
#define STILETTO_TOOL_WINDOW		1.5f	/* grace after dodge/stall/grapple/lunge; stall itself is only 0.2s */

#define STILETTO_ARCH_SUPERARMOR	2.0f	/* HP absorbed before Arch is punishable */

#define STILETTO_PUNISH_NONE		0
#define STILETTO_PUNISH_STANDARD	1	/* straight-down crash, then stun */
#define STILETTO_PUNISH_GUARDBREAK	2	/* guard HP ran out: same lock, longer stun */
#define STILETTO_PUNISH_DOOMSLAM	3	/* ArchStiletto's Doom slam: same lock, fixed stun */
#define STILETTO_DOOMSLAM_STUN	1.7f	/* sokky, 2026-12-31 */
#define STILETTO_PUNISH_VAULTSLAM	4	/* EX Seismic Vault slam: same lock, ARCH_VAULT_STAGGER */
/* Successive Guard Breaks stun longer, so a stalled round ends (sokky,
 * 2026-12-29): 3s, then 5s, then 8s for every later break. The count is the
 * player's *gbreaks userinfo key; the arena rules clear it each round (cvar
 * stiletto_guardbreak_scope 1 = once per match instead), and ClientConnect
 * clears it on every map. Set all three equal to drop the escalation. */
#define STILETTO_GUARDBREAK_STUN	3.0f	/* first break; no HP lost */
#define STILETTO_GUARDBREAK_STUN2	5.0f	/* second break */
#define STILETTO_GUARDBREAK_STUN3	8.0f	/* third and later */
#define STILETTO_GUARDBREAK_COUNTKEY	"*gbreaks"
#define STILETTO_GUARDBREAK_SND	"stiletto/guardbreak.ogg"	/* base/sound/stiletto/ */

#ifdef SERVER
/** Archstiletto-mode boss (arena R-HP3 / R-HP5 / R-STUN3). The rules progs
 * marks the boss with the userinfo key *stiletto_boss 1 and sets its 100 HP
 * pool. The boss takes double damage while airborne instead of any tool
 * punish, and gets no post-hit i-frames or out-of-combat heal-to-full: at
 * 1 damage per hit, a 1.3s window and a 12s full heal would make a 100 HP
 * pool unkillable. Every other hero keeps the normal rules. */
bool
Stiletto_Combat_IsArenaBoss(entity e)
{
	/* The key is a userinfo key, so it outlives a map or gametype change.
	 * Only honour it while Archstiletto is the active rules. */
	if (strtolower(serverinfo.GetString("mode")) != "archstiletto") {
		return (false);
	}

	return (userinfo.GetFloat(e, "*stiletto_boss") > 0.0f);
}

/** Damage multiplier for a hit landing on e right now (1 for everyone but an
 * airborne arena boss). */
float
Stiletto_Combat_DamageScale(entity e)
{
	if (Stiletto_Combat_IsArenaBoss(e) && !(e.flags & FL_ONGROUND)) {
		return (2.0f);
	}
	return (1.0f);
}
#endif

/** True while the hero has no movement control: airborne-pending punish, or the
 * full-stun window after landing. Used to suppress air-dodge / wall-jump. */
bool
Stiletto_Combat_IsFullyStunned(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	return (pl.m_stilettoPunishState != STILETTO_PUNISH_NONE);
}

/** Movement control returns fully after the one-second landing stun. */
float
Stiletto_Combat_MoveScale(entity e)
{
	return Stiletto_Combat_IsFullyStunned(e) ? 0.0f : 1.0f;
}

/** Stamp the post-tool punish window. Air stall lasts 0.2s; a hit after it
 * still counts as mid-tool until this expires. */
void
Stiletto_Combat_MarkTool(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!is.Player(pl)) {
		return;
	}

	pl.m_stilettoToolPunishUntil = time + STILETTO_TOOL_WINDOW;
	pl.m_stilettoToolAirborne = true;
}

#ifdef SERVER
/* Re-evaluate all live orbs so leaving one does not clear a second overlap. */
void Stiletto_Combat_UpdateOrbOverlap(entity e)
{
    ncPlayer pl = (ncPlayer)e;
    pl.m_julietOrbInside = 0;
    if (pl.health <= 0) return;
    ncRuleDelegate rules = (ncRuleDelegate)ncRuleDelegate::ActiveInstance();
    for (entity shot = world; (shot = find(shot, ::classname, "projectile_juliet_full"));) {
        ncProjectile orb = (ncProjectile)shot;
        if (rules.IsTeamplay() && is.Player(orb.owner) && pl.team == orb.owner.team && !autocvar_sv_friendlyFire) continue;
        if (orb.DamageVolumeContains(pl)) { pl.m_julietOrbInside = 1; return; }
    }
}
#endif

/* Cap horizontal movement during backstab/orb slows, including momentum and
 * movement-tool impulses. Vertical jump/fall physics stay unchanged. */
void Stiletto_Backstab_ClampSpeed(entity e)
{
    ncPlayer pl = (ncPlayer)e;
    if (pl.m_stilettoBackstabSlowTime <= 0.0f && pl.m_julietOrbInside <= 0.0f
        && pl.m_stilettoSnareInside <= 0.0f) return;
    vector flat = [pl.velocity[0], pl.velocity[1], 0];
    float speed = vlen(flat);
    float limit = pl.Physics_MaxSpeed();
    if (speed > limit && speed > 0) {
        pl.velocity[0] *= limit / speed;
        pl.velocity[1] *= limit / speed;
    }
}

/** Enforce the crash and landing lock in shared predicted movement. */
void
Stiletto_Combat_PreMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	float scale;

	if (pl.m_stilettoPunishState == STILETTO_PUNISH_NONE) {
		return;
	}

	pl.m_stilettoAirStallTime = 0;
	pl.m_stilettoDashAddVel = g_vec_null;
	Stiletto_Lunge_Clear(pl);
	pl.RemoveVFlags(VFL_STILETTO_WALL | VFL_FROZEN | VFL_SLIDING | VFL_WARP_CLING);
	Stiletto_WallMoves_Clear(pl);
	pl.velocity[0] = pl.velocity[1] = 0;
	if (!(pl.flags & FL_ONGROUND)) {
		pl.velocity[2] = min(pl.velocity[2], -STILETTO_PUNISH_FALL_SPEED);
	} else {
		pl.velocity[2] = 0;
	}
	input_buttons &= ~(INPUT_JUMP | INPUT_CROUCH | INPUT_PRONE | INPUT_SPRINT);

	scale = Stiletto_Combat_MoveScale(pl);
	input_movevalues[0] *= scale;
	input_movevalues[1] *= scale;
	input_movevalues[2] *= scale;
}

/** Stun length of the player's latest Guard Break (the count already
 * includes it). Shared: the client predicts the landing stun from the key. */
float
Stiletto_Combat_GuardBreakStun(entity e)
{
	int breaks = userinfo.GetInteger(e, STILETTO_GUARDBREAK_COUNTKEY);

	if (breaks >= 3i) {
		return (STILETTO_GUARDBREAK_STUN3);
	}
	if (breaks == 2i) {
		return (STILETTO_GUARDBREAK_STUN2);
	}
	return (STILETTO_GUARDBREAK_STUN);
}

/** Per-frame, AFTER physics (ground state is current). Starts the ground punish
 * on landing, expires it, and runs server-authoritative out-of-combat regen. */
void
Stiletto_Combat_PostMove(entity e)
{
	ncPlayer pl = (ncPlayer)e;
#ifdef SERVER
	Stiletto_Combat_UpdateOrbOverlap(pl);
	HeroEX_UpdateSnare(pl);
#endif
	Stiletto_Backstab_ClampSpeed(pl);
	/* Remember actual tool-assisted flight even after release/grace expiry. */
	if (pl.flags & FL_ONGROUND) {
		pl.m_stilettoToolAirborne = false;
		pl.m_stilettoToolPunishUntil = 0;
	} else if (time < pl.m_stilettoToolPunishUntil
	    || pl.m_pmoveHookVelocity != g_vec_null || pl.m_stilettoLungeFlight) {
		pl.m_stilettoToolAirborne = true;
	}
	pl.m_stilettoBackstabSlowTime = max(0.0f, pl.m_stilettoBackstabSlowTime - input_timelength);
	pl.m_julietOrbDebuffTime = max(0.0f, pl.m_julietOrbDebuffTime - input_timelength);

	if (pl.m_stilettoPunishState != STILETTO_PUNISH_NONE) {
		if (pl.m_stilettoPunishTime <= 0.0f) {
			/* pending -> begin the landing punish once we touch ground */
			if (pl.flags & FL_ONGROUND) {
				if (pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK) {
					pl.m_stilettoPunishTime = Stiletto_Combat_GuardBreakStun(pl);
				} else if (pl.m_stilettoPunishState == STILETTO_PUNISH_DOOMSLAM) {
					pl.m_stilettoPunishTime = STILETTO_DOOMSLAM_STUN;
				} else if (pl.m_stilettoPunishState == STILETTO_PUNISH_VAULTSLAM) {
					pl.m_stilettoPunishTime = ARCH_VAULT_STAGGER;
				} else {
					pl.m_stilettoPunishTime = STILETTO_PUNISH_STUN;
				}
				pl.velocity = g_vec_null;
			}
		} else {
			pl.m_stilettoPunishTime = max(0.0f, pl.m_stilettoPunishTime - input_timelength);
			if (pl.m_stilettoPunishTime <= 0.0f) {
#ifdef SERVER
				/* Surviving a Guard Break refills Guard HP (sokky,
				 * 2026-12-29): the attacker who didn't punish the
				 * break gives the guard back. */
				if (pl.m_stilettoPunishState == STILETTO_PUNISH_GUARDBREAK) {
					pl.m_heroGuardHP = pl.m_heroGuardHPMax;
					pl.SendFlags |= PLAYER_HERO_ACTIONS;
				}
#endif
				pl.m_stilettoPunishState = STILETTO_PUNISH_NONE;
				pl.m_stilettoPunishTime = 0.0f;
			}
		}
	}

#ifdef SERVER
	if (is.Alive(pl) && pl.GetHealth() > 0 && !Stiletto_Combat_IsArenaBoss(pl) && !pl.GetDefFloat("stiletto_arch_boss")) {
		if (pl.m_stilettoLastDamageTime > 0.0f
		    && (time - pl.m_stilettoLastDamageTime) >= STILETTO_REGEN_DELAY
		    && pl.GetHealth() < pl.GetMaxHealth()) {
			pl.SetHealth(pl.GetMaxHealth());
			/* heal-to-full resets Archstiletto's super-armor buffer */
			pl.m_stilettoArchBuffer = 0.0f;
		}
	}
#endif
}

#ifdef SERVER
/** True if a fresh hit should be ignored because we're still inside the
 * post-hit invulnerability window. Lethal/forced damage (noGod) bypasses it. */
bool
Stiletto_Combat_DamageBlocked(entity e, ncDict damageDecl)
{
	ncPlayer pl = (ncPlayer)e;

	if (!is.Player(pl)) {
		return (false);
	}

	if (damageDecl.GetBool("noGod") == true) {
		return (false);
	}

	/* Periodic volumes own their cadence; god mode is still checked by Damage. */
	if (damageDecl.GetBool("ignoreHitInvulnerability")) {
		return (false);
	}
	if (Stiletto_Combat_IsArenaBoss(pl) || pl.GetDefFloat("stiletto_arch_boss")) {
		return (false);
	}

	return (time < pl.m_stilettoInvulnEnd);
}

/** Stamp the invulnerability window + last-damage time on a registered hit. */
void
Stiletto_Combat_StampDamage(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!is.Player(pl)) {
		return;
	}

	pl.m_stilettoLastDamageTime = time;
	pl.m_stilettoInvulnEnd = pl.GetDefFloat("stiletto_arch_boss") ? 0 : time + STILETTO_IFRAME_TIME;
	/* Any HP hit drops the rope, even if punish did not start (grounded,
	 * early-out, Arch buffer). Holding RMB must not keep the latch. */
	Grapple_BreakFromHit(pl);
}

/** Decide whether a hit triggers a tool punish. Fires when the hero is
 * airborne mid air-dodge / air-stall, or using the RMB movement tool
 * (grapple / lunge / warpknife). Hooked heroes count even if they brush
 * the floor. Archstiletto first burns a super-armor buffer. */
void
Stiletto_Combat_OnDamaged(entity e, float dmg)
{
	ncPlayer pl = (ncPlayer)e;
	ncActor act;
	bool airborne;
	bool hooked;
	bool toolActive;

	if (!is.Player(pl)) {
		return;
	}

	/* nothing interrupts the flurry (arch_charge.qc) */
	if (pl.m_archMove == ARCHMOVE_FLURRY) {
		return;
	}

	/* arena boss: double airborne damage replaces any tool punish */
	if (Stiletto_Combat_IsArenaBoss(pl)) {
		return;
	}

	act = (ncActor)pl;
	/* Boss vulnerability is extra airborne damage, with no tool stun. */
	if (pl.GetDefFloat("stiletto_arch_boss")) return;
	airborne = !(pl.flags & FL_ONGROUND)
	    || (pl.velocity[2] > 40.0f);
	hooked = (pl.m_pmoveHookVelocity != g_vec_null)
	    || (act.m_hook != __NULL__);

	/* Live tool, or the post-tool grace (stall itself is only 0.2s). Spent
	 * dodge/stall charges still count for the rest of the jump. */
	toolActive = (pl.m_stilettoAirStallTime > 0.0f)
	    || (time < pl.m_stilettoToolPunishUntil)
	    || (pl.m_stilettoAirDodgeCharges < STILETTO_MAX_AIR_DODGES)
	    || (pl.m_stilettoAirStallCharges < STILETTO_MAX_AIR_STALLS)
	    || (pl.m_stilettoLungeFlight != 0)
	    || (pl.m_stilettoGrappleActionHeld != 0)
	    || hooked
	    || pl.m_heroToolHeld;
	/* Keep the flight latch independent of the live-tool expression. */
	if (pl.m_stilettoToolAirborne) toolActive = true;

	if (!toolActive) {
		return;
	}
	if (!airborne && !hooked) {
		return;
	}

	/* don't restack a punish that's already running */
	if (pl.m_stilettoPunishState != STILETTO_PUNISH_NONE) {
		return;
	}

	if (pl.m_stilettoIsArch) {
		pl.m_stilettoArchBuffer += dmg;

		/* super armor: absorb until MORE than the buffer has accumulated */
		if (pl.m_stilettoArchBuffer <= STILETTO_ARCH_SUPERARMOR) {
			return;
		}
	}
	pl.m_stilettoPunishState = STILETTO_PUNISH_STANDARD;
	pl.m_stilettoPunishTime = 0.0f;
	pl.m_stilettoAirStallTime = 0;
	pl.m_stilettoDashAddVel = g_vec_null;
	Stiletto_Lunge_Clear(pl);
	Grapple_BreakFromHit(pl);
	HeroActions_WarpknifeClear(pl);
	pl.RemoveVFlags(VFL_STILETTO_WALL | VFL_FROZEN | VFL_WARP_CLING);
	Stiletto_WallMoves_Clear(pl);
	pl.velocity = [0, 0, -STILETTO_PUNISH_FALL_SPEED];
	pl.RemoveFlags(FL_ONGROUND);

	pl.SendFlags |= (PLAYER_VELOCITY | PLAYER_STILETTO | PLAYER_FLAGS);
}

/** Guard Break: a hit taken with guard up and no Guard HP left is blocked,
 * then guard drops and the hero is stunned (3s, then 5s, then 8s for later
 * breaks; after landing, if airborne). Uses the tool-punish movement lock. Guard HP refills to full
 * when the stun ends (Stiletto_Combat_PostMove). Bosses, which never take a
 * tool stun, don't get one either. Returns true if guard broke. */
bool
Stiletto_Combat_GuardBreak(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!pl || pl.health <= 0) {
		return (false);
	}
	if (Stiletto_Combat_IsArenaBoss(pl) || pl.GetDefFloat("stiletto_arch_boss")) {
		return (false);
	}
	HeroActions_ClearGuard(pl);
	ArchDoom_OnGuardBreak(pl);
	GuardBreakShatter_Send(pl);
	/* One plain file sokky can swap out; skipped if it isn't installed. */
	if (whichpack(strcat("sound/", STILETTO_GUARDBREAK_SND))) {
		precache_sound(STILETTO_GUARDBREAK_SND);
		sound(pl, CHAN_AUTO, STILETTO_GUARDBREAK_SND, 1.0f, ATTN_NORM);
	}
	userinfo.SetInteger(pl, STILETTO_GUARDBREAK_COUNTKEY,
	    userinfo.GetInteger(pl, STILETTO_GUARDBREAK_COUNTKEY) + 1i);
	pl.m_stilettoPunishState = STILETTO_PUNISH_GUARDBREAK;
	pl.m_stilettoAirStallTime = 0;
	pl.m_stilettoDashAddVel = g_vec_null;
	Stiletto_Lunge_Clear(pl);
	Grapple_BreakFromHit(pl);
	HeroActions_WarpknifeClear(pl);
	pl.RemoveVFlags(VFL_STILETTO_WALL | VFL_FROZEN | VFL_WARP_CLING);
	Stiletto_WallMoves_Clear(pl);
	if (pl.flags & FL_ONGROUND) {
		pl.m_stilettoPunishTime = Stiletto_Combat_GuardBreakStun(pl);
		pl.velocity = g_vec_null;
	} else {
		pl.m_stilettoPunishTime = 0.0f;
		pl.velocity = [0, 0, -STILETTO_PUNISH_FALL_SPEED];
	}
	pl.SendFlags |= (PLAYER_VELOCITY | PLAYER_STILETTO | PLAYER_FLAGS | PLAYER_HERO_ACTIONS);
	return (true);
}

/** Reset all combat-reaction state on (re)spawn and read the Arch flag from the
 * active hero def. Called from MakePlayer (server). */
void
Stiletto_Combat_Respawn(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	pl.m_stilettoInvulnEnd = 0.0f;
	pl.m_stilettoLastDamageTime = 0.0f;
	pl.m_stilettoArchBuffer = 0.0f;
	pl.m_stilettoPunishState = STILETTO_PUNISH_NONE;
	pl.m_stilettoPunishTime = 0.0f;
	pl.m_stilettoToolPunishUntil = 0.0f;
	pl.m_stilettoToolAirborne = false;
	pl.m_stilettoBackstabSlowTime = 0.0f;
	pl.m_julietOrbDebuffTime = 0.0f;
	pl.m_julietOrbInside = 0.0f;
	pl.m_stilettoSnareInside = 0.0f;
	ArchCharge_Respawn(pl);
	Stiletto_Lunge_Clear(pl);

	/* Arch flag from the def, with a declclass fallback in case the spawn-key
	 * buffer isn't populated after a ChangeToClass hero swap. */
	pl.m_stilettoIsArch = (pl.GetSpawnFloat("stiletto_arch") > 0.0f
	    || pl.declclass == "hero_archstiletto") ? 1 : 0;
}
#endif
