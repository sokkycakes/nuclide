/*
 * ArchStiletto's Doom Counter (sokky, 2026-12-31).
 *
 * Winning the grab mini game with fewer than three stacks marks the victim
 * instead of killing them. From three stacks on, getting out of the grab marks
 * them too. The counter starts at 10 (6 for an escape at four stacks) and everyone sees it over
 * the victim's head. It drops for every shot the victim fires
 * and runs down while they are away from him, faster the farther they are.
 * Close to him the clock is paused and shots cost nothing. Landing a hit on
 * his Guard winds it back by one, breaking his Guard removes it. At zero, or
 * when he grabs them again, they die.
 */

/** Counts per second at this distance from Arch; 0 is paused. */
float
ArchDoom_Rate(float dist)
{
	if (dist <= ARCHDOOM_NEAR) {
		return 0.0f;
	}
	return ARCHDOOM_RATE_MIN + (ARCHDOOM_RATE_MAX - ARCHDOOM_RATE_MIN)
		* bound(0.0f, (dist - ARCHDOOM_NEAR) / (ARCHDOOM_FAR - ARCHDOOM_NEAR), 1.0f);
}

#ifdef SERVER
static void
ArchDoom_Set(ncPlayer pl, int count, bool paused)
{
	int info = (count > 0i) ? (count | (paused ? ARCHDOOM_PAUSED : 0i)) : 0i;
	if (pl.m_doomInfo != info) {
		pl.m_doomInfo = info;
		pl.SendFlags |= PLAYER_HERO_ACTIONS;
	}
}

void
ArchDoom_Clear(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	pl.m_doomArch = __NULL__;
	pl.m_doomDrain = 0.0f;
	ArchDoom_Set(pl, 0, false);
}

void
ArchDoom_Place(entity archEnt, entity preyEnt, int start)
{
	ncPlayer arch = (ncPlayer)archEnt;
	ncPlayer prey = (ncPlayer)preyEnt;

	prey.m_doomArch = arch;
	prey.m_doomDrain = 0.0f;
	prey.m_doomStart = start;
	ArchDoom_Set(prey, start, true);
	if (autocvar_arch_charge_debug) {
		print(sprintf("[arch_doom] player=%d dooms %d\n", num_for_edict(arch), num_for_edict(prey)));
	}
}

static void
ArchDoom_Count(ncPlayer pl, int step)
{
	int count = ARCHDOOM_COUNT(pl.m_doomInfo) - step;
	bool paused = (pl.m_doomInfo & ARCHDOOM_PAUSED) ? true : false;
	entity arch = pl.m_doomArch;

	if (count > 0i) {
		ArchDoom_Set(pl, min(count, pl.m_doomStart), paused);
		if (step > 0i) {
			pl.StartSoundDef("Player.DoomTick", CHAN_AUTO, true);
		}
		return;
	}
	ArchDoom_Clear(pl);
	ArchGrab_Kill(arch, pl, normalize(pl.origin - arch.origin));
}

/** The victim's own commands run the clock. */
void
ArchDoom_Frame(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	if (!pl.m_doomInfo) {
		return;
	}
	ncPlayer arch = (ncPlayer)pl.m_doomArch;
	if (!arch || wasfreed(arch) || !is.Player(arch) || !is.Alive(arch) || arch.HasVFlags(VFL_FAKESPEC)
	    || !is.Alive(pl) || pl.HasVFlags(VFL_FAKESPEC)) {
		ArchDoom_Clear(pl);
		return;
	}
	/* a third player's mini game stops everything */
	bool held = (pl.m_archMove == ARCHMOVE_GRABBED || arch.m_archMove == ARCHMOVE_HOLD
		|| pl.movetype == MOVETYPE_NONE || arch.movetype == MOVETYPE_NONE);
	float rate = held ? 0.0f : ArchDoom_Rate(vlen(pl.origin - arch.origin));

	ArchDoom_Set(pl, ARCHDOOM_COUNT(pl.m_doomInfo), rate <= 0.0f);
	pl.m_doomDrain += rate * input_timelength;
	if (pl.m_doomDrain >= 1.0f) {
		pl.m_doomDrain -= 1.0f;
		ArchDoom_Count(pl, 1);
	}
}

/** Every bullet, knife or orb a player fires. */
void
ArchDoom_OnShot(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	if (!pl.m_doomInfo || (pl.m_doomInfo & ARCHDOOM_PAUSED) || !is.Alive(pl)
	    || !pl.m_doomArch || wasfreed(pl.m_doomArch)) {
		return;
	}
	ArchDoom_Count(pl, 1);
}

/** Arch blocked this attacker's hit. */
void
ArchDoom_OnGuardHit(entity arch, entity attacker)
{
	if (attacker && is.Player(attacker) && ((ncPlayer)attacker).m_doomInfo
	    && ((ncPlayer)attacker).m_doomArch == arch) {
		ArchDoom_Count((ncPlayer)attacker, -1);
	}
}

/** Arch's Guard broke: everyone he marked is free. */
void
ArchDoom_OnGuardBreak(entity arch)
{
	for (float i = 1; i <= cvar("sv_playerslots"); i++) {
		entity e = edict_num(i);
		if (e && !wasfreed(e) && is.Player(e) && ((ncPlayer)e).m_doomInfo
		    && ((ncPlayer)e).m_doomArch == arch) {
			ArchDoom_Clear(e);
		}
	}
}
#endif
