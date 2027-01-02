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

#ifdef CLIENT
/* Vagrant throwknife trail (implemented in src/client/vagrant_projectile_trail.qc). */
void VagrantTrail_Queue(ncProjectile pr, vector right, vector up);
void JulietChargeFX_QueueProjectile(ncProjectile pr);
void VagrantTrail_Clear(ncProjectile pr);
#endif

void
ncProjectile::ncProjectile(void)
{
#ifdef SERVER
	m_iProjectileAnimEnd = 0i;
	m_iProjectileAnimStart = 0i;
	m_flProjectileFramerate = 0.1f; /* default to 10 hz */

	/* defAPI */
	m_defDamage = __NULL__;
	m_defSplashDamage = __NULL__;
	m_vecLaunchVelocity = g_vec_null;
	m_flThrust = 0.0f;
	m_flThrustStart = 0.0f;
	m_flThrustEnd = 0.0f;
	m_flFrictionLinear = 0.0f;
	m_flBounce = 0.0f;
	m_flMass = 0.0f;
	m_flGravity = 0.0f;
	m_flFuse = 0.0f;
	m_bDetonateOnFuse = false;
	m_bDetonateOnDeath = false;
	m_bDetonateOnWorld = false;
	m_bDetonateOnActor = false;
	m_bImpactEffect = false;
	m_bImpactGib = false;
	m_matDetonate = __NULL__;
	m_flDecalSize = 0.0f;
	m_partSmokeFly = __NULL__;
	m_partFXPath = __NULL__;
	m_partModelDetonate = __NULL__;
	m_partSmokeDetonate = __NULL__;
	m_partSmokeBounce = __NULL__;
	m_partSmokeFuse = __NULL__;
	m_iDebrisCount = 0i;
	m_bDebrisStick = false;
	m_vecDebrisOffset = g_vec_null;
	m_vecDetonateOffset = g_vec_null;
	m_vecDamageOffset = g_vec_null;
	m_vecImpactPos = g_vec_null;
	m_vecLightColor = g_vec_null;
	m_flLightRadius = 0.0f;
	m_flLightOffset = 0.0f;
	m_vecExplodeLightColor = g_vec_null;
	m_fExplodelLightRadius = 0.0f;
	m_fExplodelLightFadetime = 0.0f;
	m_sndFly = __NULL__;
	m_sndExplode = __NULL__;
	m_sndBounce = __NULL__;
	m_vecSpawnMins = g_vec_null;
	m_vecSpawnMaxs = g_vec_null;
	m_flSpawnFrame = 0;
	m_vecSpawnOrigin = g_vec_null;
	m_thrustHandler = __NULL__;
	m_damageVolumeTimer = __NULL__;
	m_damageVolumeInterval = 0;
	m_actorHitRadius = 0;
	m_actorZoneTimer = __NULL__;

	/* ETQW-additions */
	m_bIsBullet = false;
	m_iShots = 1i;
	m_vecSpread = [0.0, 0.0, 0.0];
	m_strDecalGroup = __NULL__;
	m_flRange = 8192.0f;


	/* Nuclide additions */
	m_bStickToWorld = false;
	m_bStickToActor = false;
	m_bThrustHoming = false;
	m_bInheritVelocity = false;
	m_noFX = false;
#endif
}

#ifdef SERVER
void
ncProjectile::SpawnKey(string keyName, string setValue)
{
	switch (keyName) {
	case "OnDetonate":
		m_outputOnDetonate = PrepareOutput(m_outputOnDetonate, setValue);
		break;
	case "def_damage": /* direct damage, upon touch */
		m_defDamage = ReadString(setValue);
		break;
	case "def_splash_damage": /* direct damage, upon touch */
		m_defSplashDamage = ReadString(setValue);
		break;
	case "velocity":
		m_vecLaunchVelocity = ReadVector(setValue);
		break;
	case "health": /* amount of dmg the projectile can take */
		health = ReadFloat(setValue);
		break;
	case "model":
		model = ReadString(setValue);
		break;
	case "velocity":
		velocity = ReadVector(setValue);
		break;
	case "angular_velocity": /* sets avelocity */
		avelocity = ReadVector(setValue);
		break;
	case "thrust": /* rate of acceeleration */
		m_flThrust = ReadFloat(setValue);
		break;
	case "thrust_start": /* when to begin accel */
		m_flThrustStart = ReadFloat(setValue);
		break;
	case "thrust_end": /* when to stop accel */
		m_flThrustEnd = ReadFloat(setValue);
		break;
	case "linear_friction": /* air friction */
		m_flFrictionLinear = ReadFloat(setValue);
		break;
	case "bounce": /* bounce multiplier */
		m_flBounce = ReadFloat(setValue);
		break;
	case "mass":
		m_flMass = ReadFloat(setValue);
		break;
	case "gravity": /* 0 means no gravity */
		m_flGravity = ReadFloat(setValue);
		break;
	case "fuse": /* fuse time in seconds */
		m_flFuse = ReadFloat(setValue);
		break;
	case "detonate_on_fuse": /* should it detonate when fuse runs out? */
		m_bDetonateOnFuse = ReadBool(setValue);
		break;
	case "detonate_on_death": /* should it detonate when it gets damaged enough? */
		m_bDetonateOnDeath = ReadBool(setValue);
		break;
	case "detonate_on_world": /* should it detonate when touching world? */
		m_bDetonateOnWorld = ReadBool(setValue);
		break;
	case "detonate_on_actor": /* should it detonate when touching a monster/player */
		m_bDetonateOnActor = ReadBool(setValue);
		break;
	case "impact_damage_effect": /* blood splats? */
		m_bImpactEffect = ReadBool(setValue);
		break;
	case "impact_gib": /* gibs */
		m_bImpactGib = ReadBool(setValue);
		break;
	case "decal_detonate":
	case "mtr_detonate":
		m_matDetonate = ReadString(setValue);
		break;
	case "decal_size":
		m_flDecalSize = ReadFloat(setValue);
		break;
	case "smoke_fly":
		m_partSmokeFly = ReadString(setValue);
		break;
	case "fx_path":
		m_partFXPath = ReadString(setValue);
		break;
	case "model_detonate":
		m_partModelDetonate = ReadString(setValue);
		break;
	case "smoke_detonate":
		m_partSmokeDetonate = ReadString(setValue);
		break;
	case "smoke_bounce":
		m_partSmokeBounce = ReadString(setValue);
		break;
	case "smoke_fuse":
		m_partSmokeFuse = ReadString(setValue);
		break;
	case "debris_count":
		m_iDebrisCount = ReadInt(setValue);
		break;
	case "debris_stick":
		m_bDebrisStick = ReadBool(setValue);
		break;
	case "debris_offset":
		m_vecDebrisOffset = ReadVector(setValue);
		break;
	case "detonate_offset":
		m_vecDetonateOffset = ReadVector(setValue);
		break;
	case "damage_offset":
		m_vecDamageOffset = ReadVector(setValue);
		break;
	case "projectile_debris":
		m_defProjectileDebris = ReadString(setValue);
		break;
	/*case "def_debris":
		break;
	case "def_shrapnel":
		break;
	case "mtr_light_shader":
		break;*/
	case "light_color":
		m_vecLightColor = ReadVector(setValue);
		break;
	case "light_radius":
		m_flLightRadius = ReadFloat(setValue);
		break;
	case "light_offset":
		m_flLightOffset = ReadFloat(setValue);
		break;
	/*case "mtr_explode_light_shader":
		break;*/
	case "explode_light_color":
		m_vecExplodeLightColor = ReadVector(setValue);
		break;
	case "explode_light_radius":
		m_fExplodelLightRadius = ReadFloat(setValue);
		break;
	case "explode_light_fadetime":
		m_fExplodelLightFadetime = ReadFloat(setValue);
		break;
	case "snd_fly":
		m_sndFly = ReadString(setValue);
		break;
	case "snd_explode":
		m_sndExplode = ReadString(setValue);
		break;
	case "snd_bounce":
		m_sndBounce = ReadString(setValue);
		break;
	/* ETQW-additions */
	case "is_bullet":
		m_bIsBullet = ReadBool(setValue);
		break;
	case "hitscans":
		m_iShots = ReadInt(setValue);
		break;
	case "spread":
		m_vecSpread = ReadVector(setValue);
		break;
	case "spread_x":
		m_vecSpread[0] = ReadFloat(setValue);
		break;
	case "spread_y":
		m_vecSpread[1] = ReadFloat(setValue);
		break;
	case "decal_impact":
		m_strDecalGroup = ReadString(setValue);
		break;
	case "range":
		m_flRange = ReadFloat(setValue);
		break;
	/* Nuclide additions */
	case "stick_to_world":
		m_bStickToWorld = ReadBool(setValue);
		break;
	case "stick_to_actor":
		m_bStickToActor = ReadBool(setValue);
		break;
	case "mins":
		m_vecSpawnMins = ReadVector(setValue);
		break;
	case "maxs":
		m_vecSpawnMaxs = ReadVector(setValue);
		break;
	case "thrust_homing":
		m_bThrustHoming = ReadBool(setValue);
		break;
	case "frame":
		m_flSpawnFrame = ReadFloat(setValue);
		break;
	case "inherit_velocity":
		m_bInheritVelocity = ReadBool(setValue);
		break;
	case "offset":
		m_vecSpawnOrigin = ReadVector(setValue);
		break;
	case "damage":
		m_flDamage = ReadFloat(setValue);
		break;
	case "thrown":
		m_bThrown = ReadBool(setValue);
		break;
	case "reflects":
		m_bReflect = ReadBool(setValue);
		break;
	case "trackEnemy":
		m_bTrackEnemy = ReadBool(setValue);
		break;
	case "trackJitter":
		m_trackJitter = ReadVector(setValue);
		break;
	case "trackDelay":
		m_trackDelay = ReadFloat(setValue);
		break;
	case "def_planeImpact":
		m_defPlaneImpact = ReadString(setValue);
		break;
	case "noFX":
		m_noFX = ReadBool(setValue);
		break;
	case "snd_hitBody":
	case "snd_hitActor":
		m_sndHitActor = ReadString(setValue);
		break;
	case "snd_hitWorld":
		m_sndHitWorld = ReadString(setValue);
		break;
	case "damage_delay":
		m_damageDelay = ReadFloat(setValue);
		break;
	case "god":
		flags |= FL_GODMODE;
		break;
	default:
		super::SpawnKey(keyName, setValue);
		break;
	}
}

void
ncProjectile::Save(float handle)
{
	super::Save(handle);

	SaveInt(handle, "m_iProjectileAnimEnd", m_iProjectileAnimEnd);
	SaveInt(handle, "m_iProjectileAnimStart", m_iProjectileAnimStart);
	SaveFloat(handle, "m_flProjectileFramerate", m_flProjectileFramerate);
	SaveFloat(handle, "m_flDmgMultiplier", m_flDmgMultiplier);
	SaveString(handle, "m_defDamage", m_defDamage);
	SaveString(handle, "m_defSplashDamage", m_defSplashDamage);
	SaveVector(handle, "m_vecLaunchVelocity", m_vecLaunchVelocity);
	SaveFloat(handle, "m_flThrust", m_flThrust);
	SaveFloat(handle, "m_flThrustStart", m_flThrustStart);
	SaveFloat(handle, "m_flThrustEnd", m_flThrustEnd);
	SaveFloat(handle, "m_flFrictionLinear", m_flFrictionLinear);
	SaveFloat(handle, "m_flBounce", m_flBounce);
	SaveFloat(handle, "m_flMass", m_flMass);
	SaveFloat(handle, "m_flGravity", m_flGravity);
	SaveFloat(handle, "m_flFuse", m_flFuse);
	SaveBool(handle, "m_bDetonateOnFuse", m_bDetonateOnFuse);
	SaveBool(handle, "m_bDetonateOnDeath", m_bDetonateOnDeath);
	SaveBool(handle, "m_bDetonateOnWorld", m_bDetonateOnWorld);
	SaveBool(handle, "m_bDetonateOnActor", m_bDetonateOnActor);
	SaveBool(handle, "m_bImpactEffect", m_bImpactEffect);
	SaveBool(handle, "m_bImpactGib", m_bImpactGib);
	SaveString(handle, "m_matDetonate", m_matDetonate);
	SaveFloat(handle, "m_flDecalSize", m_flDecalSize);
	SaveString(handle, "m_partSmokeFly", m_partSmokeFly);
	SaveString(handle, "m_partFXPath", m_partFXPath);
	SaveString(handle, "m_partModelDetonate", m_partModelDetonate);
	SaveString(handle, "m_partSmokeDetonate", m_partSmokeDetonate);
	SaveString(handle, "m_partSmokeBounce", m_partSmokeBounce); 
	SaveString(handle, "m_partSmokeFuse", m_partSmokeFuse);
	SaveString(handle, "m_defProjectileDebris", m_defProjectileDebris);
	SaveInt(handle, "m_iDebrisCount", m_iDebrisCount);
	SaveVector(handle, "m_vecLightColor", m_vecLightColor);
	SaveFloat(handle, "m_flLightRadius", m_flLightRadius);
	SaveFloat(handle, "m_flLightOffset", m_flLightOffset);
	SaveVector(handle, "m_vecExplodeLightColor", m_vecExplodeLightColor);
	SaveFloat(handle, "m_fExplodelLightRadius", m_fExplodelLightRadius);
	SaveFloat(handle, "m_fExplodelLightFadetime", m_fExplodelLightFadetime);
	SaveString(handle, "m_sndFly", m_sndFly);
	SaveString(handle, "m_sndExplode", m_sndExplode);
	SaveString(handle, "m_sndBounce", m_sndBounce);
	SaveBool(handle, "m_bIsBullet", m_bIsBullet);
	SaveBool(handle, "m_bStickToWorld", m_bStickToWorld);
	SaveBool(handle, "m_bStickToActor", m_bStickToActor);
	SaveVector(handle, "m_vecSpawnMins", m_vecSpawnMins);
	SaveVector(handle, "m_vecSpawnMaxs", m_vecSpawnMaxs);
	SaveBool(handle, "m_bThrustHoming", m_bThrustHoming);
	SaveEntity(handle, "m_thrustHandler", m_thrustHandler);
	SaveFloat(handle, "m_flSpawnFrame", m_flSpawnFrame);
	SaveBool(handle, "m_bInheritVelocity", m_bInheritVelocity);
	SaveBool(handle, "m_bThrown", m_bThrown);
}

void
ncProjectile::Restore(string keyName, string setValue)
{
	switch (keyName) {
	case "m_iProjectileAnimEnd":
		m_iProjectileAnimEnd = ReadInt(setValue);
		break;
	case "m_iProjectileAnimStart":
		m_iProjectileAnimStart = ReadInt(setValue);
		break;
	case "m_flProjectileFramerate":
		m_flProjectileFramerate = ReadFloat(setValue);
		break;
	case "m_flDmgMultiplier":
		m_flDmgMultiplier = ReadFloat(setValue);
		break;
	case "m_defDamage":
		m_defDamage = ReadString(setValue);
		break;
	case "m_defSplashDamage":
		m_defSplashDamage = ReadString(setValue);
		break;
	case "m_vecLaunchVelocity":
		m_vecLaunchVelocity = ReadVector(setValue);
		break;
	case "m_flThrust":
		m_flThrust = ReadFloat(setValue);
		break;
	case "m_flThrustStart":
		m_flThrustStart = ReadFloat(setValue);
		break;
	case "m_flThrustEnd":
		m_flThrustEnd = ReadFloat(setValue);
		break;
	case "m_flFrictionLinear":
		m_flFrictionLinear = ReadFloat(setValue);
		break;
	case "m_flBounce":
		m_flBounce = ReadFloat(setValue);
		break;
	case "m_flMass":
		m_flMass = ReadFloat(setValue);
		break;
	case "m_flGravity":
		m_flGravity = ReadFloat(setValue);
		break;
	case "m_flFuse":
		m_flFuse = ReadFloat(setValue);
		break;
	case "m_bDetonateOnFuse":
		m_bDetonateOnFuse = ReadBool(setValue);
		break;
	case "m_bDetonateOnDeath":
		m_bDetonateOnDeath = ReadBool(setValue);
		break;
	case "m_bDetonateOnWorld":
		m_bDetonateOnWorld = ReadBool(setValue);
		break;
	case "m_bDetonateOnActor":
		m_bDetonateOnActor = ReadBool(setValue);
		break;
	case "m_bImpactEffect":
		m_bImpactEffect = ReadBool(setValue);
		break;
	case "m_bImpactGib":
		m_bImpactGib = ReadBool(setValue);
		break;
	case "m_matDetonate":
		m_matDetonate = ReadString(setValue);
		break;
	case "m_flDecalSize":
		m_flDecalSize = ReadFloat(setValue);
		break;
	case "m_partSmokeFly":
		m_partSmokeFly = ReadString(setValue);
		break;
	case "m_partFXPath":
		m_partFXPath = ReadString(setValue);
		break;
	case "m_partModelDetonate":
		m_partModelDetonate = ReadString(setValue);
		break;
	case "m_partSmokeDetonate":
		m_partSmokeDetonate = ReadString(setValue);
		break;
	case "m_partSmokeBounce":
		m_partSmokeBounce = ReadString(setValue);
		break; 
	case "m_partSmokeFuse":
		m_partSmokeFuse = ReadString(setValue);
		break;
	case "m_defProjectileDebris":
		m_defProjectileDebris = ReadString(setValue);
		break;
	case "m_iDebrisCount":
		m_iDebrisCount = ReadInt(setValue);
		break;
	case "m_vecLightColor":
		m_vecLightColor = ReadVector(setValue);
		break;
	case "m_flLightRadius":
		m_flLightRadius = ReadFloat(setValue);
		break;
	case "m_flLightOffset":
		m_flLightOffset = ReadFloat(setValue);
		break;
	case "m_vecExplodeLightColor":
		m_vecExplodeLightColor = ReadVector(setValue);
		break;
	case "m_fExplodelLightRadius":
		m_fExplodelLightRadius = ReadFloat(setValue);
		break;
	case "m_fExplodelLightFadetime":
		m_fExplodelLightFadetime = ReadFloat(setValue);
		break;
	case "m_sndFly":
		m_sndFly = ReadString(setValue);
		break;
	case "m_sndExplode":
		m_sndExplode = ReadString(setValue);
		break;
	case "m_sndBounce":
		m_sndBounce = ReadString(setValue);
		break;
	case "m_bIsBullet":
		m_bIsBullet = ReadBool(setValue);
		break;
	case "m_bStickToWorld":
		m_bStickToWorld = ReadBool(setValue);
		break;
	case "m_bStickToActor":
		m_bStickToActor = ReadBool(setValue);
		break;
	case "m_vecSpawnMins":
		m_vecSpawnMins = ReadVector(setValue);
		break;
	case "m_vecSpawnMaxs":
		m_vecSpawnMaxs = ReadVector(setValue);
		break;
	case "m_bThrustHoming":
		m_bThrustHoming = ReadBool(setValue);
		break;
	case "m_thrustHandler":
		m_thrustHandler = (ncTimer)ReadEntity(setValue);
		break;
	case "m_flSpawnFrame":
		m_flSpawnFrame = ReadFloat(setValue);
		break;
	case "m_bInheritVelocity":
		m_bInheritVelocity = ReadBool(setValue);
		break;
	case "m_bThrown":
		m_bThrown = ReadBool(setValue);
		break;
	default:
		super::Restore(keyName, setValue);
		break;
	}
}

void
ncProjectile::Trigger(entity theActivator, triggermode_t theMode)
{
	_Explode(this);
}

void
ncProjectile::Spawned(void)
{
	super::Spawned();

	if (STRING_SET(m_outputOnDetonate)) {
		m_outputOnDetonate = CreateOutput(m_outputOnDetonate);
	}
		
	m_clashSize = GetDefFloat("clash_size");
	m_clashAbsorb = GetDefFloat("clash_absorb");
	m_damageVolumeInterval = max(0, GetDefFloat("damage_volume_interval"));
	m_actorHitRadius = max(0, GetDefFloat("actor_hit_radius"));
	SetMovetype(m_damageVolumeInterval > 0 ? MOVETYPE_FLY : MOVETYPE_FLYMISSILE);
	SetSolid(m_damageVolumeInterval > 0 ? SOLID_TRIGGER : SOLID_BBOX);
	SetSize(m_vecSpawnMins, m_vecSpawnMaxs);
	if (GetDefBool("unscaled_collision"))
		setsize(this, m_vecSpawnMins, m_vecSpawnMaxs);
}

void
ncProjectile::_WarpAttachThink(void)
{
	if (!owner || wasfreed(owner)) {
		Destroy();
		return;
	}
	if (owner.health <= 0) {
		Destroy();
		return;
	}
	if (!m_warpAttachedPlayer || wasfreed(m_warpAttachedPlayer)) {
		Destroy();
		return;
	}
	ncPlayer target = (ncPlayer)m_warpAttachedPlayer;
	if (target.health <= 0 || target.HasVFlags(VFL_FAKESPEC)) {
		Destroy();
		return;
	}
	makevectors(target.angles);
	SetOrigin(target.origin + v_forward * m_warpAttachOffset[0]
		+ v_right * m_warpAttachOffset[1] + v_up * m_warpAttachOffset[2]);
	ScheduleThink(_WarpAttachThink, 0.01f);
}

void
ncProjectile::Touch(entity eToucher)
{
	/* MOVE_MISSILE traces skip owner; LinkEdict overlap still Touch()es. */
	if (eToucher == owner) {
		return;
	}

	if (m_warpAttachedPlayer) return;

	/* Juliet's balls absorb smaller shots instead of trading one for one.
	 * The engine touches both sides, so a ball can still hear from a shot it
	 * has just destroyed. */
	if (m_clashSize >= 2 && eToucher != world && (wasfreed(eToucher) || eToucher.removed)) {
		return;
	}
	if (ClashWith(eToucher)) {
		return;
	}

	/* Damage volumes pass through actors. World/brush contact still ends them. */
	if (m_damageVolumeInterval > 0) {
		if (eToucher == world || eToucher.solid == SOLID_BSP) {
			m_vecImpactPos = trace_endpos;
			m_lastPlaneNormal = trace_plane_normal;
			if (m_bDetonateOnWorld) _Explode(eToucher);
		}
		return;
	}

	if (m_timeUntilNextDamage > time) {
		return;
	}

	m_timeUntilNextDamage = time + m_damageDelay;
	m_vecImpactPos = trace_endpos;
	m_lastPlaneNormal = trace_plane_normal;

	if (eToucher == world && m_bReflect) {
		vector currentAngle = GetAngles();
		currentAngle[0] *= -1;
		vector currentVelocity = anglesToForward(currentAngle);
		SetMovetype(MOVETYPE_FLYMISSILE);
		SetVelocity(reflect(currentVelocity, m_lastPlaneNormal) * m_vecLaunchVelocity[0]);
		SetAngles(vectoangles(GetVelocity()));
		SetOrigin(GetOrigin() + (anglesToForward(GetAngles() * 2.0f)));
		StartSoundDef(m_sndBounce, CHAN_BODY, true);
		return;
	}

	if (eToucher.takedamage != DAMAGE_NO) {
		m_hitLocation = m_vecImpactPos;
		m_eMultiTarget = (ncSurfacePropEntity)eToucher;
		m_iMultiValue = GetSubDefInt(m_defDamage, "damage") + m_reflectCount;
		_ApplyDamage();
	}

	/* Warpknife follows the struck player's local attachment point. It no
	 * longer collides or repeats impact damage once attached. */
	if (classname == "projectile_vagrant_warpknife" && eToucher.flags & FL_CLIENT
		&& eToucher.health > 0) {
		m_warpAttachedPlayer = eToucher;
		vector offset = origin - eToucher.origin;
		makevectors(eToucher.angles);
		m_warpAttachOffset = [offset * v_forward, offset * v_right, offset * v_up];
		SetVelocity(g_vec_null);
		SetMovetype(MOVETYPE_NONE);
		SetSolid(SOLID_NOT);
		ScheduleThink(_WarpAttachThink, 0.01f);
		return;
	}

	if (flags & FL_GODMODE) {
		return;
	}

	if (m_bDetonateOnWorld) {
		if (eToucher == world || eToucher.takedamage == DAMAGE_NO) {
			_Explode(eToucher);
			return;
		}
	}
	if (m_bDetonateOnActor) {
		if (eToucher.takedamage != DAMAGE_NO) {
			_Explode(eToucher);
			return;
		}
	}

	if (m_bStickToWorld && eToucher == world) {
		SetMovetype(MOVETYPE_NONE);
	} else if (m_bStickToActor && eToucher.takedamage != DAMAGE_NO) {
		SetMovetype(MOVETYPE_NONE);
	}

	if (m_partSmokeBounce)
		pointparticles(particleeffectnum(m_partSmokeBounce), origin, velocity, 1);

	StartSoundDef(m_sndBounce, CHAN_BODY, true);
}

void
ncProjectile::Pain(entity inflictor, entity attacker, int damage, vector dir, vector absImpactPos, int hitBody)
{
	/* do nothing. */
}

void
ncProjectile::Death(entity inflictor, entity attacker, int damage, vector dir, vector absImpactPos, int hitBody)
{
	if (m_bDetonateOnDeath) {
		_Explode(this);
		return;
	}

	/* whatever else comes otherwise? */
	Destroy();
}

void
ncProjectile::SetLightColor(vector newColor)
{
	m_vecLightColor = newColor;
}

void
ncProjectile::SetLightRadius(float newRadius)
{
	m_flLightRadius = newRadius;
}

void
ncProjectile::SetWeaponOwner(ncWeapon weaponOwner)
{
	m_weaponOwner = weaponOwner;
}

ncWeapon
ncProjectile::GetWeaponOwner(void)
{
	return (m_weaponOwner);
}

void
ncProjectile::EnableDetonateOnFuse(bool enabled)
{
	m_bDetonateOnFuse = enabled;
}

void
ncProjectile::EnableDetonateOnDeath(bool enabled)
{
	m_bDetonateOnDeath = enabled;
}

void
ncProjectile::EnableDetonateOnWorld(bool enabled)
{
	m_bDetonateOnWorld = enabled;
}

void
ncProjectile::EnableDetonateOnActor(bool enabled)
{
	m_bDetonateOnActor = enabled;
}

void
ncProjectile::EnableStickToWorld(bool enabled)
{
	m_bStickToWorld = enabled;
}

void
ncProjectile::EnableStickToActor(bool enabled)
{
	m_bStickToActor = enabled;
}

void
ncProjectile::EnableThrustHoming(bool enabled)
{
	m_bThrustHoming = enabled;
}

void
ncProjectile::EnableInheritVelocity(bool enabled)
{
	m_bInheritVelocity = enabled;
}

void
ncProjectile::SetImpact(void(entity a,entity b) func)
{
	m_pImpact = func;
	Spawned();
}

void
ncProjectile::_AnimateThink(void)
{
	SetFrame(frame + 1);

	if (frame > (float)m_iProjectileAnimEnd) {
		SetFrame(m_iProjectileAnimStart);
	}

	ScheduleThink(_AnimateThink, m_flProjectileFramerate);
}

void
ncProjectile::_AnimateThinkDead(void)
{
	SetFrame(frame + 1);

	if (frame > (float)m_iProjectileAnimEnd) {
		Destroy();
		return;
	}

	ScheduleThink(_AnimateThinkDead, m_flProjectileFramerate);
}

void
ncProjectile::Animate(int startframe, int endframe, float framerate)
{
	m_iProjectileAnimStart = startframe;
	m_iProjectileAnimEnd = endframe;
	m_flProjectileFramerate = framerate;
	SetFrame(startframe);
	ScheduleThink(_AnimateThink, m_flProjectileFramerate);
}

void
ncProjectile::AnimateOnce(int startframe, int endframe, float framerate)
{
	m_iProjectileAnimStart = startframe;
	m_iProjectileAnimEnd = endframe;
	m_flProjectileFramerate = framerate;
	SetFrame(startframe);
	ScheduleThink(_AnimateThinkDead, m_flProjectileFramerate);
}

void
ncProjectile::_FuseEnded(void)
{
	if (m_bDetonateOnFuse) {
		_Explode(this);
		return;
	}

	if (m_partSmokeFuse) {
		pointparticles(particleeffectnum(m_partSmokeFuse), origin, velocity, 1);
	}

	Destroy();
}

void
ncProjectile::HasExploded(void)
{

}

void
ncProjectile::_Explode(entity explodedOn)
{
	vector newAngles, aimFwd, aimRgt, aimUp;
	vector debrisPos;
	vector damagePos;
	vector detonatePos;
	vector debrisOffset = g_vec_null;
	vector detonateOffset = g_vec_null;
	vector damageOffset = g_vec_null;
	vector debrisAngle = GetAngles();

	if (length(m_lastPlaneNormal) == 0) {
		newAngles = vectorToAngles(GetVelocity());
	} else {
		newAngles = vectorToAngles(m_lastPlaneNormal);
	}

	aimFwd = anglesToForward(newAngles);
	aimRgt = anglesToRight(newAngles);
	aimUp = anglesToUp(newAngles);

	debrisOffset = (aimFwd * m_vecDebrisOffset[0]);
	debrisOffset += (aimRgt * m_vecDebrisOffset[1]);
	debrisOffset += (aimUp * m_vecDebrisOffset[2]);

	detonateOffset = (aimFwd * m_vecDetonateOffset[0]);
	detonateOffset += (aimRgt * m_vecDetonateOffset[1]);
	detonateOffset += (aimUp * m_vecDetonateOffset[2]);

	damageOffset = (aimFwd * m_vecDamageOffset[0]);
	damageOffset += (aimRgt * m_vecDamageOffset[1]);
	damageOffset += (aimUp * m_vecDamageOffset[2]);

	debrisPos = m_vecImpactPos + debrisOffset;
	detonatePos = m_vecImpactPos + detonateOffset;
	damagePos = m_vecImpactPos + damageOffset;

	traceline(origin, debrisPos, MOVE_NORMAL, this);
	debrisPos = trace_endpos;
	traceline(origin, detonatePos, MOVE_NORMAL, this);
	detonatePos = trace_endpos;
	traceline(origin, damagePos, MOVE_NORMAL, this);
	damagePos = trace_endpos;

	{
		vector oldOrigin = GetOrigin();
		SetOrigin(detonatePos);
		UseOutput(this, m_outputOnDetonate);
		SetOrigin(oldOrigin);
	}

	if (m_fExplodelLightRadius > 0.0f) {
		te_customflash(detonatePos, m_fExplodelLightRadius, m_fExplodelLightFadetime, m_vecExplodeLightColor);
	}

	if (STRING_SET(m_matDetonate)) {
		DecalGroups_Place(m_matDetonate, m_vecImpactPos);
	}

	if (STRING_SET(m_partModelDetonate)) {
		pointparticles(particleeffectnum(m_partModelDetonate), detonatePos, m_lastPlaneNormal, 1);
	}

	if (STRING_SET(m_defSplashDamage)) {
		float flDamage = GetSubDefFloat(m_defSplashDamage, "damage");
		float flMinDamage = GetSubDefFloat(m_defSplashDamage, "damage_min");
		float flRadius = GetSubDefFloat(m_defSplashDamage, "radius");
		float flPushForce = 0.0f;

		if (m_flDmgMultiplier >= 0.0) {
			flDamage *= m_flDmgMultiplier;
		}

		combat.RadiusDamage(damagePos, flRadius, (int)flMinDamage, (int)flDamage, owner, m_defSplashDamage);
	}

	/* another def that'll be spawned when this one detonates */
	if (STRING_SET(m_defProjectileDebris) && !explodedOn && explodedOn != this) {
		float movementAmount = 360.0f / (float)m_iDebrisCount;

		for (int i = 0; i < m_iDebrisCount; i++) {
			ncProjectile_SpawnDefAtPosition(m_defProjectileDebris, (ncActor)owner, debrisPos, debrisAngle);
			debrisAngle[1] += movementAmount;
		}
	}

	if (STRING_SET(m_defPlaneImpact)) {
		vector portalAngle;
		vector coPlanar;
		makevectors(GetAngles());
		coPlanar = v_forward -(v_forward * m_lastPlaneNormal) * m_lastPlaneNormal;

		/* quick fix */
		if (m_lastPlaneNormal[2] == 0) {
			coPlanar = '0 0 1';
		}

		portalAngle = vectoangles(m_lastPlaneNormal, coPlanar);
#if 0
		prop_portal_spawn(trace_endpos, portalAngle, owner, m_defPlaneImpact == "portal_red" ? true : false);
#else
		ncEntity rocket = EntityDef_NewClassname(m_defPlaneImpact);
		rocket.SetOrigin(trace_endpos);
		rocket.SetAngles(portalAngle);
		rocket.owner = this;
		PP_Inherit(rocket, this);
		rocket.Spawn();
#endif
	}

	HasExploded();
	/* Physics projectiles: prefer actor hit sound when detonating on a
	 * damageable target; otherwise use the generic explode/world sound. */
	if (explodedOn && explodedOn != this && explodedOn != world
		&& explodedOn.takedamage != DAMAGE_NO && STRING_SET(m_sndHitActor)) {
		StartSoundDef(m_sndHitActor, CHAN_VOICE, true);
	} else {
		StartSoundDef(m_sndExplode, CHAN_VOICE, true);
	}
	Destroy();
}

void
ncProjectile::_LaunchHitscan(vector startPos, vector launchDir, float dmgMultiplier)
{
	vector vecDir;

	m_eMultiTarget = __NULL__;
	m_iMultiValue = 0;

	while (m_iShots > 0) {
		vecDir = anglesToForward(launchDir);
		vecDir += random(-1,1) * m_vecSpread[0] * anglesToRight(launchDir);
		vecDir += random(-1,1) * m_vecSpread[1] * anglesToUp(launchDir);
		_FireSingle(startPos, vecDir, m_flDamage, m_flRange);
		m_iShots--;
	}

	if (m_eMultiTarget) {
		angles = launchDir;
		_ApplyDamage();
	}
	Destroy();
}

var float autocvar_projectile_pushForceMultiplier = 1.0f;

/* completely made up, winged variable to feel 'close' to HL2 type interaction */
#define PROJECTILE_BASE_PUSH_MULTIPLIER 25.0f

void
ncProjectile::_ApplyDamage(void)
{
	ncSurfacePropEntity targetEnt = (ncSurfacePropEntity)m_eMultiTarget;

	/* may not be defined yet */
	if (m_eMultiTarget == __NULL__) {
		return;
	}

	/* the location _could_ be more accurate... */
	if (targetEnt.HasSurfaceData()) {
		SurfData_ImpactOfType(targetEnt.m_surfdataID, m_hitLocation, m_lastPlaneNormal);
	}

	trace_surface_id = m_iMultiBody;
	ncDict damageDecl; 

	if (STRING_SET(m_defDamage)) {
		int declID = EntityDef_IDFromName(m_defDamage);
		damageDecl = ncDict::InitWithSpawnData(EntityDef_GetSpawnData(declID));
		EntLog("damage from dict: %S", m_defDamage);
	} else {
		damageDecl = spawn(ncDict);
		EntLog("damage dict created internally");
	}

	string weaponName = GetWeaponOwner().classname;

	damageDecl.AddKey("hitbody", itos(trace_surface_id));
	damageDecl.AddKey("damage", itos(m_iMultiValue));
	/* Direct shots can perfect-parry; splash uses a separate damage dictionary.
	 * Physical bullets opt in without changing their movement to hitscan. */
	if (GetDefBool("is_bullet") || GetDefBool("guardParry")) {
		damageDecl.AddKey("guardParry", "1");
	} else {
		damageDecl.AddKey("guardParry", "0");
	}

	if (STRING_SET(weaponName)) {
		damageDecl.AddKey("weapon", GetWeaponOwner().classname);
	}

	string pushString = damageDecl.GetString("push");
	float pushForce = 0.0f;

	if (STRING_SET(pushString)) {
		pushForce = stof(pushString);
	} else {
		pushForce = ((float)m_iMultiValue * PROJECTILE_BASE_PUSH_MULTIPLIER) * autocvar_projectile_pushForceMultiplier;
	}

	damageDecl.AddKey("push", ftos(pushForce));
	damageDecl.AddKey("location", vtos(m_hitLocation));
	vector dmgDir = anglesToForward(angles);
	float dmgMultiplier = m_flDmgMultiplier;

	/* bullet limb hits (LimbHits.qc): 1 damage plus a debuff. Bullets are
	 * is_bullet projectiles or ones that set "limbHits" "1"; "limbHits" "0"
	 * opts a bullet out. */
	string limbKey = GetDefString("limbHits");
	bool limbBullet = STRING_SET(limbKey) ? stof(limbKey) != 0 : GetDefBool("is_bullet");
	if (limbBullet && m_eMultiTarget.takedamage != DAMAGE_NO) {
		vector rayDir = (vlen(velocity) > 1.0f) ? velocity
			: (m_hitLocation - (owner.origin + owner.view_ofs));
		if (Limb_ApplyBulletHit(m_eMultiTarget, m_hitLocation, rayDir)) {
			damageDecl.AddKey("damage", itos(1i + m_reflectCount));
			dmgMultiplier = 1.0f;
		}
	}

	m_eMultiTarget.Damage(this, owner, damageDecl, dmgMultiplier, vectorNormalize(angles), m_hitLocation);
	remove(damageDecl);

	m_eMultiTarget = __NULL__;
	m_iMultiValue = 0;
	m_iMultiBody = 0;
}

void
ncProjectile::_FireSingle(vector vecPos, vector vecAngles, float flDamage, float flRange)
{
	vector range;
	bool skipFX = m_noFX;
	ncSurfacePropEntity impactTarget;

	if (flRange <= 0) {
		return;
	}

	if (flDamage < 1) {
		return;
	}

	#warning TODO: add bubble trail when underwater

	range = (vecAngles * m_flRange);
	float savedDimensionSolid = owner.dimension_solid;
	float savedDimensionHit = owner.dimension_hit;
	if (!owner.pp_generation) {
		owner.dimension_solid = 255;
		owner.dimension_hit = 255;
	}

	/* make sure we can gib corpses */
	int oldhitcontents = owner.hitcontentsmaski;
	owner.hitcontentsmaski = CONTENTBITS_POINTSOLID | CONTENTBIT_CORPSE | CONTENTBIT_WATER | CONTENTBIT_SLIME | CONTENTBIT_LAVA | CONTENTBIT_PROJECTILE;
	traceline(vecPos, vecPos + range, MOVE_LAGGED | MOVE_HITMODEL, owner);
	impactTarget = (ncSurfacePropEntity)trace_ent;
	owner.hitcontentsmaski = oldhitcontents;
	m_lastPlaneNormal = trace_plane_normal;
	m_hitLocation = trace_endpos;
	flRange -= distance(vecPos, m_hitLocation);

	owner.dimension_solid = owner.pp_generation ? savedDimensionSolid : 254;
	owner.dimension_hit = owner.pp_generation ? savedDimensionHit : 254;

	m_iMultiBody |= trace_surface_id;

	if (STRING_SET(m_partFXPath)) {
		trailparticles(particleeffectnum(m_partFXPath), world, vecPos, trace_endpos);
	}

	if (trace_fraction >= 1.0f) {
		return;
	}

	/* a charge shot in the way takes the bullet */
	if (Projectile_ClashSize(impactTarget) > 0) {
		((ncProjectile)impactTarget).ClashHitscan(this);
		return;
	}

	/* water impact */
	if (trace_endcontentsi & CONTENTBIT_WATER) {
		SurfData_ImpactOfNamedType("water", m_hitLocation, m_lastPlaneNormal);
		_FireSingle(m_hitLocation + ((vecAngles) * 2), vecAngles, flDamage / 2, flRange);
		skipFX = true;
	} else if (trace_endcontentsi & CONTENTBIT_SLIME) {
		SurfData_ImpactOfNamedType("slime", m_hitLocation, m_lastPlaneNormal);
		_FireSingle(m_hitLocation + ((vecAngles) * 2), vecAngles, flDamage / 2, flRange);
		skipFX = true;
	} else if (trace_endcontentsi & CONTENTBIT_LAVA) {
		SurfData_ImpactOfNamedType("lava", m_hitLocation, m_lastPlaneNormal);
		_FireSingle(m_hitLocation + ((vecAngles) * 2), vecAngles, flDamage / 2, flRange);
		skipFX = true;
	}

	if (impactTarget.IsVulnerable()) {
		//SoundDef_Play(impactTarget, CHAN_BODY, "damage_bullet.hit");

		if (STRING_SET(m_sndHitActor)) {
		//	SoundDef_PlayAt(m_hitLocation, m_sndHitActor);
			SoundDef_Play(impactTarget, CHAN_BODY, m_sndHitActor);
		}

		/* only headshots count in HL */
		if (trace_surface_id == BODY_HEAD) {
			flDamage *= 3;
		}
	}

#ifdef WASTES
	TWPlayer pl1 = (TWPlayer)owner;
	if (pl1.m_iWillpowerValue > 0) {
		FX_Crit(m_hitLocation, vectoangles(m_hitLocation - pl1.origin), 0);
	}
#endif

	/* impact per bullet */
	if (m_bDetonateOnWorld == true && impactTarget.iBleeds == 0 && skipFX == false) {
		StartSoundDef(m_sndExplode, CHAN_VOICE, true);
	
		if (STRING_SET(m_strDecalGroup))
			DecalGroups_Place(m_strDecalGroup, m_hitLocation + (vecAngles * -2));

		SurfData_Impact(impactTarget, m_hitLocation, m_lastPlaneNormal);

		if (STRING_SET(m_sndHitWorld)) {
			//SoundDef_PlayAt(m_hitLocation, m_sndHitWorld);
			StartSoundDef(m_sndHitWorld, CHAN_BODY, true);
		}
	}

	if (STRING_SET(m_matDetonate)) {
		DecalGroups_Place(m_matDetonate, m_hitLocation + (vecAngles * -2));
	}

	if (m_fExplodelLightRadius > 0.0f) {
		te_customflash(m_hitLocation + (vecAngles * -2), m_fExplodelLightRadius, m_fExplodelLightFadetime, m_vecExplodeLightColor);
	}

	if (STRING_SET(m_partModelDetonate)) {
		pointparticles(particleeffectnum(m_partModelDetonate), m_hitLocation + (vecAngles * -2), m_lastPlaneNormal, 1);
	}

	/* combine them into one single Damage_Apply call later */
	if (impactTarget.IsVulnerable()) {
		if (impactTarget != m_eMultiTarget) {
			angles = vecAngles;
			_ApplyDamage();
			m_eMultiTarget = impactTarget;
			m_iMultiValue = flDamage;
		} else {
			m_iMultiValue += flDamage;
		}
	}
}

void
ncProjectile::_ThrustThink(void)
{
	vector currentVelocity;
	float currentSpeed;
	float newSpeed;
	vector newVelocity;

	/* the entity may have been invalidated */
	if (wasfreed(this) || !owner) {
		return;
	}

	currentVelocity = GetVelocity();
	currentSpeed = vlen(currentVelocity);
	newSpeed = (currentSpeed + (m_flThrust * frametime));

	/* homing mode */
	if (m_bThrustHoming) {
		vector ownerPos;
		vector endPos;
		ncSurfacePropEntity projectileOwner = (ncSurfacePropEntity)GetOwner();
		ownerPos = projectileOwner.GetEyePos();
		makevectors(projectileOwner.GetViewAngle());
		endPos = ownerPos + (v_forward * 4096.0f);
		traceline(ownerPos, endPos, MOVE_NORMAL, projectileOwner);
		SetAngles(vectoangles(trace_endpos - GetOrigin()));
	} else if (m_bTrackEnemy) {

		if (m_trackDelayTime > time) {
			ncMonster monOwner = (ncMonster)owner;
			vector angleToTarget = vectoangles(monOwner.m_eEnemy.origin - GetOrigin());
			angleToTarget[0] += random(-m_trackJitter[0],m_trackJitter[0]);
			angleToTarget[1] += random(-m_trackJitter[1],m_trackJitter[1]);
			angleToTarget[2] += random(-m_trackJitter[2],m_trackJitter[2]);
			SetAngles(angleToTarget);
		}

		m_trackDelayTime = time + m_trackDelay;
	}

	makevectors(GetAngles());
	newVelocity = v_forward * (newSpeed);

	/* prevent thrusting early */
	if ((m_flThrustStart > 0) && GetSpawnAge() < m_flThrustStart) {
		return;
	}

	/* stop thrusting when we reach the end time */
	if ((m_flThrustEnd > 0) && (GetSpawnAge() > m_flThrustEnd)) {
		m_thrustHandler.Destroy(); /* invalidate */
		m_thrustHandler = 0;
		return;
	}

	SetVelocity(newVelocity);
}

bool
ncProjectile::DamageVolumeContains(entity target)
{
	if (!owner || wasfreed(owner) || removed || m_damageVolumeInterval <= 0) return false;
	if (target == owner || target == this || target.takedamage == DAMAGE_NO || target.health <= 0) return false;
	if (!PP_Compatible(target, this)) return false;
	if (m_actorHitRadius > 0) return _ActorZoneTouches(origin, target);
	vector volumeMin = origin + mins;
	vector volumeMax = origin + maxs;
	vector targetMin = target.origin + target.mins;
	vector targetMax = target.origin + target.maxs;
	if (targetMin[0] > volumeMax[0] || targetMax[0] < volumeMin[0]
	    || targetMin[1] > volumeMax[1] || targetMax[1] < volumeMin[1]
	    || targetMin[2] > volumeMax[2] || targetMax[2] < volumeMin[2]) return false;
	vector contact = [bound(targetMin[0], origin[0], targetMax[0]),
	    bound(targetMin[1], origin[1], targetMax[1]),
	    bound(targetMin[2], origin[2], targetMax[2])];
	traceline(origin, contact, MOVE_NOMONSTERS, this);
	return !trace_startsolid && (trace_fraction == 1 || trace_ent == target);
}

/* Is any part of the target's hull within actor_hit_radius of `center`, with
 * no wall between? Leaves the nearest point in m_actorZoneContact. */
bool
ncProjectile::_ActorZoneTouches(vector center, entity target)
{
	vector targetMin = target.origin + target.mins;
	vector targetMax = target.origin + target.maxs;
	m_actorZoneContact = [bound(targetMin[0], center[0], targetMax[0]),
	    bound(targetMin[1], center[1], targetMax[1]),
	    bound(targetMin[2], center[2], targetMax[2])];
	if (vlen(m_actorZoneContact - center) > m_actorHitRadius) return false;
	traceline(center, m_actorZoneContact, MOVE_NOMONSTERS, this);
	return !trace_startsolid && (trace_fraction == 1 || trace_ent == target);
}

/* Impact shots: sweep the zone along this frame's path and hit whoever it
 * reaches first, through the same Touch as the collision box. */
void
ncProjectile::_ActorZoneThink(void)
{
	if (!owner || wasfreed(owner) || removed || solid != SOLID_BBOX) return;

	vector from = m_actorZoneFrom;
	vector path = origin - from;
	float steps = max(1, ceil(vlen(path) / (m_actorHitRadius * 0.25)));
	m_actorZoneFrom = origin;

	for (float i = 1; i <= steps; i++) {
		vector center = from + path * (i / steps);
		entity nearest = __NULL__;
		vector contact = g_vec_null;
		for (entity target = world; (target = nextent(target));) {
			if (!(target.flags & (FL_CLIENT | FL_MONSTER)) || target == owner
			    || target.solid == SOLID_NOT || target.takedamage == DAMAGE_NO
			    || target.health <= 0 || !PP_Compatible(target, this)) continue;
			if (!_ActorZoneTouches(center, target)) continue;
			if (nearest && vlen(m_actorZoneContact - center) >= vlen(contact - center)) continue;
			nearest = target;
			contact = m_actorZoneContact;
		}
		if (!nearest) continue;
		trace_endpos = contact;
		trace_plane_normal = normalize(velocity) * -1;
		trace_ent = nearest;
		Touch(nearest);
		return;
	}
}

/* Poll overlap independently of Touch: stationary players must take ticks,
 * and touching several players in a frame must not share one cooldown. */
void
ncProjectile::_VolumeDamageThink(void)
{
	if (!owner || wasfreed(owner) || m_damageVolumeInterval <= 0) return;
	_VolumeClash();
	if (wasfreed(this) || removed) return;
	for (entity target = world; (target = nextent(target));) {
		if (!DamageVolumeContains(target)) continue;
		int slot = -1;
		int freeSlot = -1;
		for (int i = 0; i < 64; i++) {
			if (m_damageVolumeTargets[i] == target) { slot = i; break; }
			if (freeSlot < 0 && (!m_damageVolumeTargets[i] || m_damageVolumeNextHit[i] <= time)) freeSlot = i;
		}
		if (slot >= 0) {
			if (m_damageVolumeNextHit[slot] > time) continue;
		}
		if (slot < 0) slot = freeSlot;
		if (slot < 0) continue;
		m_damageVolumeTargets[slot] = target;
		m_damageVolumeNextHit[slot] = time + m_damageVolumeInterval;
		m_hitLocation = target.origin;
		m_eMultiTarget = (ncSurfacePropEntity)target;
		m_iMultiValue = GetSubDefInt(m_defDamage, "damage") + m_reflectCount;
		_ApplyDamage();
	}
}

/* Timer owns no external resources. Unlink it without a nested virtual
 * destructor, which changes the QC class receiver during orb destruction. */
static void Projectile_DestroyVolumeTimer(ncTimer timer)
{
	timer.nextthink = 0;
	timer.think = __NULL__;
	timer.removed = true;
	remove(timer);
}

void
ncProjectile::OnRemoveEntity(void)
{
	/* A looping snd_fly keeps playing on the freed entity number unless
	 * we cut its channel here (impact, fuse, parry, any Destroy path). */
	if (STRING_SET(m_sndFly)) {
		SoundDef_Stop(this, CHAN_BODY);
	}
	if (m_damageVolumeTimer) {
		Projectile_DestroyVolumeTimer(m_damageVolumeTimer);
		m_damageVolumeTimer = __NULL__;
	}
	if (m_actorZoneTimer) {
		Projectile_DestroyVolumeTimer(m_actorZoneTimer);
		m_actorZoneTimer = __NULL__;
	}
	if (m_thrustHandler) {
		m_thrustHandler.Destroy(); /* invalidate */
		m_thrustHandler = 0;
	}
	if (m_reflectTimer) {
		Projectile_DestroyVolumeTimer(m_reflectTimer);
		m_reflectTimer = __NULL__;
	}
}

void
ncProjectile::UpdateRotatedCollisionBounds(void)
{
	if (!GetDefBool("rotate_collision_bounds")) return;
	vector savedForward = v_forward, savedRight = v_right, savedUp = v_up;
	makevectors(angles);
	vector localMin = m_vecSpawnMins * scale;
	vector localMax = m_vecSpawnMaxs * scale;
	vector worldMin = [999999,999999,999999];
	vector worldMax = [-999999,-999999,-999999];
	for (int i = 0; i < 8; i++) {
		/* Model +Y is left; makevectors returns right. */
		vector corner = v_forward * ((i & 1) ? localMax[0] : localMin[0])
			- v_right * ((i & 2) ? localMax[1] : localMin[1])
			+ v_up * ((i & 4) ? localMax[2] : localMin[2]);
		for (int axis = 0; axis < 3; axis++) {
			worldMin[axis] = min(worldMin[axis], corner[axis]);
			worldMax[axis] = max(worldMax[axis], corner[axis]);
		}
	}
	setsize(this, worldMin, worldMax);
	v_forward = savedForward; v_right = savedRight; v_up = savedUp;
}

void
ncProjectile::Launch(vector startPos, vector launchDir, float fuseOffset, float powerMultiplier, float dmgMultiplier)
{
	vector moveVel = g_vec_null;
	vector projPos = g_vec_null;
	SetAngles(launchDir);
	SetSize(m_vecSpawnMins, m_vecSpawnMaxs);
	if (GetDefBool("unscaled_collision"))
		setsize(this, m_vecSpawnMins, m_vecSpawnMaxs);

	UpdateRotatedCollisionBounds();

	/* Opt-in FreeHL-style eye-relative muzzle, converging on the sight trace.
	 * Compute the socket in the original aim basis before turning the projectile. */
	if (GetDefBool("aim_from_muzzle")) {
		vector eyePos = startPos;
		vector aimForward = anglesToForward(launchDir);
		vector muzzlePos = eyePos + aimForward * m_vecSpawnOrigin[0]
		    + anglesToRight(launchDir) * m_vecSpawnOrigin[1]
		    + anglesToUp(launchDir) * m_vecSpawnOrigin[2];
		traceline(eyePos, eyePos + aimForward * 8192, MOVE_NORMAL, owner);
		vector aimTarget = trace_endpos;
		/* A target behind the socket must not send a shot back into its owner. */
		if ((aimTarget - muzzlePos) * aimForward > 1) {
			launchDir = vectoangles(aimTarget - muzzlePos);
			SetAngles(launchDir);
			UpdateRotatedCollisionBounds();
		}
		tracebox(eyePos, mins, maxs, muzzlePos, MOVE_NORMAL, owner);
		startPos = trace_startsolid ? eyePos : trace_endpos;
		/* Re-converge after cover has shortened the eye-to-muzzle sweep. */
		if ((aimTarget - startPos) * aimForward > 1) {
			launchDir = vectoangles(aimTarget - startPos);
			SetAngles(launchDir);
			UpdateRotatedCollisionBounds();
		}
	}

	if (dmgMultiplier <= 0.0) {
		dmgMultiplier = 1.0f;
	}

	if (powerMultiplier <= 0.0) {
		powerMultiplier = 1.0f;
	}

	m_flDmgMultiplier = dmgMultiplier;

	/* convert absolute vel from def into relative */
	moveVel = (m_vecLaunchVelocity[0] * powerMultiplier) * anglesToForward(launchDir);
	moveVel += (m_vecLaunchVelocity[1] * powerMultiplier) * anglesToRight(launchDir);
	moveVel += (m_vecLaunchVelocity[2] * powerMultiplier) * anglesToUp(launchDir);

	projPos = startPos;
	if (!GetDefBool("aim_from_muzzle")) {
	projPos += anglesToForward(launchDir) * m_vecSpawnOrigin[0];
	projPos += anglesToRight(launchDir) * m_vecSpawnOrigin[1];
	projPos += anglesToUp(launchDir) * m_vecSpawnOrigin[2];
	}

	/* prevent from spawning in-walls */
	traceline(startPos, projPos, MOVE_NORMAL, owner);
	startPos = trace_endpos;
	SetOrigin(startPos);

	if (m_bIsBullet) {
		m_flDamage = GetSubDefFloat(m_defDamage, "damage");
		_LaunchHitscan(startPos, launchDir, dmgMultiplier);
		return;
	}

	if (m_bInheritVelocity == true) {
		moveVel += owner.velocity;
	}

	if (m_bThrown) {
		vector throwDirection;
		float throwingStrength;

		throwDirection = launchDir;
		throwDirection[0] = -10.0f; /* always aim a bit up */

		/* diminish when aiming up */
		if (launchDir[0] < 0) {
			throwDirection[0] += (launchDir[0] * 0.9f);
		} else { /* increase when aiming down */
			throwDirection[0] += (launchDir[0] * 1.1f);
		}

		throwingStrength = bound(0, (90 - throwDirection[0]) * 5.0f, 1000);
		moveVel = (v_forward * throwingStrength) + owner.velocity;
	}

	/* fire slower underwater */
	if (pointcontents(startPos) == CONTENT_WATER) {
		SetVelocity(moveVel / 10);
	} else {
		SetVelocity(moveVel);
	}

	m_flightVelocity = velocity;
	SetAngularVelocity(avelocity);
	SetHealth(health);
	SetSolid(SOLID_BBOX);
	//SetRenderMode(RM_ADDITIVE);

	if (m_flBounce > 0) {
		SetMovetype(MOVETYPE_BOUNCE);
	} else {
		SetMovetype(MOVETYPE_FLYMISSILE);
	}

	if (m_damageVolumeInterval > 0) {
		/* FLY + TRIGGER clips against brushes, never against player bodies. */
		SetMovetype(MOVETYPE_FLY);
		SetSolid(SOLID_TRIGGER);
		if (m_damageVolumeTimer) Projectile_DestroyVolumeTimer(m_damageVolumeTimer);
		m_damageVolumeTimer = ncTimer::TemporaryTimer(this, _VolumeDamageThink, 0.025f, true);
	} else if (m_actorHitRadius > 0) {
		m_actorZoneFrom = startPos;
		if (m_actorZoneTimer) Projectile_DestroyVolumeTimer(m_actorZoneTimer);
		m_actorZoneTimer = ncTimer::TemporaryTimer(this, _ActorZoneThink, 0.0f, true);
	}

	if (STRING_SET(m_partSmokeFly)) {
		traileffectnum = particleeffectnum(m_partSmokeFly);
	}

	if (STRING_SET(m_partFXPath)) {
		pointparticles(particleeffectnum(m_partFXPath), startPos, anglesToForward(angles), 1);
	}

	if (GetHealth() > 0) {
		MakeVulnerable();
	} else {
		MakeInvulnerable();
	}

	if (m_flFuse > 0.0f) {
		/* quit early */
		if ((m_flFuse - fuseOffset)<= 0.0f) {
			m_vecImpactPos = startPos;
			_Explode(owner);
			return;
		}

		ScheduleThink(_FuseEnded, m_flFuse - fuseOffset);
	}

	if (m_flThrust != 0 || m_bTrackEnemy == true) {
		if (!m_thrustHandler) {
			m_thrustHandler = ncTimer::TemporaryTimer(this, _ThrustThink, 0.0, true);
		}
	}

	string startFrame = GetSpawnString("animStartFrame");

	if (STRING_SET(startFrame)) {
		int iStartFrame = stoi(startFrame);
		int iEndFrame = GetSpawnInt("animEndFrame");
		float flFrameRate = (1 / GetSpawnFloat("animFrameRate"));
		bool animEndRemoves = GetSpawnInt("animEndRemoves");

		SetFrame((float)iStartFrame);
		
		if (animEndRemoves) {
			AnimateOnce(iStartFrame, iEndFrame, flFrameRate);
		} else {
			Animate(iStartFrame, iEndFrame, flFrameRate);
		}
	} else {
		SetFrame(m_flSpawnFrame);
	}

	/* Opt-in cosmetic scaling: ncEntity::SetScale also scales collision. */
	if (GetDefBool("unscaled_collision")) {
		scale = GetSpawnFloat("modelscale");
		setsize(this, m_vecSpawnMins, m_vecSpawnMaxs);
	} else {
		SetScale(GetSpawnFloat("modelscale"));
	}
	UpdateRotatedCollisionBounds();
	SetGravity(m_flGravity);
	StartSoundDef(m_sndFly, CHAN_BODY, true);
	SendFlags = (-1);
	//SendEntity = 0; /* HACK: remove this once Spike fixes CSQC-set traileffectnum etc. */
}

void
ncProjectile::Input(entity eAct, string strInput, string strData)
{
	switch (strInput) {
	case "Animate":
		tokenize_console(strData);
		int startFrame = stoi(argv(0));
		int endFrame = stoi(argv(1));
		float frameRate = stoi(argv(2));
		Animate(startFrame, endFrame, frameRate);
		break;
	case "AnimateOnce":
		tokenize_console(strData);
		int startFrame2 = stoi(argv(0));
		int endFrame2 = stoi(argv(1));
		float frameRate2 = stoi(argv(2));
		AnimateOnce(startFrame2, endFrame2, frameRate2);
		break;
	default:
		super::Input(eAct, strInput, strData);
	}
}

void
ncProjectile::EvaluateEntity(void)
{
	EVALUATE_VECTOR(origin, 0, PROJ_CHANGED_ORIGIN_X)
	EVALUATE_VECTOR(origin, 1, PROJ_CHANGED_ORIGIN_Y)
	EVALUATE_VECTOR(origin, 2, PROJ_CHANGED_ORIGIN_Z)
	EVALUATE_VECTOR(angles, 0, PROJ_CHANGED_ANGLES_X)
	EVALUATE_VECTOR(angles, 1, PROJ_CHANGED_ANGLES_Y)
	EVALUATE_VECTOR(angles, 2, PROJ_CHANGED_ANGLES_Z)
	EVALUATE_FIELD(modelindex, PROJ_CHANGED_MODELINDEX)
	EVALUATE_FIELD(frame, PROJ_CHANGED_MODELINDEX)
	EVALUATE_FIELD(traileffectnum, PROJ_CHANGED_MODELINDEX)
	EVALUATE_FIELD(m_renderMode, PROJ_CHANGED_RENDERMODE)
	EVALUATE_FIELD(m_renderFX, PROJ_CHANGED_RENDERMODE)
	EVALUATE_FIELD(scale, PROJ_CHANGED_RENDERMODE)
	EVALUATE_FIELD(effects, PROJ_CHANGED_RENDERMODE)
	EVALUATE_VECTOR(m_renderColor, 0, PROJ_CHANGED_RENDERCOLOR)
	EVALUATE_VECTOR(m_renderColor, 1, PROJ_CHANGED_RENDERCOLOR)
	EVALUATE_VECTOR(m_renderColor, 2, PROJ_CHANGED_RENDERCOLOR)
	EVALUATE_FIELD(m_renderAmount, PROJ_CHANGED_RENDERAMT)
	EVALUATE_VECTOR(m_vecLightColor, 0, PROJ_CHANGED_RENDERCOLOR)
	EVALUATE_VECTOR(m_vecLightColor, 1, PROJ_CHANGED_RENDERCOLOR)
	EVALUATE_VECTOR(m_vecLightColor, 2, PROJ_CHANGED_RENDERCOLOR)
	EVALUATE_FIELD(m_flLightRadius, PROJ_CHANGED_RENDERAMT)
	EVALUATE_FIELD(entityDefID, PROJ_CHANGED_ENTITYDEF)
	EVALUATE_VECTOR(mins, 0, PROJ_CHANGED_MODELINDEX)
	EVALUATE_VECTOR(mins, 1, PROJ_CHANGED_MODELINDEX)
	EVALUATE_VECTOR(mins, 2, PROJ_CHANGED_MODELINDEX)
	EVALUATE_VECTOR(maxs, 0, PROJ_CHANGED_MODELINDEX)
	EVALUATE_VECTOR(maxs, 1, PROJ_CHANGED_MODELINDEX)
	EVALUATE_VECTOR(maxs, 2, PROJ_CHANGED_MODELINDEX)
}

/* Make sure StartFrame calls this */
float
ncProjectile::SendEntity(entity ePEnt, float flChanged)
{
	if (m_bIsBullet == true) {
		return (false);
	}

	if (clienttype(ePEnt) != CLIENTTYPE_REAL) {
		return (false);
	}

	WriteByte(MSG_ENTITY, ENT_ENTITYPROJECTILE);

	/* broadcast how much data is expected to be read */
	WriteFloat(MSG_ENTITY, flChanged);

	SENDENTITY_COORD(origin[0], PROJ_CHANGED_ORIGIN_X)
	SENDENTITY_COORD(origin[1], PROJ_CHANGED_ORIGIN_Y)
	SENDENTITY_COORD(origin[2], PROJ_CHANGED_ORIGIN_Z)
	SENDENTITY_ANGLE(angles[0], PROJ_CHANGED_ANGLES_X)
	SENDENTITY_ANGLE(angles[1], PROJ_CHANGED_ANGLES_Y)
	SENDENTITY_ANGLE(angles[2], PROJ_CHANGED_ANGLES_Z)
	SENDENTITY_SHORT(modelindex, PROJ_CHANGED_MODELINDEX)
	SENDENTITY_BYTE(frame, PROJ_CHANGED_MODELINDEX)
	SENDENTITY_FLOAT(traileffectnum, PROJ_CHANGED_MODELINDEX)
	SENDENTITY_BYTE(m_renderMode, PROJ_CHANGED_RENDERMODE)
	SENDENTITY_BYTE(m_renderFX, PROJ_CHANGED_RENDERMODE)
	SENDENTITY_FLOAT(scale, PROJ_CHANGED_RENDERMODE)
	SENDENTITY_FLOAT(effects, PROJ_CHANGED_RENDERMODE)
	SENDENTITY_BYTE(m_renderColor[0], PROJ_CHANGED_RENDERCOLOR)
	SENDENTITY_BYTE(m_renderColor[1], PROJ_CHANGED_RENDERCOLOR)
	SENDENTITY_BYTE(m_renderColor[2], PROJ_CHANGED_RENDERCOLOR)
	SENDENTITY_BYTE(m_renderAmount, PROJ_CHANGED_RENDERAMT)
	SENDENTITY_FLOAT(m_vecLightColor[0], PROJ_CHANGED_RENDERCOLOR)
	SENDENTITY_FLOAT(m_vecLightColor[1], PROJ_CHANGED_RENDERCOLOR)
	SENDENTITY_FLOAT(m_vecLightColor[2], PROJ_CHANGED_RENDERCOLOR)
	SENDENTITY_FLOAT(m_flLightRadius, PROJ_CHANGED_RENDERAMT)
	SENDENTITY_INT(entityDefID, PROJ_CHANGED_ENTITYDEF)
	SENDENTITY_FLOAT(mins[0], PROJ_CHANGED_MODELINDEX)
	SENDENTITY_FLOAT(mins[1], PROJ_CHANGED_MODELINDEX)
	SENDENTITY_FLOAT(mins[2], PROJ_CHANGED_MODELINDEX)
	SENDENTITY_FLOAT(maxs[0], PROJ_CHANGED_MODELINDEX)
	SENDENTITY_FLOAT(maxs[1], PROJ_CHANGED_MODELINDEX)
	SENDENTITY_FLOAT(maxs[2], PROJ_CHANGED_MODELINDEX)

	return (1);
}
#endif

.float emiteffectnum;
#ifdef CLIENT
void
ncProjectile::OnRemoveEntity(void)
{
	VagrantTrail_Clear(this);
}

void
ncProjectile::ReceiveEntity(float flNew, float flChanged)
{
	READENTITY_COORD(origin[0], PROJ_CHANGED_ORIGIN_X)
	READENTITY_COORD(origin[1], PROJ_CHANGED_ORIGIN_Y)
	READENTITY_COORD(origin[2], PROJ_CHANGED_ORIGIN_Z)
	READENTITY_ANGLE(angles[0], PROJ_CHANGED_ANGLES_X)
	READENTITY_ANGLE(angles[1], PROJ_CHANGED_ANGLES_Y)
	READENTITY_ANGLE(angles[2], PROJ_CHANGED_ANGLES_Z)
	READENTITY_SHORT(modelindex, PROJ_CHANGED_MODELINDEX)
	READENTITY_BYTE(frame, PROJ_CHANGED_MODELINDEX)
	READENTITY_FLOAT(traileffectnum, PROJ_CHANGED_MODELINDEX)
	READENTITY_BYTE(m_renderMode, PROJ_CHANGED_RENDERMODE)
	READENTITY_BYTE(m_renderFX, PROJ_CHANGED_RENDERMODE)
	READENTITY_FLOAT(scale, PROJ_CHANGED_RENDERMODE)
	READENTITY_FLOAT(m_netEffects, PROJ_CHANGED_RENDERMODE)
	READENTITY_BYTE(m_renderColor[0], PROJ_CHANGED_RENDERCOLOR)
	READENTITY_BYTE(m_renderColor[1], PROJ_CHANGED_RENDERCOLOR)
	READENTITY_BYTE(m_renderColor[2], PROJ_CHANGED_RENDERCOLOR)
	READENTITY_BYTE(m_renderAmount, PROJ_CHANGED_RENDERAMT)
	READENTITY_FLOAT(m_vecLightColor[0], PROJ_CHANGED_RENDERCOLOR)
	READENTITY_FLOAT(m_vecLightColor[1], PROJ_CHANGED_RENDERCOLOR)
	READENTITY_FLOAT(m_vecLightColor[2], PROJ_CHANGED_RENDERCOLOR)
	READENTITY_FLOAT(m_flLightRadius, PROJ_CHANGED_RENDERAMT)
	READENTITY_INT(entityDefID, PROJ_CHANGED_ENTITYDEF)
	READENTITY_FLOAT(m_collisionMins[0], PROJ_CHANGED_MODELINDEX)
	READENTITY_FLOAT(m_collisionMins[1], PROJ_CHANGED_MODELINDEX)
	READENTITY_FLOAT(m_collisionMins[2], PROJ_CHANGED_MODELINDEX)
	READENTITY_FLOAT(m_collisionMaxs[0], PROJ_CHANGED_MODELINDEX)
	READENTITY_FLOAT(m_collisionMaxs[1], PROJ_CHANGED_MODELINDEX)
	READENTITY_FLOAT(m_collisionMaxs[2], PROJ_CHANGED_MODELINDEX)
	setmodelindex(this, modelindex);
	drawmask = MASK_ENGINE;
}

void
ncProjectile::postdraw(void)
{
	frame1time += frametime;

	if (autocvar(cg_projectileLightFlare, 0) == 0) {
		return;
	}

	if (m_flLightRadius > 0.0) {
		env_sun_lensflare(origin, 1.0f, m_vecLightColor, false);
	}
}

float
ncProjectile::predraw(void)
{
	if (m_flLightRadius > 0.0f) {
		dynamiclight_add(origin, m_flLightRadius, m_vecLightColor * 7.5f, 65, "", LFLAG_NOSHADOWS);
		//printf("DLight: %v; rad: %f; color: %v\n", origin,  m_flLightRadius, m_vecLightColor);
	}

	if (traileffectnum) {
		if (oldorigin != g_vec_null)
			trailparticles(traileffectnum, this, oldorigin, origin);
	}
	oldorigin = origin;

	JulietChargeFX_QueueProjectile(this);

	/* Draw actual server bounds in world axes. Neither the entityDef's raw
	 * bounds nor the client mesh bounds necessarily match server collision. */
	if (autocvar(cg_projectileHitboxes, 0)) {
		if (entityDefID != 0)
			declclass = EntityDef_NameFromNetID(entityDefID);
		if (declclass == "projectile_collier" || declclass == "projectile_vagrant_throwknife") {
			vector boxColor = (declclass == "projectile_collier") ? [1,0.6,0] : [0,1,1];
			DebugBox(origin, m_collisionMins, m_collisionMaxs, boxColor, 0.45);
			/* Mode 2 isolates the boxes from the larger bullet models. */
			if (autocvar(cg_projectileHitboxes, 0) >= 2)
				return PREDRAW_NEXT;
		}
	}

	/* Vagrant throwknife Dirge light trail (6x boss-eye width, gray). */
	{
		vector savedForward=v_forward, savedRight=v_right, savedUp=v_up;
		makevectors(getproperty(VF_ANGLES));
		VagrantTrail_Queue(this, v_right, v_up);
		v_forward=savedForward; v_right=savedRight; v_up=savedUp;
	}

	return ncRenderableEntity::predraw();
}
#endif

#ifdef SERVER
ncProjectile
ncProjectile_SpawnDef(string entityDef, ncActor theOwner)
{
	ncProjectile rocket = spawn(ncProjectile);
	rocket.owner = theOwner;
	PP_Inherit(rocket, theOwner);
	EntityDef_SwitchClass(rocket, entityDef);
	rocket.SetWeaponOwner(theOwner.m_activeWeapon);
	rocket.Launch(theOwner.GetEyePos(), theOwner.GetViewAngle(), 0.0f, 0.0f, 0.0f);
	return rocket;
}

ncProjectile
ncProjectile_SpawnDefAtPosition(string entityDef, ncActor theOwner, vector vecOrigin, vector vecAngles)
{
	ncProjectile rocket = spawn(ncProjectile);
	rocket.owner = theOwner;
	PP_Inherit(rocket, theOwner);
	EntityDef_SwitchClass(rocket, entityDef);
	rocket.SetWeaponOwner(theOwner.m_activeWeapon);
	rocket.Launch(vecOrigin, vecAngles, 0.0f, 0.0f, 0.0f);
	return rocket;
}

ncProjectile
ncProjectile_SpawnDefAttachment(string entityDef, ncActor theOwner, int attachmentID)
{
	float skeletonIndex = skel_create(theOwner.modelindex);
	vector attachmentPos =  gettaginfo(theOwner, skel_get_numbones(skeletonIndex) + attachmentID);
	skel_delete(skeletonIndex);

	ncProjectile rocket = spawn(ncProjectile);
	rocket.owner = theOwner;
	PP_Inherit(rocket, theOwner);
	EntityDef_SwitchClass(rocket, entityDef);
	rocket.SetWeaponOwner(theOwner.m_activeWeapon);
	rocket.Launch(attachmentPos, theOwner.GetViewAngle(), 0.0f, 0.0f, 0.0f);
	return rocket;
}
#endif
