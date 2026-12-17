/*
 * Copyright (c) 2016-2024 Vera Visions LLC.
 *
 * Permission to use, copy, modify, and distribute this software for any
 * purpose with or without fee is hereby granted, provided that the above
 * copyright notice and this permission notice appear in all copies.
 *
 * THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 * WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 * ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 * WHATSOEVER RESULTING FROM LOSS OF MIND, USE, DATA OR PROFITS, WHETHER
 * IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING
 * OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
*/

void Grapple_Precache(void);

void
ncAttack::ncAttack(void)
{
#ifdef SERVER
	m_weaponOwner = __NULL__;
	/* Spawn definitions set their model before Launch runs. */
	Grapple_Precache();
#endif
}

#ifdef SERVER
/* One networked endpoint pair; the client draws a continuous rope each frame. */
void
Grapple_RemoveRope(entity hook)
{
	if (hook.goalentity) remove(hook.goalentity);
	hook.goalentity = __NULL__;
}

/* The hook is a plain server entity with no SendEntity of its own, and
 * Bulwark only networks SendEntity entities (its getentity() has no
 * engine-side state to read either). So the rope entity carries the hook:
 * position, velocity (the client extrapolates between updates), angles and
 * model, and the client draws both the hook and the cable from it. */
float
Grapple_SendRope(entity recipient, float changed)
{
	entity hook = self.enemy;
	if (!self.owner || !hook) return false;
	WriteByte(MSG_ENTITY, ENT_GRAPPLE_ROPE);
	WriteEntity(MSG_ENTITY, self.owner);
	WriteEntity(MSG_ENTITY, hook);
	WriteByte(MSG_ENTITY, self.skin);
	WriteCoord(MSG_ENTITY, hook.origin[0]);
	WriteCoord(MSG_ENTITY, hook.origin[1]);
	WriteCoord(MSG_ENTITY, hook.origin[2]);
	WriteCoord(MSG_ENTITY, hook.velocity[0]);
	WriteCoord(MSG_ENTITY, hook.velocity[1]);
	WriteCoord(MSG_ENTITY, hook.velocity[2]);
	WriteAngle(MSG_ENTITY, hook.angles[0]);
	WriteAngle(MSG_ENTITY, hook.angles[1]);
	WriteAngle(MSG_ENTITY, hook.angles[2]);
	WriteShort(MSG_ENTITY, hook.modelindex);
	return true;
}

/* push the hook's current state to clients now */
void
Grapple_SyncRope(entity hook)
{
	entity rope = hook.goalentity;
	if (!rope) return;
	ncPlayer pl = (ncPlayer)hook.owner;
	rope.skin = (pl && pl.m_pmoveHookVelocity != g_vec_null) ? 1 : 0;
	setorigin(rope, hook.origin);
	rope.oldorigin = hook.origin;
	rope.SendFlags = 1;
}

void
Grapple_UpdateRope(void)
{
	entity hook = self;
	ncPlayer pl = (ncPlayer)hook.owner;
	if (!pl || pl.m_hook != hook || pl.health <= 0 || pl.HasVFlags(VFL_FAKESPEC)) {
		Grapple_RemoveRope(hook);
		if (pl && pl.m_hook == hook) Grapple_Clear(pl);
		else remove(hook);
		return;
	}
	entity rope = hook.goalentity;
	float latched = pl.m_pmoveHookVelocity != g_vec_null;
	if (rope && (rope.skin != latched || rope.oldorigin != hook.origin)) {
		Grapple_SyncRope(hook);
	}
	hook.nextthink = time + 0.05;
}

void
Grapple_BuildRope(entity hook)
{
	entity rope = spawn();
	rope.classname = "stiletto_grapple_rope";
	rope.owner = hook.owner;
	rope.enemy = hook;
	PP_Inherit(rope, hook);
	rope.solid = SOLID_NOT;
	rope.SendEntity = Grapple_SendRope;
	rope.SendFlags = 1;
	/* Both endpoints are needed even when the anchor is outside the PVS.
	 * Parallel Play's inherited dimension masks still isolate each arena. */
	rope.pvsflags = hook.pvsflags = PVSF_IGNOREPVS;
	setorigin(rope, hook.origin);
	rope.oldorigin = hook.origin;
	hook.goalentity = rope;
	hook.think = Grapple_UpdateRope;
	hook.nextthink = time + 0.05;
}
#endif

void
Grapple_Clear(entity ent)
{
	ncPlayer pl = (ncPlayer)ent;

#ifdef SERVER
	ncActor act = (ncActor)ent;

	if (pl.m_pmoveHookVelocity != g_vec_null) {
		sound(pl, CHAN_WEAPON, "sound/hook_retract.wav", 1.0f, ATTN_NORM);
	}

	if (act.m_hook != __NULL__) {
		Grapple_RemoveRope(act.m_hook);
		act.m_hook.skin = 0;
		remove(act.m_hook);
		act.m_hook = __NULL__;
	}
#endif
	pl.m_pmoveHookVelocity = g_vec_null;
	pl.m_stilettoGrappleHeld = 0;
#ifdef SERVER
	/* Packed on PLAYER_PUNCHANGLE; without this the client keeps pulling
	 * from the last latched snapshot. */
	pl.SendFlags |= PLAYER_PUNCHANGLE;
#endif
}

void
Grapple_BreakFromHit(entity ent)
{
	ncPlayer pl = (ncPlayer)ent;

	Grapple_Clear(ent);
	/* The boss has no rope and no punish: a hit must not eat the held lunge
	 * charge, or the release after it would never launch. */
	if (pl.GetDefFloat("stiletto_arch_boss") > 0.0f) {
		return;
	}
	/* Holding RMB must not keep the latch or re-fire until a fresh press. */
	pl.m_stilettoGrappleActionHeld = 0;
}

void
Grapple_Precache(void)
{
	precache_model("models/projectiles/collier_grapple/hook.mdl");
	precache_sound("sound/hook_fire.wav");
	precache_sound("sound/hook_hit.wav");
	precache_sound("sound/hook_retract.wav");
	precache_sound("sound/hook_bounce.wav");
}

#ifdef SERVER
void
ncAttack::SetWeaponOwner(ncWeapon weaponOwner)
{
	m_weaponOwner = weaponOwner;
}

ncWeapon
ncAttack::GetWeaponOwner(void)
{
	return (m_weaponOwner);
}

void
Grapple_Touch(void)
{
	ncPlayer pl = (ncPlayer)self.owner;
	entity hit = other;

	/* QW KTX grapple.c: ignore self; do not latch the player's own missiles */
	if (hit == (entity)pl) {
		return;
	}

	if (hit && hit != world && hit.owner == pl && hit != pl.m_hook) {
		return;
	}

#ifdef SERVER
	if (hit && hit != world && hit.takedamage) {
		ncSurfacePropEntity vict = (ncSurfacePropEntity)hit;

		if (vict.m_nuclideFlags & (1 << 18)) {
			Grapple_Clear(pl);
			return;
		}
		ncDict dmg = spawn(ncDict);
		dmg.AddKey("damage", "1");
		vict.Damage(pl, pl, dmg, 1.0f, normalize(hit.origin - pl.origin), trace_endpos);
		remove(dmg);
		Grapple_Clear(pl);
		return;
	}
#endif

#ifdef GEARBOX
	string tex = getsurfacetexture(trace_ent, getsurfacenearpoint(trace_ent, trace_endpos));

	/* only if name "XENO_GRAPPLE_" according to TWHL */
	if (substring(tex, 0, 13) == "xeno_grapple_") {
#else
	if (1) {
#endif
		pl.flags &= ~FL_ONGROUND;
		pl.m_hook.movetype = MOVETYPE_NONE;
		pl.m_hook.touch = __NULL__;
		pl.m_hook.velocity = g_vec_null;
		pl.m_hook.solid = SOLID_NOT;
		sound(pl, CHAN_WEAPON, "sound/hook_hit.wav", 1.0f, ATTN_NORM);
		pl.m_pmoveHookVelocity = pl.m_hook.origin;
		pl.m_stilettoGrappleHeld = ((input_buttons & INPUT_PRIMARY) || pl.m_stilettoGrappleActionHeld) ? 1 : 0;
#ifdef SERVER
		/* latch shows at once instead of on the next 20 Hz rope update */
		Grapple_SyncRope(pl.m_hook);
#endif
	}  else {
		sound(pl, CHAN_WEAPON, "sound/hook_bounce.wav", 1.0f, ATTN_NORM);
		Grapple_Clear(pl);
	}
}


void
ncAttack::Launch(vector startPos, vector launchDir, float fuseOffset, float powerMultiplier, float dmgMultiplier)
{
	ncEntity plantedEntity;
	ncPlayer ourOwner = (ncPlayer)m_weaponOwner.owner;
	vector forwardDir = g_vec_null;

	bool willPlant = GetSpawnBool("plant");
	bool willDrop = GetSpawnBool("drop");
	bool grappleHook = GetSpawnBool("grappleHook");
	bool grappleUnhook = GetSpawnBool("grappleUnhook");

	if (willPlant) {
		string classToPlant = GetSpawnString("def_plant");
		bool willPlantOnGround = GetSpawnBool("plantOnGround");
		float plantDistance = GetSpawnFloat("plantDistance");
		vector forwardPos = (anglesToForward(launchDir) * plantDistance);
		float plantOffset = GetSpawnFloat("plantOffset");

		/* this doesn't need to be customize right now, as testDistance in ncWeapon handles a test */
		traceline(startPos, startPos + forwardPos, MOVE_NORMAL, m_weaponOwner);
		plantedEntity = spawnClass(classToPlant, trace_endpos + (trace_plane_normal * plantOffset));
		plantedEntity.SetAngles(vectoangles(trace_plane_normal));
	} else if (willDrop) {
		string classToDrop = GetSpawnString("def_drop");
		float dropDistance = GetSpawnFloat("dropDistance");
		plantedEntity = spawnClass(classToDrop, startPos + (anglesToForward(launchDir) * dropDistance));
		plantedEntity.SetAngles([0, launchDir[1], 0]);
		plantedEntity.Spawn();
	}

	if (grappleHook) {
		if (ourOwner.m_stilettoGrappleCharges < 1) {
			Destroy();
			return;
		}

		if (ourOwner.m_hook != __NULL__) {
			/* play the looping reel anim once */
			/*if (ourOwner.a_ammo1 == 1) {
				ourOwner.a_ammo1 = 2;
				//Weapons_ViewAnimation(pl, BARN_FIRETRAVEL);
			} else if (ourOwner.a_ammo1 == 2) {
				ourOwner.m_hook.skin = 1;
			}*/

			forwardDir = anglesToForward(ourOwner.v_angle);
			vector src = ourOwner.GetEyePos();
			traceline(src, src + (forwardDir * 32), MOVE_NORMAL, ourOwner);

			//if (trace_ent.takedamage == DAMAGE_YES && trace_ent.iBleeds) {
			//	Damage_Apply(trace_ent, pl, 25, WEAPON_GRAPPLE, DMG_GENERIC);
			//}
			//ourOwner.m_timeUntilNextAttack = 0.5f;
			return;
		}

		forwardDir = anglesToForward(ourOwner.v_angle);
		{
			vector src = ourOwner.GetEyePos();
			float maxR = Stiletto_GrappleMaxRange(ourOwner);
			vector hookStart;
			vector toTarget;
			float distToHit;
			float hookSpeed;

			traceline(src, src + (forwardDir * maxR), MOVE_NORMAL, ourOwner);
			if (trace_fraction >= 1.0f) {
				Destroy();
				return;
			}

			hookStart = src + (forwardDir * 16.0f);
			toTarget = trace_endpos - hookStart;
			distToHit = vlen(toTarget);
			if (distToHit < 1.0f) {
				toTarget = forwardDir;
			} else {
				toTarget = toTarget * (1.0f / distToHit);
			}

			hookSpeed = STILETTO_GRAPPLE_HOOK_SPEED_QUAKE;
			ourOwner.m_hook = spawn();
			setorigin(ourOwner.m_hook, hookStart);
			ourOwner.m_hook.owner = ourOwner;
			PP_Inherit(ourOwner.m_hook, ourOwner);
			ourOwner.m_hook.velocity = toTarget * hookSpeed;
			ourOwner.m_hook.movetype = MOVETYPE_FLYMISSILE;
			ourOwner.m_hook.solid = SOLID_BBOX;
			ourOwner.m_hook.angles = vectoangles(ourOwner.m_hook.velocity);
			ourOwner.m_hook.touch = Grapple_Touch;
			setsize(ourOwner.m_hook, [-4,-4,-4], [4,4,4]);
			/* Preserve the previous projectile hull when replacing its artwork.
			 * FTE's setmodelrealbox otherwise changes collision with the mesh. */
			string collisionModel = GetSpawnString("model_collision");
			if (STRING_SET(collisionModel)) {
				precache_model(collisionModel);
				setmodel(ourOwner.m_hook, collisionModel);
				vector hookMins = ourOwner.m_hook.mins;
				vector hookMaxs = ourOwner.m_hook.maxs;
				setmodel(ourOwner.m_hook, GetSpawnString("model"));
				setsize(ourOwner.m_hook, hookMins, hookMaxs);
			} else {
				setmodel(ourOwner.m_hook, GetSpawnString("model"));
			}
			Grapple_BuildRope(ourOwner.m_hook);
			sound(ourOwner, CHAN_WEAPON, "sound/hook_fire.wav", 1.0f, ATTN_NORM);
			ourOwner.m_stilettoGrappleCharges -= 1;
			
			/* Set midair flag if not on ground or wall */
			if (!(ourOwner.flags & FL_ONGROUND) && !(ourOwner.m_nuclideFlags & VFL_STILETTO_WALL)) {
				ourOwner.m_stilettoGrappleUsedInMidair = true;
			}
		}
	} else if (grappleUnhook) {
		Grapple_Clear(ourOwner);
	}

	/* free up the entity slot */
	Destroy();
}

#endif


#ifdef SERVER
ncAttack
ncAttack_SpawnDef(string entityDef, ncActor theOwner)
{
	entity oldself = self;

	ncAttack rocket = spawn(ncAttack);
	rocket.owner = theOwner;
	PP_Inherit(rocket, theOwner);
	self = rocket;
	EntityDef_SpawnClassname(entityDef);
	self = oldself;
	rocket.SetWeaponOwner(theOwner.m_activeWeapon);
	rocket.Launch(theOwner.GetEyePos(), theOwner.GetViewAngle(), (time - theOwner.m_weaponCookingTime), 0.0f, 0.0f);
	return rocket;
}

ncAttack
ncAttack_SpawnDefAtPosition(string entityDef, ncActor theOwner, vector vecOrigin, vector vecAngles)
{
	entity oldself = self;
	ncAttack rocket = spawn(ncAttack);
	rocket.owner = theOwner;
	PP_Inherit(rocket, theOwner);
	self = rocket;
	EntityDef_SpawnClassname(entityDef);
	self = oldself;
	rocket.SetWeaponOwner(theOwner.m_activeWeapon);
	rocket.Launch(vecOrigin, vecAngles, (time - theOwner.m_weaponCookingTime), 0.0f, 0.0f);
	ncLog("%S %v, %v", entityDef, vecOrigin, vecAngles);
	return rocket;
}

ncAttack
ncAttack_SpawnDefAttachment(string entityDef, ncActor theOwner, int attachmentID)
{
	entity oldself = self;
	float skeletonIndex = skel_create(theOwner.modelindex);
	vector attachmentPos =  gettaginfo(theOwner, skel_get_numbones(skeletonIndex) + attachmentID);
	skel_delete(skeletonIndex);
	ncAttack rocket = spawn(ncAttack);
	rocket.owner = theOwner;
	PP_Inherit(rocket, theOwner);
	self = rocket;
	EntityDef_SpawnClassname(entityDef);
	self = oldself;
	rocket.SetWeaponOwner(theOwner.m_activeWeapon);
	rocket.Launch(attachmentPos, theOwner.GetViewAngle(), (time - theOwner.m_weaponCookingTime), 0.0f, 0.0f);
	return rocket;
}
#endif
