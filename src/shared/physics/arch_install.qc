/*
 * Archstiletto boss Installs: Rage and Vanish.
 *
 * The boss picks one Install per match: Reload during the countdown toggles
 * between them (Rage by default), and only the chosen Install can trigger.
 *
 *   Rage   - the boss's EX bar is a Rage meter (groove_type "rage"): no
 *            proximity regen, ARCH_RAGE_PER_DAMAGE points per HP of damage
 *            taken. A full meter auto-activates ARCH_RAGE_AUTO_TIME seconds of
 *            ARCH_RAGE_MOVE_SCALE move speed and ARCH_RAGE_ATTACK_SPEED attack
 *            speed. From ARCH_RAGE_MANUAL_MIN the Gauge Action (Shift release,
 *            "hero_groove_release") starts a shorter ARCH_RAGE_MANUAL_TIME run.
 *            While Rage runs the meter is its timer: it drains to 0 at expiry
 *            and damage taken does not refill it until then.
 *   Vanish - a hit that leaves the boss alive below ARCH_VANISH_HEALTH HP
 *            (1 or 2 HP) auto-activates it. Landing exactly on the threshold
 *            does nothing, and a hit that kills outright skips it: challengers
 *            avoid Vanish by finishing from 3 HP with a big enough hit. While
 *            it runs the boss takes no damage at all, every hit it lands is
 *            lethal, it attacks
 *            ARCH_VANISH_ATTACK_SPEED faster and charges the lunge
 *            ARCH_VANISH_LUNGE_CHARGE faster. After ARCH_VANISH_TIME seconds
 *            the boss dies, so the challengers win unless they are all dead.
 *
 * m_archInstallMode (selection) and m_archInstall (active kind) are networked
 * in PLAYER_HERO_ACTIONS so the owner predicts the movement and lunge charge
 * scales and remote clients can draw the state; m_archInstallEnd is server-only.
 * Fields live on ncPlayer (Player.h) -- do NOT use global .float here; that
 * shifts entity field indices between progs.
 */

bool
ArchInstall_IsBoss(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!e || !is.Player(e)) {
		return (false);
	}

	return (pl.GetDefFloat("stiletto_arch_boss") > 0.0f);
}

/** Ground/run speed multiplier (Physics_MaxSpeed). */
float
ArchInstall_MoveScale(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	return (pl.m_archInstall == ARCH_INSTALL_RAGE) ? ARCH_RAGE_MOVE_SCALE : 1.0f;
}

/** Attack clock divisor: cooldowns, gesture playback, hit windows, the
 * viewmodel retiming and the axe trail all run this much faster. Def-space
 * seconds (melee_hit_delay, melee_active_end, fireRate, viewmodel knots)
 * elapse at this rate per real second; ncPlayer::MeleeGestureSpeed folds it in. */
float
ArchInstall_AttackSpeed(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (pl.m_archInstall == ARCH_INSTALL_RAGE) {
		return (ARCH_RAGE_ATTACK_SPEED);
	}
	if (pl.m_archInstall == ARCH_INSTALL_VANISH) {
		return (ARCH_VANISH_ATTACK_SPEED);
	}
	return (1.0f);
}

/** Lunge charge accumulation multiplier (Stiletto_EndPhysicsFrame). */
float
ArchInstall_LungeChargeScale(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	return (pl.m_archInstall == ARCH_INSTALL_VANISH) ? ARCH_VANISH_LUNGE_CHARGE : 1.0f;
}

#ifdef SERVER
/* Bots never press Reload: a bot boss fights with Vanish, a human boss starts
 * on Rage and may switch during the countdown. arch_install_default 0 or 1
 * forces one Install for everybody (headless tests); -1 keeps this rule. */
var int autocvar_arch_install_default = -1;
/* Server console trace of every hit the boss takes (HP after, damage). */
var bool autocvar_arch_install_debug = false;

static int
ArchInstall_DefaultMode(ncPlayer pl)
{
	if (autocvar_arch_install_default == ARCH_INSTALL_MODE_RAGE
	    || autocvar_arch_install_default == ARCH_INSTALL_MODE_VANISH) {
		return (autocvar_arch_install_default);
	}
	return is.Bot(pl) ? ARCH_INSTALL_MODE_VANISH : ARCH_INSTALL_MODE_RAGE;
}

static void
ArchInstall_Publish(string key, float value)
{
	string text = ftos(value);

	if (serverinfo.GetString(key) != text) {
		serverinfo.SetString(key, text);
	}
}

static string
ArchInstall_Name(int kind)
{
	return (kind == ARCH_INSTALL_VANISH) ? "VANISH INSTALL" : "RAGE INSTALL";
}

/* Rage tints the boss red, Vanish fades it. Pain() leaves this alone for the
 * boss while an Install runs; MakePlayer resets the look on respawn. */
static void
ArchInstall_ApplyLook(ncPlayer pl)
{
	if (pl.m_archInstall == ARCH_INSTALL_VANISH) {
		pl.SetRenderMode(RM_COLOR);
		pl.SetRenderColor([200, 200, 255]);
		pl.SetRenderAmt(110);
	} else if (pl.m_archInstall == ARCH_INSTALL_RAGE) {
		pl.SetRenderMode(RM_COLOR);
		pl.SetRenderColor([255, 72, 72]);
		pl.SetRenderAmt(255);
	} else {
		pl.SetRenderMode(RM_NORMAL);
		pl.SetRenderColor([255, 255, 255]);
		pl.SetRenderAmt(255);
	}
}

static void
ArchInstall_Activate(ncPlayer pl, int kind, float duration)
{
	pl.m_archInstall = kind;
	pl.m_archInstallEnd = time + duration;
	pl.m_archInstallDuration = duration;
	/* The Rage meter becomes the timer: it drains from here to 0 at expiry. */
	pl.m_archInstallMeter = pl.m_ex;
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
	ArchInstall_ApplyLook(pl);
	if (kind == ARCH_INSTALL_VANISH) {
		bprint(PRINT_HIGH, sprintf("%s enters %s at %g HP for %g seconds!\n",
			pl.netname, ArchInstall_Name(kind), pl.GetHealth(), duration));
	} else {
		bprint(PRINT_HIGH, sprintf("%s enters %s for %g seconds!\n",
			pl.netname, ArchInstall_Name(kind), duration));
	}
	centerprint(pl, ArchInstall_Name(kind));
}

/** Drop an active Install without consequences (death, respawn, expiry). */
void
ArchInstall_Clear(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!is.Player(pl)) {
		return;
	}

	pl.m_archInstallEnd = 0.0f;
	pl.m_archInstallDuration = 0.0f;
	pl.m_archInstallMeter = 0.0f;
	if (pl.m_archInstall != ARCH_INSTALL_NONE) {
		/* A drained Rage meter must not restart on a leftover fraction. */
		if (pl.m_archInstall == ARCH_INSTALL_RAGE) {
			pl.m_ex = 0;
		}
		pl.m_archInstall = ARCH_INSTALL_NONE;
		pl.SendFlags |= PLAYER_HERO_ACTIONS;
		ArchInstall_ApplyLook(pl);
	}
}

/** MakePlayer: every spawn drops an active Install. The countdown selection
 * survives the FIGHT respawn (same class, so only Spawn() reruns); a boss
 * spawned outside a running match starts on Rage. */
void
ArchInstall_Respawn(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	string state;

	ArchInstall_Clear(pl);
	if (!ArchInstall_IsBoss(pl)) {
		pl.m_archInstallMode = ARCH_INSTALL_MODE_RAGE;
		return;
	}

	state = serverinfo.GetString("arena_state");
	if (state != "COUNTDOWN" && state != "LIVE" && state != "SUDDEN DEATH") {
		pl.m_archInstallMode = ArchInstall_DefaultMode(pl);
	}
	/* Rage is earned by taking damage only: no carry-over, no death award. */
	pl.m_ex = 0;
	pl.m_exDeathAwardPending = false;
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
}

/** Server input frame: a fresh Reload press during the countdown toggles
 * the selection. Live matches ignore it, so a mid-fight reload is harmless. */
void
ArchInstall_InputFrame(entity e, int currentButtons, int previousButtons)
{
	ncPlayer pl = (ncPlayer)e;

	if (!(currentButtons & INPUT_RELOAD) || (previousButtons & INPUT_RELOAD)) {
		return;
	}
	if (!ArchInstall_IsBoss(pl) || pl.m_archInstall != ARCH_INSTALL_NONE) {
		return;
	}
	if (serverinfo.GetString("arena_state") != "COUNTDOWN") {
		return;
	}

	if (pl.m_archInstallMode == ARCH_INSTALL_MODE_RAGE) {
		pl.m_archInstallMode = ARCH_INSTALL_MODE_VANISH;
		centerprint(pl, "VANISH INSTALL\nLeft at 1-2 HP: no damage taken, every hit kills, 10 seconds to live");
		sprint(pl, PRINT_HIGH, "Install: VANISH. Press Reload again for Rage.\n");
	} else {
		pl.m_archInstallMode = ARCH_INSTALL_MODE_RAGE;
		centerprint(pl, "RAGE INSTALL\nDamage taken fills Rage; a full meter gives 15 s of speed");
		sprint(pl, PRINT_HIGH, "Install: RAGE. Press Reload again for Vanish.\n");
	}
	pl.SendFlags |= PLAYER_HERO_ACTIONS;
}

/** "hero_groove_release" (Shift release) is the boss's Gauge Action: start
 * Rage early from half a meter. Returns true for the boss so the EX/Drive
 * groove paths are skipped entirely. */
bool
ArchInstall_GrooveRelease(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!ArchInstall_IsBoss(pl)) {
		return (false);
	}
	if (pl.m_archInstallMode != ARCH_INSTALL_MODE_RAGE || pl.m_archInstall != ARCH_INSTALL_NONE
	    || pl.GetHealth() <= 0.0f || pl.m_exMax <= 0) {
		return (true);
	}

	if (pl.m_ex >= pl.m_exMax) {
		ArchInstall_Activate(pl, ARCH_INSTALL_RAGE, ARCH_RAGE_AUTO_TIME);
	} else if (pl.m_ex >= ARCH_RAGE_MANUAL_MIN) {
		ArchInstall_Activate(pl, ARCH_INSTALL_RAGE, ARCH_RAGE_MANUAL_TIME);
	} else {
		return (true);
	}
	/* a Groove Action like the others: the overhead callout and the HUD
	 * cut-in. The automatic full-meter Rage and Vanish are not the
	 * player's own action, so they don't count. */
	HeroActions_MarkGrooveAction(pl, HERO_GROOVE_ACTION_RAGE_INSTALL);
	return (true);
}

/** ncPlayer::Damage, after health is deducted: feed the Rage meter, or start
 * Vanish when the boss is left alive below the threshold. There is no HP
 * floor: a hit that kills from 3 HP (or higher) never sees Vanish. */
void
ArchInstall_OnDamaged(entity e, float damagePoints)
{
	ncPlayer pl = (ncPlayer)e;

	if (damagePoints <= 0.0f || !ArchInstall_IsBoss(pl)) {
		return;
	}
	if (autocvar_arch_install_debug) {
		print(sprintf("[arch_install] %s hp=%g after %g damage (mode %i, install %i)\n",
			pl.netname, pl.GetHealth(), damagePoints, pl.m_archInstallMode, pl.m_archInstall));
	}
	if (pl.GetHealth() <= 0.0f) {
		return;
	}

	if (pl.m_archInstallMode == ARCH_INSTALL_MODE_VANISH) {
		if (pl.m_archInstall == ARCH_INSTALL_NONE && pl.GetHealth() < ARCH_VANISH_HEALTH) {
			ArchInstall_Activate(pl, ARCH_INSTALL_VANISH, ARCH_VANISH_TIME);
		}
		return;
	}

	/* While Rage runs the meter is its timer; damage does not refill it. */
	if (pl.m_archInstall != ARCH_INSTALL_NONE) {
		return;
	}
	HeroActions_AddEX(pl, (int)rint(damagePoints * ARCH_RAGE_PER_DAMAGE));
}

/** True while Vanish runs: every hit is ignored except the timer's own kill. */
bool
ArchInstall_Impervious(entity e, ncDict damageDecl)
{
	ncPlayer pl = (ncPlayer)e;

	if (!is.Player(pl) || pl.m_archInstall != ARCH_INSTALL_VANISH) {
		return (false);
	}
	return (damageDecl.GetBool("archVanishEnd") == false);
}

/** True when the attacker is a boss in Vanish: any connecting hit kills. */
bool
ArchInstall_LethalAttacker(entity attacker)
{
	ncPlayer pl = (ncPlayer)attacker;

	if (!attacker || attacker == world || !is.Player(attacker)) {
		return (false);
	}
	return (pl.m_archInstall == ARCH_INSTALL_VANISH && ArchInstall_IsBoss(pl));
}

/* Vanish ran out: the boss dies through everything, like a piledrive victim.
 * Damage() runs the rules, obituary and arena death hook. Impervious lets
 * the archVanishEnd key through. */
static void
ArchInstall_Expire(ncPlayer pl)
{
	ncDict damageDecl;

	if (pl.m_archInstall == ARCH_INSTALL_VANISH && pl.GetHealth() > 0.0f) {
		damageDecl = spawn(ncDict);
		damageDecl.AddKey("damage", itos((int)(ceil(pl.GetHealth()) + 1.0f)));
		damageDecl.AddKey("noArmor", "1");
		damageDecl.AddKey("noGod", "1");
		damageDecl.AddKey("unblockable", "1");
		damageDecl.AddKey("archVanishEnd", "1");
		damageDecl.AddKey("weapon", "arch_vanish");
		bprint(PRINT_HIGH, sprintf("%s ran out of Vanish Install.\n", pl.netname));
		pl.Damage(pl, pl, damageDecl, 1.0, [0, 0, -1], pl.origin);
		remove(damageDecl);
	}
	ArchInstall_Clear(pl);
}

/** Once per server tick (entry.qc) for every player: expiry, the automatic
 * Rage trigger, and the HUD keys every client reads through the arena
 * snapshot next to arch_health. */
void
ArchInstall_ServerFrame(entity e)
{
	ncPlayer pl = (ncPlayer)e;
	float remaining = 0.0f;

	if (!ArchInstall_IsBoss(pl)) {
		return;
	}

	if (pl.m_archInstall != ARCH_INSTALL_NONE) {
		if (time >= pl.m_archInstallEnd) {
			ArchInstall_Expire(pl);
		} else {
			remaining = pl.m_archInstallEnd - time;
			if (pl.m_archInstall == ARCH_INSTALL_RAGE && pl.m_archInstallDuration > 0.0f) {
				pl.m_ex = pl.m_archInstallMeter * (remaining / pl.m_archInstallDuration);
			}
		}
	} else if (pl.GetHealth() > 0.0f && pl.m_archInstallMode == ARCH_INSTALL_MODE_RAGE
	    && pl.m_exMax > 0 && pl.m_ex >= pl.m_exMax) {
		ArchInstall_Activate(pl, ARCH_INSTALL_RAGE, ARCH_RAGE_AUTO_TIME);
		remaining = ARCH_RAGE_AUTO_TIME;
	}

	ArchInstall_Publish("arch_install_mode", pl.m_archInstallMode);
	ArchInstall_Publish("arch_install", pl.m_archInstall);
	ArchInstall_Publish("arch_install_time", ceil(remaining));
	ArchInstall_Publish("arch_rage", floor(pl.m_ex));
	ArchInstall_Publish("arch_rage_max", max(1, pl.m_exMax));
}
#endif
