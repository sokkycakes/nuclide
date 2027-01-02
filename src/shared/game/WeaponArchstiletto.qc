/*
 * Archstiletto lunge ability helpers (no QC subclass — avoids CSQC vtable
 * mismatch on ncWeaponBaseMelee children). Called from ncWeapon ability hooks
 * when declclass is weapon_archstiletto.
 *
 * Two lunges share the right click:
 *   - standing (arena boss only; the roster hero shoulder-charges instead,
 *     see physics/arch_charge.qc): a quick lunge with a fixed strength and some lift, fast but
 *     mid range (STILETTO_LUNGE_QUICK_*, Stiletto_Lunge_PreMove/PostMove).
 *   - crouched: crouching charges the full lunge like L4D's Hunter, right
 *     click releases it with the charge built so far, and standing up cancels
 *     the charge (Archstiletto_CrouchChargeFrame).
 */

/* Shared physics frame (client prediction and server): crouching starts the
 * charge once the lunge is off cooldown, standing up (or dying, or being
 * punished) drops it. The charge itself accumulates in Stiletto_EndPhysicsFrame. */
void
Archstiletto_CrouchChargeFrame(entity playerEnt)
{
	ncPlayer o = (ncPlayer)playerEnt;
	bool crouched;

	if (!o) {
		return;
	}

	crouched = (o.m_nuclideFlags & VFL_CROUCHING) ? true : false;

	if (!crouched || o.health <= 0 || o.m_stilettoPunishState) {
		if (o.m_stilettoLungeCharging) {
			o.m_stilettoLungeCharging = 0;
			o.m_stilettoLungeCharge = 0.0f;
		}
		return;
	}

	if (o.m_stilettoLungeCharging || o.m_stilettoLungeCooldown > 0.0f) {
		return;
	}

	if (o.GetDefString("hero_tool") != "lunge") {
		return;
	}

	o.m_stilettoLungeCharging = 1;
	o.m_stilettoLungeCharge = 0.0f;
}

/* Release the crouch charge as the full lunge (the pre-2026-12-23 behaviour
 * of letting go of right click). */
static void
Archstiletto_ReleaseCharge(ncPlayer o)
{
	float held;
	float strength;

	o.m_stilettoLungeCharging = 0;

	held = o.m_stilettoLungeCharge;
	o.m_stilettoLungeCharge = 0.0f;

	if (held < 0.0f) {
		held = 0.0f;
	}

	strength = held / STILETTO_LUNGE_CHARGE_TIME;
	if (strength > 1.0f) {
		strength = 1.0f;
	}
	if (strength < STILETTO_LUNGE_MIN_STRENGTH) {
		strength = STILETTO_LUNGE_MIN_STRENGTH;
	}

	o.m_stilettoLungeSeqStrength = strength;
	o.m_stilettoLungeCooldown = STILETTO_LUNGE_COOLDOWN;
	Stiletto_Lunge_RequestLaunch(o, strength);
	/* Scale the final impulse, not charge fraction (which has a base speed). */
	if (!(o.flags & FL_ONGROUND))
		o.m_stilettoLungeLaunch = STILETTO_LUNGE_LAUNCH_AIR;
}

void
Archstiletto_AbilityPress(entity playerEnt)
{
	ncPlayer o = (ncPlayer)playerEnt;

	if (!o) {
		return;
	}

	/* Wall re-lunge: press while wall-touching and a sequence is active.
	 * A quick lunge still in flight repeats as a quick lunge. */
	if ((o.m_nuclideFlags & VFL_STILETTO_WALL)
	    && o.m_stilettoLungeSeqStrength > 0.0f) {
		if (o.m_stilettoLungeFlight == STILETTO_LUNGE_FLIGHT_QUICK) {
			o.m_stilettoLungeLaunch = STILETTO_LUNGE_LAUNCH_QUICK;
		} else {
			Stiletto_Lunge_RequestLaunch(o, o.m_stilettoLungeSeqStrength);
		}
		return;
	}

	/* Crouched with a charge going: right click lets it go. */
	if (o.m_stilettoLungeCharging) {
		Archstiletto_ReleaseCharge(o);
		return;
	}

	if (o.m_stilettoLungeCooldown > 0.0f) {
		return;
	}

	/* Still crouched (charge not started yet this frame): charge first. */
	if (o.m_nuclideFlags & VFL_CROUCHING) {
		return;
	}

	/* Standing: quick lunge. Strength only feeds the wall re-lunge check. */
	o.m_stilettoLungeSeqStrength = STILETTO_LUNGE_MIN_STRENGTH;
	o.m_stilettoLungeCooldown = STILETTO_LUNGE_QUICK_COOLDOWN;
	o.m_stilettoLungeLaunch = STILETTO_LUNGE_LAUNCH_QUICK;
}

/* Letting go of right click does nothing now: the charge belongs to crouch. */
void
Archstiletto_AbilityRelease(entity playerEnt)
{
}
