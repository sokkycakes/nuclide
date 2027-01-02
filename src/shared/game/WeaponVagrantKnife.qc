/*
 * Vagrant knife — throw projectile + warpknife.
 * Melee lives on hero_vagrant_melee (ncWeaponVagrantMelee).
 */

#define WARP_PICKUP_RANGE		32
#define WARP_PICKUP_HOLD		1.5
#define WARP_COOLDOWN_MIN		1.0
#define WARP_COOLDOWN_MAX		10.0
#define WARP_COOLDOWN_FLAT		512
#define WARP_COOLDOWN_DIST		2000
#define GHOST_DURATION			1.0

void ncWeaponVagrantKnife::ncWeaponVagrantKnife(void) {}

#ifdef SERVER
void ncWeaponVagrantKnife::Reload(void) {}

void ncWeaponVagrantKnife::Spawned(void)
{
	super::Spawned();
	m_bCanCut = GetDefBool("can_cut");
	m_flDeflectCooldown = max(0, GetDefFloat("deflect_cooldown"));
	m_flDeflectCooldownEnd = 0;
	string s;
	s = GetDefString("snd_cut"); if (s) precache.Sound(s);
	s = GetDefString("snd_swing"); if (s) precache.Sound(s);
	s = GetDefString("snd_hit"); if (s) precache.Sound(s);
	s = GetDefString("snd_failed"); if (s) precache.Sound(s);
	s = GetDefString("snd_fire"); if (s) precache.Sound(s);
	m_bWarpQueued = false; m_entWarpKnife = __NULL__;
	m_flWarpThrowTime = 0; m_flNextWarpTime = 0;
	m_flReloadEnd = 0; m_flPickupHoldStart = 0; m_bAbilityHeld = false;
}

void ncWeaponVagrantKnife::FireWarpKnife(entity ourOwnerEnt)
{
	ncPlayer ourOwner = (ncPlayer)ourOwnerEnt;
	if (m_entWarpKnife || !ourOwner) return;
	if (time < m_flReloadEnd) return;
	ncProjectile wp = ncProjectile_SpawnDef("projectile_vagrant_warpknife", ourOwner);
	if (wp) {
		string sndFire;
		m_entWarpKnife = wp;
		m_flWarpThrowTime = time;
		sndFire = GetDefString("snd_fire");
		if (STRING_SET(sndFire)) {
			ourOwner.StartSoundDef(sndFire, CHAN_WEAPON, true);
		}
	}
	m_flReloadEnd = time + 2.0; m_flNextWarpTime = time + 0.5;
}

void ncWeaponVagrantKnife::PrimaryAttack(void)
{
	if (time < m_flReloadEnd) { Idle(); return; }
	if (m_bCanCut && time < m_flDeflectCooldownEnd) { Idle(); return; }
	ncPlayer o = (ncPlayer)GetOwner(); if (!o) return;
	if (!HeroActions_CanAttack(o)) return;
	/* one knife: melee or the warpknife holds it (shared cooldown) */
	if (HeroActions_VagrantKnifeBusy(o)) { Idle(); return; }
	if (m_fiAmmoRequired) {
		if (m_weaponClipSize) { if (m_weaponClip <= 0i) m_weaponClip = m_weaponClipSize; m_weaponClip -= m_fiAmmoPerShot; }
		else if (!o.UseAmmo(m_fiAmmoType, m_fiAmmoPerShot)) { EmptySound(); return; }
	}
	ncProjectile p = ncProjectile_SpawnDef("projectile_vagrant_throwknife", o);
	if (p) {
		string sndFire;
		o.Event_FireWeapon();
		float throwAnim = GetSubDefActVM(m_primaryFireInfo, "fire", m_viewModel);
		if (throwAnim >= 0) {
			SetWeaponFrame(throwAnim);
			/* Let the hand finish; keep the released knife hidden until rearmed. */
			SetIdleNext(max(2.0f, frameduration(m_viewModel, throwAnim)));
		}
		p.gravity = 1.0;
		p.movetype = MOVETYPE_TOSS;
		sndFire = GetDefString("snd_fire");
		if (STRING_SET(sndFire)) {
			o.StartSoundDef(sndFire, CHAN_WEAPON, true);
		}
	}
	m_flReloadEnd = time + 2.0;
	o.hudReloadEnd = m_flReloadEnd;
	o.hudReloadWeapon = this;
	HeroActions_VagrantKnifeSpend(o);
}

void ncWeaponVagrantKnife::SecondaryAttack(void)
{
	/* Route weapon-secondary melee through the shared hero-melee path. */
	ncPlayer o = (ncPlayer)GetOwner();
	if (o) {
		HeroActions_MeleePress(o);
	}
}

void ncWeaponVagrantKnife::DoAbilityAction(void)
{
	/* Compatibility: warpknife is player-owned via HeroActions. */
	ncPlayer o = (ncPlayer)GetOwner();
	if (o) {
		HeroActions_HeroToolPress(o);
	}
}

void ncWeaponVagrantKnife::OnAbilityReleased(void)
{
	ncPlayer o = (ncPlayer)GetOwner();
	if (o) {
		HeroActions_HeroToolRelease(o);
	}
}

void ncWeaponVagrantKnife::InputFrame(void)
{
	/* Warpknife tick runs from HeroActions_InputFrame. */

	/* The throw spends the knife up front and Reload() is a no-op, so hand it
	   back once the cooldown ends; otherwise the HUD clip stays at 0. */
	if (m_weaponClipSize > 0i && m_weaponClip < m_weaponClipSize && time >= m_flReloadEnd) {
		m_weaponClip = m_weaponClipSize;
	}
}

void ncWeaponVagrantKnife::DoWarpTeleport(entity e, float dist)
{
	ncPlayer o = (ncPlayer)e; if (!o || !m_entWarpKnife) return;
	ncProjectile wk = (ncProjectile)m_entWarpKnife;
	vector dst = wk.origin;
	SpawnGhost(o, dst);
	float off = 24;
	if (wk.m_lastPlaneNormal_z >= -0.5 && wk.m_lastPlaneNormal_z <= 0.5) off = 6;
	dst += wk.m_lastPlaneNormal * off;
	setorigin(o, dst); o.SetVelocity([0,0,0]); o.SetAngles(o.v_angle);
	o.flags &= ~FL_ONGROUND;
	Stiletto_Combat_MarkTool(o);
	if (wk.m_lastPlaneNormal_z >= -0.1 && wk.m_lastPlaneNormal_z <= 0.1) {
		o.m_stilettoAirStallTime = 1.5f; o.AddVFlags(VFL_STILETTO_WALL); o.m_stilettoWallNorm = wk.m_lastPlaneNormal;
	}
	remove(m_entWarpKnife); m_entWarpKnife = __NULL__; m_bWarpQueued = false;
	float cd;
	if (dist <= WARP_COOLDOWN_FLAT) cd = WARP_COOLDOWN_MIN;
	else {
		float n = bound(0, (dist - WARP_COOLDOWN_FLAT) / (WARP_COOLDOWN_DIST - WARP_COOLDOWN_FLAT), 1.0);
		cd = WARP_COOLDOWN_MIN + n * (WARP_COOLDOWN_MAX - WARP_COOLDOWN_MIN);
		o.m_stilettoAirStallTime = 1.3f; o.AddVFlags(VFL_FROZEN);
		nextthink = time + 1.3; think = FreezeEndThink;
	}
	m_flNextWarpTime = time + cd;
}

void Ghost_RemoveThink(void) { remove(self); }

void ncWeaponVagrantKnife::SpawnGhost(entity pl, vector dest)
{
	HeroActions_WarpknifeGhost(pl, dest);
}

/* Legacy line-only path retained for compatibility callers. */
void ncWeaponVagrantKnife::DoMeleeSwing(void)
{
	ncPlayer o = (ncPlayer)GetOwner();
	if (o) {
		HeroActions_MeleePress(o);
	}
}

void ncWeaponVagrantKnife::DoSwingTrace(void) {}
void ncWeaponVagrantKnife::ApplyMeleeDamage(entity t, vector hp, vector dir) {}

void ncWeaponVagrantKnife::FreezeEndThink(void)
{
	ncPlayer o = (ncPlayer)GetOwner(); if (o) o.RemoveVFlags(VFL_FROZEN);
}
#endif

/* ---- Auxiliary Vagrant melee (line+hull base + backstab) ---- */

#ifdef CLIENT
void ncWeaponVagrantKnife::PrimaryAttack(void)
{
	/* The generic client Attack() predicts the old melee trace and a 0.6s
	 * cadence. The server's two-second throw is replicated via the player's
	 * weapon frame/timer; don't restart it on held or rejected primary input. */
}
#endif

void ncWeaponVagrantMelee::ncWeaponVagrantMelee(void) {}

#ifdef SERVER
/* Is the knife in Vagrant's hand? Not while a primary throw is rearming or
 * the warpknife is out. Warping to the warpknife (or the phase charge)
 * brings it back to hand, so the stab after a phase is armed. */
bool
HeroActions_VagrantArmed(entity player)
{
	ncPlayer pl = (ncPlayer)player;

	if (!pl) {
		return (false);
	}
	if (pl.m_heroWarpKnife && !wasfreed(pl.m_heroWarpKnife)
	    && !((ncProjectile)pl.m_heroWarpKnife).removed) {
		return (false);
	}
	for (ncItem w = pl.m_itemList; w; w = w.m_nextItem) {
		if (w.classname == "weapon_vagrant_knife" && time < ((ncWeaponVagrantKnife)w).m_flReloadEnd) {
			return (false);
		}
	}
	return (true);
}

float ncWeaponVagrantMelee::GetMeleeRange(void)
{
	if (!m_vagrantArmed) {
		return (max(1, autocvar_vagrant_unarmedRange));
	}
	return (super::GetMeleeRange());
}

float ncWeaponVagrantMelee::GetMeleeDamage(void)
{
	return (m_vagrantArmed ? autocvar_vagrant_meleeDamage : autocvar_vagrant_unarmedDamage);
}

void ncWeaponVagrantMelee::PrimaryAttack(void)
{
	ncPlayer owner = (ncPlayer)GetOwner();
	bool wasReady;

	m_backstabConnected = false;
	/* the melee works while the knife is away: as the unarmed hit */
	m_vagrantArmed = owner ? HeroActions_VagrantArmed(owner) : true;
	wasReady = (owner && owner.m_timeUntilNextAttack <= 0.0f);
	super::PrimaryAttack();
	/* the base sets the attack lock only when the swing starts */
	if (wasReady && owner.m_timeUntilNextAttack > 0.0f) {
		HeroActions_VagrantMeleeSpend(owner, m_vagrantArmed);
	}
	/* The base chooses its slash after the immediate hit trace. Replace it
	 * only for a damaging backstab; parries and failed swings keep the slash. */
	if (m_backstabConnected && m_viewModel) {
		float sequence = GetSubDefActVM(classname, "backstab", m_viewModel);
		if (sequence >= 0) {
			SetWeaponFrame(sequence);
			SetIdleNext(frameduration(m_viewModel, sequence));
		}
	}
}

void ncWeaponVagrantMelee::ApplyMeleeDamage(entity t, vector hp, vector dir)
{
	ncPlayer p = (ncPlayer)GetOwner();
	float yd;
	bool isBackstab;
	string sndBackstab;
	float fDamage;
	float fPush;
	ncDict damageDecl;
	ncSurfacePropEntity sp;

	if (!p || !t) {
		return;
	}

	sp = (ncSurfacePropEntity)t;
	if (!sp || !sp.IsVulnerable()) {
		return;
	}

	/* Backstab: yaw delta > 120 degrees; bosses use fixed damage plus slow. */
	yd = t.angles_y - vectoyaw(p.origin - t.origin);
	if (yd < 0) {
		yd = -yd;
	}
	if (yd > 180) {
		yd = 360 - yd;
	}
	isBackstab = (yd > 120);
	/* no blade, no backstab (if, not &&: fteqcc bool gotcha) */
	if (!m_vagrantArmed) {
		isBackstab = false;
	}

	if (isBackstab) {
		/* Lethal via Damage() — do NOT pre-zero health. Player::Damage
		 * returns early when GetHealth() <= 0, skipping Death(), so the
		 * client shows dead UI while the server still allows movement. */
		bool bossBackstab = is.Player(t) && sp.GetDefFloat("stiletto_arch_boss") > 0;
		fDamage = bossBackstab ? STILETTO_BOSS_BACKSTAB_DAMAGE : sp.GetHealth();
		if (fDamage < 1) {
			fDamage = 1;
		}
		fPush = GetMeleePush();
		damageDecl = spawn(ncDict);
		damageDecl.AddKey("damage", itos(fDamage));
		damageDecl.AddKey("backstab", "1");
		if (bossBackstab) {
			damageDecl.AddKey("bossBackstab", "1");
			damageDecl.AddKey("noArmor", "1");
		}
		damageDecl.AddKey("weapon", classname);
		damageDecl.AddKey("guardParry", "1");
		damageDecl.AddKey("melee", "1");
		damageDecl.AddKey("meleeImpact", GetDefString("melee_impact"));
		damageDecl.AddKey("location", vtos(hp));
		if (fPush > 0) {
			damageDecl.AddKey("push", ftos(fPush));
			damageDecl.AddKey("knockback", ftos(fPush));
		}
		/* Skip super — its snd_hit would replace backstab on CHAN_WEAPON. */
		float healthBefore = sp.GetHealth();
		sp.Damage(this, p, damageDecl, 1.0, dir, hp);
		remove(damageDecl);
		if (sp.GetHealth() < healthBefore) {
			m_backstabConnected = true;
			p.m_heroMeleeCooldown = 2.0f;
		}

		sndBackstab = GetDefString("snd_backstab");
		if (STRING_SET(sndBackstab)) {
			p.StartSoundDef(sndBackstab, CHAN_WEAPON, true);
			SoundDef_Play(t, CHAN_BODY, sndBackstab);
		}
		return;
	}

	/* Vagrant hit-confirm sounded too loud because the base melee path plays
	 * snd_hit on both attacker and target. Keep the local confirm only. */
	fDamage = GetMeleeDamage();
	fPush = GetMeleePush();
	damageDecl = spawn(ncDict);
	damageDecl.AddKey("damage", itos(fDamage));
	damageDecl.AddKey("weapon", classname);
	damageDecl.AddKey("guardParry", "1");
	damageDecl.AddKey("melee", "1");
	damageDecl.AddKey("meleeImpact", GetDefString("melee_impact"));
	damageDecl.AddKey("location", vtos(hp));
	if (fPush > 0) {
		damageDecl.AddKey("push", ftos(fPush));
		damageDecl.AddKey("knockback", ftos(fPush));
	}
	sp.Damage(this, p, damageDecl, 1.0, dir, hp);
	remove(damageDecl);

	string sndHit = GetDefString("snd_hit");
	if (STRING_SET(sndHit)) {
		p.StartSoundDef(sndHit, CHAN_WEAPON, true);
	}
}
#endif
