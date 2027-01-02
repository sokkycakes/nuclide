/*
 * Copyright (c) 2016-2022 Vera Visions LLC.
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

void HeroGuardFX_DrawModel(ncPlayer pl, entity target);
void JulietReloadFX_DrawModel(ncPlayer pl, entity target);

var bool autocvar_cg_viewmodelLag = 0;
var bool autocvar_r_showViewModels = true;
var bool autocvar_cl_viewmodelDebug = false;
var int g_viewmodelDebugState = -1i;

void
View_Init(void)
{
	for (int s = g_seats.length; s-- > numclientseats;) {
		pSeat = &g_seats[s];
		if(!pSeat->m_eViewModel) {
			/* right side */
			pSeat->m_eViewModel = spawn(ncRenderableEntity);
			pSeat->m_eViewModel.classname = "vm";
			pSeat->m_eViewModel.renderflags = RF_DEPTHHACK | RF_FIRSTPERSON;
			pSeat->m_eViewModel.effects |= EF_NOSHADOW;
			pSeat->m_eViewModel.alpha = 1.0f;
			pSeat->m_eViewModel.drawmask = 0;

			setsize(pSeat->m_eViewModel, [0,0,0], [0,0,0]);

			/* left side */
			pSeat->m_eViewModelL = spawn(ncRenderableEntity);
			pSeat->m_eViewModelL.classname = "vm";
			pSeat->m_eViewModelL.renderflags = RF_DEPTHHACK | RF_FIRSTPERSON;
			pSeat->m_eViewModelL.effects |= EF_NOSHADOW;
			pSeat->m_eViewModelL.alpha = 1.0f;
			pSeat->m_eViewModelL.drawmask = 0;
			setsize(pSeat->m_eViewModelL, [0,0,0], [0,0,0]);
		}
	}
}

void
View_SetMuzzleflash(int index)
{
	ncRenderableEntity viewModel = (ncRenderableEntity)pSeat->m_eViewModelL;
	viewModel.m_iMuzzleModel = (float)index;
	viewModel = (ncRenderableEntity)pSeat->m_eViewModel;
	viewModel.m_iMuzzleModel = (float)index;
}

void
View_AddEvent(void(void) pCallback, float flTime)
{
	pSeat->m_pEventCall = pCallback;
	pSeat->m_flEventTime = flTime;
	pSeat->m_flEventFrame = pSeat->m_eViewModel.frame;
	pSeat->m_flEventMdl = pSeat->m_eViewModel.modelindex;
	ncPlayer pl = (ncPlayer)pSeat->m_ePlayer;
	pSeat->m_iEventEntity = self;
}

void
View_ClearEvents(void)
{
	pSeat->m_pEventCall = __NULL__;
	pSeat->m_flEventTime = 0;
	pSeat->m_flEventFrame = 0;
	pSeat->m_flEventMdl = 0;
	pSeat->m_iEventEntity = __NULL__;

	pSeat->m_eViewModelL.frame1time = 0.0f;
	pSeat->m_eViewModel.frame1time = 0.0f;
}

/* Landing HUD shake: on touchdown the whole HUD (everything positioned
 * from g_hudmins: hud.dat, crosshair, prints) jolts down and rings out.
 * Strength scales with the fall speed at impact.
 *   cg_hudLandShake      max offset in HUD pixels (12; 0 disables)
 *   cg_hudLandShakeTime  how long it rings (0.28 s)
 *   cg_hudLandShakeMin   fall speed where it starts (220 u/s)
 *   cg_hudLandShakeMax   fall speed for full strength (750 u/s)
 *   cg_hudLandShakeTest 1  re-triggers a full-strength shake every second */
float g_hudShakeStart[4];
float g_hudShakeAmp[4];
float g_hudShakeSeed[4];
float g_hudShakeWasAir[4];
float g_hudShakeFallVel[4];
float g_hudShakeTestNext[4];

vector
HudLandShake_Offset(int s)
{
	ncPlayer pl = (ncPlayer)g_seats[s].m_ePlayer;
	float maxPx = autocvar(cg_hudLandShake, 12);

	if (pl && maxPx > 0.0f) {
		bool onGround = (pl.flags & FL_ONGROUND) ? true : false;
		if (!onGround) {
			g_hudShakeWasAir[s] = 1;
			/* fastest downward speed while airborne this time */
			g_hudShakeFallVel[s] = max(g_hudShakeFallVel[s], -pl.velocity[2]);
		} else if (g_hudShakeWasAir[s]) {
			float lo = autocvar(cg_hudLandShakeMin, 220);
			float hi = max(lo + 1.0f, autocvar(cg_hudLandShakeMax, 750));
			float k = bound(0.0f, (g_hudShakeFallVel[s] - lo) / (hi - lo), 1.0f);
			if (autocvar(cg_hudLandShakeDebug, 0)) {
				printf("HUDSHAKE land fallvel %d k %.2f\n", g_hudShakeFallVel[s], k);
			}
			if (k > 0.0f && pl.health > 0) {
				g_hudShakeStart[s] = time;
				g_hudShakeAmp[s] = 0.35f + 0.65f * k;
				g_hudShakeSeed[s] = random() * 6.2832f;
			}
			g_hudShakeWasAir[s] = 0;
			g_hudShakeFallVel[s] = 0;
		} else {
			g_hudShakeFallVel[s] = 0;
		}

		if (autocvar(cg_hudLandShakeTest, 0) && time >= g_hudShakeTestNext[s]) {
			g_hudShakeTestNext[s] = time + 1.0f;
			g_hudShakeStart[s] = time;
			g_hudShakeAmp[s] = 1.0f;
			g_hudShakeSeed[s] = random() * 6.2832f;
		}
	}

	float life = max(0.05f, autocvar(cg_hudLandShakeTime, 0.28));
	float t = (time - g_hudShakeStart[s]) / life;
	if (g_hudShakeStart[s] <= 0.0f || t < 0.0f || t >= 1.0f || maxPx <= 0.0f) {
		return [0, 0];
	}

	/* slam down first (sin starts positive = down on screen), then ring out */
	float env = (1.0f - t) * (1.0f - t);
	float phase = t * life * 2.0f * M_PI * 22.0f;
	float amp = maxPx * g_hudShakeAmp[s] * env;
	if (autocvar(cg_hudLandShakeDebug, 0)) {
		printf("HUDSHAKE t %.3f y %.2f pitchpunch %.2f\n", t, amp * sin(phase), ((ncPlayer)g_seats[s].m_ePlayer).m_punchAngle[0]);
	}
	return [amp * 0.4f * sin(phase * 1.31f + g_hudShakeSeed[s]), amp * sin(phase)];
}

void
View_CalcViewport(int s, float fWinWidth, float fWinHeight)
{
	switch (numclientseats) {
	case 3:
		if (!s) {
	case 2:
		g_viewSeats[s].SetViewSize([fWinWidth, fWinHeight * 0.5]);
		g_viewSeats[s].SetViewPosition([0, (s & 1) * g_viewSeats[s].GetViewHeight()]);
		break;
		}
		s++;
	case 4:
		g_viewSeats[s].SetViewSize([fWinWidth, fWinHeight] * 0.5);
		g_viewSeats[s].SetViewPosition([(s&1) * g_viewSeats[s].GetViewWidth(), (s / 2i) * g_viewSeats[s].GetViewHeight()]);
		break;
	default:
		g_viewSeats[s].SetViewSize([fWinWidth, fWinHeight]);
		//g_viewSeats[s].SetViewPosition([0, 0]);
		break;
	}

	g_vidsize = g_viewSeats[s].m_vecSize;
	video_mins = g_viewSeats[s].m_vecPosition;
	g_hudmins = g_viewSeats[s].GetHUDCanvasPos() + HudLandShake_Offset(s);
	g_hudres = g_viewSeats[s].GetHUDCanvasSize();
}

void
View_DrawViewmodel_Single(int weapon, float weapontime)
{
	
}

static void 
View_HandleAnimEvent(float flTimeStamp, int iCode, string strData)
{
	ncWeapon viewModel = (ncWeapon)self;

	if (viewModel)
		viewModel.HandleAnimEvent(flTimeStamp, iCode, strData);
}

void
View_ForceChange(ncPlayer pl, int targetWeapon)
{
	ncRenderableEntity m_eViewModel = (ncRenderableEntity)pSeat->m_eViewModel;
	ncRenderableEntity m_eViewModelL = (ncRenderableEntity)pSeat->m_eViewModelL;
	sendevent("PlayerSwitchWeapon", "i", targetWeapon);
	View_ClearEvents();
	View_DisableViewmodel();
	View_SetMuzzleflash(0);
	m_eViewModel.frame1time = 0.0f;
	m_eViewModelL.frame1time = 0.0f;
}

var float autocvar_cg_gunX = 0.0f;
var float autocvar_cg_gunY = 0.0f;
var float autocvar_cg_gunZ = 0.0f;

/* Opt-in: the held weapon represents both the primary and the hero's ALT.
 * Keep the ALT input lock, but don't hide the axe while waiting for its
 * authoritative gesture. Other heroes still holster their guns normally. */
bool
View_MeleeViewmodelEnabled(ncPlayer pl)
{
	return pl && pl.m_activeWeapon && !wasfreed(pl.m_activeWeapon)
		&& pl.m_activeWeapon._isWeapon && pl.m_activeWeapon.ClientFX
		&& pl.GetDefBool("fullBodyGestures")
		&& pl.m_activeWeapon.GetDefBool("viewmodel_melee_sync");
}

string
View_MeleeAttackDef(ncPlayer pl)
{
	if (!View_MeleeViewmodelEnabled(pl) || pl.health <= 0
		|| pl.anim_top_delay <= 0 || pl.anim_top_time < 0
		|| HeroActions_IsGuardActive(pl)) {
		return "";
	}

	string attackDef = ArchCharge_PlayingAttack(pl);
	if (STRING_SET(attackDef)) {
		return (pl.anim_top_time < stof(EntityDef_GetKeyValue(attackDef, "fireRate"))) ? attackDef : "";
	}
	attackDef = pl.GetDefString("hero_melee_weapon");
	string clip = EntityDef_GetKeyValue(attackDef, "act_attack");
	float sequence = STRING_SET(clip) ? frameforname(pl.modelindex, clip) : -1;
	if (sequence < 0 || pl.anim_top != sequence) {
		/* A predicted ALT press must not replay the preceding primary. */
		if (pl.m_heroMeleeHolster > 0) {
			return "";
		}
		attackDef = pl.m_activeWeapon.declclass;
		clip = EntityDef_GetKeyValue(attackDef, "act_attack");
		sequence = STRING_SET(clip) ? frameforname(pl.modelindex, clip) : -1;
		/* Chained swings share the opening swing's timing keys. */
		if (sequence >= 0 && pl.anim_top != sequence) {
			for (int c = 0; c < 2; c++) {
				clip = EntityDef_GetKeyValue(attackDef, c ? "act_attack_chain_b" : "act_attack_chain_a");
				if (STRING_SET(clip) && frameforname(pl.modelindex, clip) == pl.anim_top) {
					sequence = pl.anim_top;
				}
			}
		}
	}
	/* Def-space attack clock: Boss Installs run it faster than real time. */
	if (sequence < 0 || pl.anim_top != sequence
		|| pl.anim_top_time * ArchInstall_AttackSpeed(pl) >= stof(EntityDef_GetKeyValue(attackDef, "fireRate"))) {
		return "";
	}
	return attackDef;
}

/* Retiming knots are source animation seconds at hit start, hit end and
 * recovery end. Damage timing comes from the SAME defs used by the server.
 * Optional camera-local offsets give the idle-only ALT a compact thrust. */
float
View_MeleePose(string attackDef, float elapsed, __inout vector offset, __inout vector rotation)
{
	float start = stof(EntityDef_GetKeyValue(attackDef, "melee_hit_delay"));
	float end = stof(EntityDef_GetKeyValue(attackDef, "melee_active_end"));
	float duration = stof(EntityDef_GetKeyValue(attackDef, "fireRate"));
	vector knots = stov(EntityDef_GetKeyValue(attackDef, "viewmodel_attack_times"));
	vector windup = stov(EntityDef_GetKeyValue(attackDef, "viewmodel_windup_offset"));
	vector strike = stov(EntityDef_GetKeyValue(attackDef, "viewmodel_strike_offset"));
	vector windAngle = stov(EntityDef_GetKeyValue(attackDef, "viewmodel_windup_angles"));
	vector strikeAngle = stov(EntityDef_GetKeyValue(attackDef, "viewmodel_strike_angles"));
	float t, sourceTime;
	offset = rotation = [0,0,0];
	if (start <= 0 || end <= start || duration <= end) {
		return -1;
	}
	elapsed = bound(0, elapsed, duration);
	if (elapsed < start) {
		t = elapsed / start;
		sourceTime = knots[0] * t;
		t = t * t * (3 - 2 * t);
		offset = windup * t;
		rotation = windAngle * t;
	} else if (elapsed < end) {
		t = (elapsed - start) / (end - start);
		sourceTime = knots[0] + (knots[1] - knots[0]) * t;
		/* Reach full extension halfway through the active window. */
		t = min(1, t * 2);
		t = t * t * (3 - 2 * t);
		offset = vectorLerp(windup, strike, t);
		rotation = vectorLerp(windAngle, strikeAngle, t);
	} else {
		t = (elapsed - end) / (duration - end);
		sourceTime = knots[1] + (knots[2] - knots[1]) * t;
		t = t * t * (3 - 2 * t);
		offset = strike * (1 - t);
		rotation = strikeAngle * (1 - t);
	}
	return sourceTime;
}

/*
====================
View_DrawViewModel

Really convoluted function that makes the gun,
muzzleflash, dynamic lights and so on appear
====================
*/
void
View_DebugViewModel(ncPlayer pl)
{
	if (autocvar_cl_viewmodelDebug == false) {
		g_viewmodelDebugState = -1i;
		return;
	}

	ncRenderableEntity viewModel = (ncRenderableEntity)pSeat->m_eViewModel;
	ncWeapon weapon = pl ? pl.m_activeWeapon : __NULL__;
	int state = 0i;

	if (!viewModel) {
		state = 1i;
	} else if (!weapon) {
		state = 2i;
	} else if (wasfreed(weapon)) {
		state = 3i;
	} else if (!weapon._isWeapon) {
		state = 4i;
	} else if (!weapon.ClientFX) {
		state = 5i;
	} else if (!weapon.m_viewModel) {
		state = 6i;
	} else if (pl.health <= 0) {
		state = 7i;
	} else if (autocvar_r_showViewModels == false) {
		state = 8i;
	} else if (autocvar_pm_thirdPerson == true) {
		state = 9i;
	} else if (viewModel.IsHidden()) {
		state = 10i;
	} else if (!viewModel.modelindex) {
		state = 11i;
	} else if (viewModel.GetRenderMode() == RM_DONTRENDER && pl.viewzoom >= 1.0f) {
		state = 12i;
	}

	if (state == g_viewmodelDebugState) {
		return;
	}
	g_viewmodelDebugState = state;

	string debugLine = sprintf("VMDBG state=%i view=%g hp=%g fake=%g awnum=%g",
		state, g_view.GetViewMode(), pl ? pl.health : 0.0f,
		pl ? pl.IsFakeSpectator() : false, pl ? pl.activeweapon : 0);

	if (weapon && !wasfreed(weapon)) {
		debugLine = strcat(debugLine, sprintf(" aw=%g def=%S weaponvm=%g desired=%g",
			weapon.entnum, weapon.declclass, weapon.m_viewModel, pSeat->m_weaponModel));
	} else {
		debugLine = strcat(debugLine, sprintf(" aw=nil desired=%g", pSeat->m_weaponModel));
	}

	debugLine = strcat(debugLine, sprintf(" last=%i actual=%g hidden=%g rm=%i",
		pSeat->m_iLastWeapon, viewModel ? viewModel.modelindex : 0,
		viewModel ? viewModel.IsHidden() : false,
		viewModel ? viewModel.GetRenderMode() : -1));
	debugLine = strcat(debugLine, sprintf(" amt=%g zoom=%g show=%g third=%g\n",
		viewModel ? viewModel.GetRenderAmt() : 0.0f, pl ? pl.viewzoom : 0.0f,
		autocvar_r_showViewModels, autocvar_pm_thirdPerson));
	print(debugLine);
}

void
View_DrawViewModel(void)
{
	vector currentAngle = g_view.GetCameraAngle();
	ncRenderableEntity m_eViewModel = (ncRenderableEntity)pSeat->m_eViewModel;
	ncRenderableEntity m_eViewModelL = (ncRenderableEntity)pSeat->m_eViewModelL;

	if (!m_eViewModel) {
		return;
	}

	ncPlayer pl = __NULL__;
	ncPlayer cl = (ncPlayer)pSeat->m_ePlayer;

	/* it's either us or us spectating */
	if (Client_IsSpectator(cl)) {
		ncSpectator spec = (ncSpectator)pSeat->m_ePlayer;
		pl = (ncPlayer)findfloat(world, ::entnum, spec.m_spectatingEntity);

		if (spec.m_spectatingMode != SPECMODE_FIRSTPERSON) {
			return;
		}
	} else {
		pl = (ncPlayer)pSeat->m_ePlayer;
	}

	if (!pl)
		return;

	/* Hero ALT melee holsters the held gun viewmodel for fireRate. */
	if (pl.m_heroMeleeHolster > 0.0f && !View_MeleeViewmodelEnabled(pl)) {
		return;
	}

	/* The player reference may precede the active weapon's CSQC spawnfunc.
	 * Bail before any weapon field or entityDef lookup is dereferenced. */
	if (!pl.m_activeWeapon || wasfreed(pl.m_activeWeapon)
		|| !pl.m_activeWeapon._isWeapon || !pl.m_activeWeapon.ClientFX) {
		return;
	}

	m_eViewModelL.frame = m_eViewModel.frame = pl.m_weaponAnimSequence;
	m_eViewModelL.frame1time =
	m_eViewModelL.frame2time =
	m_eViewModel.frame2time =
	m_eViewModel.frame1time = pl.WeaponAnimTime();

	/* used to be View_UpdateWeapon */
	/* only bother upon change */
	/* TODO: MOVE THIS INTO NSWEAPON OR SOMETING */
	if (pSeat->m_iLastWeapon != pSeat->m_weaponModel) {
		pSeat->m_iOldWeapon = pSeat->m_iLastWeapon;
		pSeat->m_iLastWeapon = pSeat->m_weaponModel;

		m_eViewModel.modelindex = pSeat->m_weaponModel;
		m_eViewModelL.declclass = m_eViewModel.declclass = pSeat->m_weaponClass;

		m_eViewModelL.m_fiJointMuzzle = m_eViewModel.m_fiJointMuzzle = gettagindex(m_eViewModel, m_eViewModel.GetSubDefString(pSeat->m_weaponFireInfo, "muzzle"));
		m_eViewModelL.m_fiJointBarrel = m_eViewModel.m_fiJointBarrel = gettagindex(m_eViewModel, m_eViewModel.GetSubDefString(pSeat->m_weaponFireInfo, "barrel"));
		m_eViewModelL.m_muzzPartSmoke = m_eViewModel.m_muzzPartSmoke = m_eViewModel.GetSubDefString(pSeat->m_weaponFireInfo, "smoke_muzzle");
		m_eViewModelL.m_muzzOffset = m_eViewModel.m_muzzOffset = m_eViewModel.GetSubDefVector(pl.m_activeWeapon.m_weaponLastFireInfo, "muzzleOffset");
		m_eViewModelL.m_muzzRelativeOffset = m_eViewModel.m_muzzRelativeOffset = m_eViewModel.GetSubDefVector(pSeat->m_weaponFireInfo, "muzzleRelativeOffset");

		setsize(m_eViewModelL, [0,0,0], [0,0,0]);
		setsize(m_eViewModel, [0,0,0], [0,0,0]);

		ncRenderableEntity viewModel = (ncRenderableEntity)pSeat->m_eViewModelL;
		viewModel._UpdateBoneCount();
		viewModel = (ncRenderableEntity)pSeat->m_eViewModel;
		viewModel._UpdateBoneCount();
		View_EnableViewmodel();
		View_ClearEvents();
	}

	string meleeAttack = View_MeleeAttackDef(pl);
	vector meleeOffset = [0,0,0];
	vector meleeRotation = [0,0,0];
	/* Tracked VR hands retain their physical pose. */
	if (STRING_SET(meleeAttack) && (Client_IsSpectator(cl) || !ncXRManager::Available(cl))) {
		string clip = EntityDef_GetKeyValue(meleeAttack, "viewmodel_attack_sequence");
		float sequence = STRING_SET(clip) ? frameforname(m_eViewModel.modelindex, clip) : -1;
		float poseTime = View_MeleePose(meleeAttack, pl.anim_top_time * ArchInstall_AttackSpeed(pl), meleeOffset, meleeRotation);
		if (sequence >= 0 && poseTime >= 0) {
			m_eViewModelL.frame = m_eViewModel.frame = sequence;
			m_eViewModelL.frame1time = m_eViewModelL.frame2time =
			m_eViewModel.frame1time = m_eViewModel.frame2time =
				min(poseTime, frameduration(m_eViewModel.modelindex, sequence));
		} else {
			meleeAttack = "";
			meleeOffset = meleeRotation = [0,0,0];
		}
	} else {
		meleeAttack = "";
		/* ArchStiletto winding up (arch_charge.qc): the axe is drawn back,
		 * trembling a little once he is armored. */
		if (pl.m_archMove == ARCHMOVE_CHARGE && !ncXRManager::Available(cl)) {
			float windUp = bound(0.0f, (pl.m_archMoveTime - ARCHCHARGE_TAP) / 0.45f, 1.0f);
			windUp = windUp * windUp * (3.0f - 2.0f * windUp);
			float tremble = ArchCharge_InStance(pl) ? sin(cltime * 23.0f) * 0.12f : 0.0f;
			meleeOffset = [-5, 3 + tremble, 2 + tremble] * windUp;
			meleeRotation = [-16, -12, 22] * windUp;
		}
	}

	entity oldSelf = self;
	self = m_eViewModel;
	/* The server already emits the melee swing sound. Suppress the native
	 * CSO sequence's sound events during this retimed visual-only playback. */
	if (!STRING_SET(meleeAttack)) {
		processmodelevents(m_eViewModel.modelindex, m_eViewModel.frame, m_eViewModel.m_modelEventTime,
			m_eViewModel.frame1time, View_HandleAnimEvent);
		Event_Callback(m_eViewModel.frame1time, m_eViewModel.m_modelEventTime);
	}

	m_eViewModel.m_modelEventTime = m_eViewModel.frame1time;
	self = oldSelf;

	if (pl.health <= 0) {
		return;
	}

	if (pl.vehicle) {
		ncVehicle veh = (ncVehicle)pl.vehicle;

		if (veh.HideViewWeapon() == true)
			return;
	}

	if (autocvar_r_showViewModels == false || autocvar_pm_thirdPerson == TRUE) {
		return;
	}


	makevectors(currentAngle);

	if (autocvar_cg_viewmodelLag == 0)
		m_eViewModel.angles = currentAngle;
	else {
		float limit;
		float speed;
		makevectors(pSeat->m_vecLag);
		pSeat->m_vecLag = v_forward;
		makevectors(view_angles);

		if (autocvar_cg_viewmodelLag == 2) {
			float pitchfix = fabs(view_angles[0] / 180);
			limit = dotproduct(pSeat->m_vecLag, v_forward) * (1.0 - pitchfix);
			speed = (1.0 - limit) * clframetime;
			speed *= 90;
		} else {
			speed = clframetime * 20;
		}

		pSeat->m_vecLag = vectorLerp(pSeat->m_vecLag, v_forward, speed);
		pSeat->m_vecLag = vectorToAngles(pSeat->m_vecLag);
		m_eViewModel.angles = pSeat->m_vecLag;
	}

	/* apply to the left side */
	float vmot = bound(0.0f, autocvar(cg_viewmodelMotionScale, 0.5f), 2.0f);
	m_eViewModel.angles += [pSeat->m_flZoomTime * 16 * vmot, 0, 0];
	m_eViewModelL.angles = m_eViewModel.angles;
	m_eViewModelL.colormap = m_eViewModel.colormap = pSeat->m_ePlayer.colormap;

	/* now apply the scale hack */
	m_eViewModelL.scale = m_eViewModel.scale = autocvar_cg_viewmodelScale;

	if (Client_IsSpectator(cl) || ncXRManager::Available(cl) == false) {
		m_eViewModelL.origin = g_view.GetCameraOrigin();
		makevectors(currentAngle);
		m_eViewModelL.origin += (v_forward * cvar("cg_gunX")) + (v_forward * -(pSeat->m_flZoomTime * 16 * vmot));
		m_eViewModelL.origin += (v_right * cvar("cg_gunY"));
		m_eViewModelL.origin += (v_up * cvar("cg_gunZ"));
		m_eViewModel.origin = m_eViewModelL.origin;

		if (Client_IsSpectator(cl)) {
			m_eViewModelL.angles = m_eViewModel.angles = currentAngle;
			/* HACK: fool Viewmodel_CalcBob(); */
			pSeat->m_vecPredictedVelocity = pl.velocity;
		}

		/* we only calculate bob on the right model, to avoid double speed bobbing */
		Viewmodel_CalcBob();
		makevectors(currentAngle);
		Viewmodel_ApplyBob(m_eViewModel);
		Viewmodel_ApplyBob(m_eViewModelL);
		vector attackOffset = v_forward * meleeOffset[0] + v_right * meleeOffset[1] + v_up * meleeOffset[2];
		m_eViewModel.origin += attackOffset;
		m_eViewModelL.origin += attackOffset;
		m_eViewModel.angles += meleeRotation;
		m_eViewModelL.angles += meleeRotation;
	} else {
		m_eViewModelL.origin = pl.m_xrInputLeft.GetOrigin();
		m_eViewModel.origin = pl.m_xrInputRight.GetOrigin();
		m_eViewModel.angles = pl.m_xrInputRight.GetAngles();
		m_eViewModelL.angles = pl.m_xrInputLeft.GetAngles();
	}

	pl.m_activeWeapon.ClientFX(false);

	/* this is currently broken */
#if 0
	// Left-handed weapons
	if (autocvar_cg_viewmodelFlip) {
		v_right *= -1;
		m_eViewModel.renderflags |= RF_USEAXIS;
		//m_eViewModel.forceshader = SHADER_CULLED;
	} else {
		if (m_eViewModel.forceshader) {
			m_eViewModel.forceshader = 0;
			m_eViewModel.renderflags &= ~RF_USEAXIS;
		}
	}
#endif

	/* only draw the model when it's 'enabled'... */
	if (m_eViewModel.IsHidden() == false) {
		float oldModelindex;
		setorigin(m_eViewModel, m_eViewModel.origin);
		setorigin(m_eViewModelL, m_eViewModel.origin);

		m_eViewModel.SetRenderMode(pl.GetRenderMode());
		m_eViewModel.SetRenderFX(pl.GetRenderFX());
		m_eViewModel.SetRenderColor(pl.GetRenderColor());
		m_eViewModel.SetRenderAmt(pl.GetRenderAmt());

		m_eViewModelL.SetRenderMode(pl.GetRenderMode());
		m_eViewModelL.SetRenderFX(pl.GetRenderFX());
		m_eViewModelL.SetRenderColor(pl.GetRenderColor());
		m_eViewModelL.SetRenderAmt(pl.GetRenderAmt());

		m_eViewModel.RenderFXPass();
		m_eViewModelL.RenderFXPass();

		m_eViewModelL.renderflags = RF_DEPTHHACK | RF_FIRSTPERSON;
		m_eViewModel.renderflags = RF_DEPTHHACK | RF_FIRSTPERSON;


		m_eViewModel.bonecontrol1 = m_eViewModel.m_studioBoneController1;
		m_eViewModel.bonecontrol2 = m_eViewModel.m_studioBoneController2;
		m_eViewModel.bonecontrol3 = m_eViewModel.m_studioBoneController3;
		m_eViewModel.bonecontrol4 = m_eViewModel.m_studioBoneController4;
		m_eViewModel.bonecontrol5 = m_eViewModel.m_studioBoneController5;

		if (m_eViewModel.GetRenderMode() != RM_DONTRENDER || pl.viewzoom < 1.0f) {
			addentity(m_eViewModel);
			JulietChargeFX_Queue(pl, m_eViewModel, m_eViewModel.origin, true, true);
			HeroGuardFX_DrawModel(pl, m_eViewModel);
			JulietReloadFX_DrawModel(pl, m_eViewModel);
			DirgeAxeTrail_Update(pl, m_eViewModel, m_eViewModel.origin, true, true);

			/* TODO: clean this up. */
			if (m_eViewModel.modelindex2) {
				oldModelindex = m_eViewModel.modelindex;
				m_eViewModel.modelindex = m_eViewModel.modelindex2;
				addentity(m_eViewModel);
				HeroGuardFX_DrawModel(pl, m_eViewModel);
				m_eViewModel.modelindex = oldModelindex;
			}

			if (m_eViewModel.modelindex3) {
				oldModelindex = m_eViewModel.modelindex;
				m_eViewModel.modelindex = m_eViewModel.modelindex3;
				addentity(m_eViewModel);
				HeroGuardFX_DrawModel(pl, m_eViewModel);
				m_eViewModel.modelindex = oldModelindex;
			}

			if (m_eViewModel.modelindex4) {
				oldModelindex = m_eViewModel.modelindex;
				m_eViewModel.modelindex = m_eViewModel.modelindex4;
				addentity(m_eViewModel);
				HeroGuardFX_DrawModel(pl, m_eViewModel);
				m_eViewModel.modelindex = oldModelindex;
			}
		}
		if (m_eViewModelL.GetRenderMode() != RM_DONTRENDER) {
			addentity(m_eViewModelL);
			HeroGuardFX_DrawModel(pl, m_eViewModelL);
		}
	}
}

void
View_PreDraw(void)
{
	ClientGame_PreDraw();
}

void
View_PostDraw(void)
{
	ClientGame_PostDraw();
}

/*
====================
View_PlayAnimation

Resets the timeline and plays a new sequence
onto the view model
====================
*/
void
View_PlayAnimation(int iSequence)
{
	pSeat->m_eViewModel.frame =
	pSeat->m_eViewModelL.frame = (float)iSequence;
}
void
View_PlayAnimationLeft(int iSequence)
{
	pSeat->m_eViewModelL.frame = (float)iSequence;
}
void
View_PlayAnimationRight(int iSequence)
{
	pSeat->m_eViewModel.frame = (float)iSequence;
}

int
View_GetAnimation(void)
{
	return pSeat->m_eViewModel.frame;
}

void
View_EnableViewmodel(void)
{
	ncRenderableEntity viewModel;
	viewModel = (ncRenderableEntity)pSeat->m_eViewModel;
	viewModel.Show();
	viewModel = (ncRenderableEntity)pSeat->m_eViewModelL;
	viewModel.Show();
}

void
View_DisableViewmodel(void)
{
	ncRenderableEntity viewModel;
	viewModel = (ncRenderableEntity)pSeat->m_eViewModel;
	viewModel.Hide();
	viewModel = (ncRenderableEntity)pSeat->m_eViewModelL;
	viewModel.Hide();
}

void
View_SetViewmodelSkin(float skinValue)
{
	pSeat->m_eViewModel.skin =
	pSeat->m_eViewModelL.skin = skinValue;
}
