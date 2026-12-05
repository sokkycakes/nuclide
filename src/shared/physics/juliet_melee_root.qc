/* The mesh is in-place; apply the removed source travel to the collision hull.
 * Use the existing predicted melee timer, so replay never adds a frame twice. */
#include "juliet_melee_root_data.qc"

/* Run before movement inputs are saved: wall-jump/air-dodge also read that
 * snapshot. Authored root travel remains responsible for horizontal motion. */
void
Juliet_MeleeLockMovement(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (pl.GetDefString("hero_tool") != "juliet" || pl.health <= 0
	    || pl.m_heroMeleeHolster <= 0 || pl.anim_top_delay <= 0
	    || pl.movetype != MOVETYPE_WALK || pl.vehicle
	    || Stiletto_Combat_IsFullyStunned(pl) || !HeroActions_CanAttack(pl)) return;
	if (pl.anim_top != frameforname(pl.modelindex, "pd_psycho_blade")
	    && pl.anim_top != frameforname(pl.modelindex, "pd_psycho_knife")) return;
	input_movevalues = '0 0 0';
	input_buttons &= ~(INPUT_JUMP | INPUT_CROUCH | INPUT_PRONE | INPUT_SPRINT);
	pl.velocity[0] = pl.velocity[1] = 0;
}

vector
Juliet_MeleeRootSample(bool blade, float elapsed)
{
	float sample = bound(0, elapsed * 60, blade ? 53 : 39);
	int first = (int)floor(sample);
	int last = min(first + 1, blade ? 53 : 39);
	float blend = sample - first;
	if (blade) return julietRootBlade[first] * (1-blend) + julietRootBlade[last] * blend;
	return julietRootKnife[first] * (1-blend) + julietRootKnife[last] * blend;
}

void
Juliet_MeleeRootMove(entity player)
{
	ncPlayer pl = (ncPlayer)player;
	if (pl.GetDefString("hero_tool") != "juliet" || input_timelength <= 0
	    || pl.m_heroMeleeHolster <= 0 || pl.anim_top_delay <= 0
	    || pl.movetype != MOVETYPE_WALK || pl.vehicle
	    || pl.HasVFlags(VFL_FROZEN | VFL_INCAPACITATED)
	    || Stiletto_Combat_IsFullyStunned(pl) || !HeroActions_CanAttack(pl)) return;
	bool blade = pl.anim_top == frameforname(pl.modelindex, "pd_psycho_blade");
	if (!blade && pl.anim_top != frameforname(pl.modelindex, "pd_psycho_knife")) return;
	string def = pl.GetDefString(blade ? "hero_melee_weapon_stage3" : "hero_melee_weapon");
	float elapsed = max(0, stof(EntityDef_GetKeyValue(def, "fireRate")) - pl.m_heroMeleeHolster);
	vector travel = Juliet_MeleeRootSample(blade, pl.MeleeGestureTime(pl.anim_top, elapsed + input_timelength))
	              - Juliet_MeleeRootSample(blade, pl.MeleeGestureTime(pl.anim_top, elapsed));
	if (vlen(travel) < 0.00001) return;
	vector forward = anglesToForward([0, pl.v_angle[1], 0]);
	vector left = [-forward[1], forward[0], 0];
	vector displacement = forward * travel[0] + left * travel[1];

	/* Reuse the swept player hull, wall sliding and stair handling. This is
	 * displacement, not an impulse: friction must not erase the authored step
	 * or leave a lunge velocity after the animation. Gravity ran normally. */
	entity oldSelf = self;
	self = pl;
	vector savedVelocity = pl.velocity;
	vector savedBase = pl.m_pmoveBaseVelocity;
	pl.velocity = displacement / input_timelength;
	pl.m_pmoveBaseVelocity = '0 0 0';
	PMoveCustom_Move();
	pl.velocity = savedVelocity;
	pl.m_pmoveBaseVelocity = savedBase;
	PMoveCustom_Categorize();
	setorigin(pl, pl.origin);
	touchtriggers();
	self = oldSelf;
}
