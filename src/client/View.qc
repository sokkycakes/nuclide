/*
 * Copyright (c) 2022 Vera Visions LLC.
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

var bool autocvar_r_skipWorld = false;
var float autocvar_cg_viewZSmoothingMax = 16;
var float autocvar_cg_viewZSmoothingMin = 1;
var float autocvar_cg_viewZSmoothingTime = 0.1;

float Camera_DecelEase(float, float, float);

/* Mouse wheel (or bumper) step: in is -1, out is 1. The step itself is local,
 * only crossing between the player's own view and the chase camera changes the
 * networked mode. */
void
Spectator_Zoom(int dir)
{
	ncSpectator spec = (ncSpectator)pSeat->m_ePlayer;
	int step;

	if (spec.m_spectatingMode != SPECMODE_FIRSTPERSON
	    && spec.m_spectatingMode != SPECMODE_THIRDPERSON
	    && spec.m_spectatingMode != SPECMODE_LOCKEDCHASE)
		return;

	step = pSeat->m_iSpecDolly + dir;
	if (step < 0 || step > SPEC_DOLLY_STEPS)
		return;
	if (step == 0)
		pSeat->m_flSpecImpulse = IMPULSE_SPEC_PLAYERVIEW;
	else if (pSeat->m_iSpecDolly == 0)
		pSeat->m_flSpecImpulse = IMPULSE_SPEC_CHASE;

	pSeat->m_iSpecDolly = step;
	pSeat->m_flSpecDollyInput = cltime;
}

/* Once per frame while spectating: eases the zoom and keeps its step in line
 * with the mode the server has us in. */
void
Spectator_UpdateChaseCam(ncSpectator spec)
{
	bool playerView = (spec.m_spectatingMode == SPECMODE_FIRSTPERSON);
	bool chasing = (spec.m_spectatingMode == SPECMODE_THIRDPERSON
	    || spec.m_spectatingMode == SPECMODE_LOCKEDCHASE);
	entity target;

	/* leaving a player's own view: keep looking the way they were */
	if (pSeat->m_flSpecLastMode == SPECMODE_FIRSTPERSON && chasing) {
		target = findfloat(world, ::entnum, spec.m_spectatingEntity);
		if (Spectator_HasChaseTargetEntity(spec, target)) {
			view_angles = ((ncPlayer)target).v_angle;
			view_angles[2] = 0;
			g_view.SetClientAngle(view_angles);
		}
	}

	/* a wheel step takes a round trip to reach the mode, so give it time
	 * before following a mode that something else changed */
	if (cltime < pSeat->m_flSpecDollyInput || cltime - pSeat->m_flSpecDollyInput > 1) {
		if (playerView)
			pSeat->m_iSpecDolly = 0;
		else if (chasing && pSeat->m_iSpecDolly == 0)
			pSeat->m_iSpecDolly = 1;
	}

	/* a new player starts at the full distance instead of easing out to it */
	if (pSeat->m_flSpecLastTarget != spec.m_spectatingEntity || (!playerView && !chasing))
		pSeat->m_flThirdPersonOut = 1;

	if (!playerView && !chasing) {
		/* cut, don't glide, when we start following from here */
		pSeat->m_flSpecDolly = max(1, pSeat->m_iSpecDolly);
		pSeat->m_flSpecChase = 1;
	} else {
		pSeat->m_flSpecDolly = Camera_DecelEase(pSeat->m_flSpecDolly / SPEC_DOLLY_STEPS,
		    max(1, pSeat->m_iSpecDolly) / SPEC_DOLLY_STEPS, SPEC_EASE_ACCEL) * SPEC_DOLLY_STEPS;
		pSeat->m_flSpecChase = Camera_DecelEase(pSeat->m_flSpecChase, chasing ? 1 : 0, SPEC_EASE_ACCEL);
	}

	pSeat->m_flSpecLastMode = spec.m_spectatingMode;
	pSeat->m_flSpecLastTarget = spec.m_spectatingEntity;
}

/* Deadlock's chase camera: centred behind the player on a pivot that rises
 * with the zoom, orbiting with the spectator's own mouse. */
vector
Spectator_ChaseCamOrigin(ncPlayer target, vector camAngles)
{
	vector fwd = anglesToForward(camAngles);
	vector box = [autocvar_pm_thirdPersonRadius, autocvar_pm_thirdPersonRadius, autocvar_pm_thirdPersonRadius];
	vector eye = target.GetEyePos();
	float rig = target.ThirdPersonCameraScale();
	float zoom = bound(0, (pSeat->m_flSpecDolly - 1) / (SPEC_DOLLY_STEPS - 1), 1);
	float full, frac;
	vector pivot, near, want;

	pSeat->m_flThirdPersonCrouch = Camera_DecelEase(pSeat->m_flThirdPersonCrouch,
	    target.HasVFlags(VFL_CROUCHING) ? 1 : 0, autocvar_pm_thirdPersonCrouchAccel);

	pivot = target.origin;
	pivot[2] += target.mins[2] + rig * (SPEC_CHASE_PIVOT_MIN + (1 - SPEC_CHASE_PIVOT_MIN) * zoom)
	    * lerp(autocvar_pm_thirdPersonPivot, autocvar_pm_thirdPersonPivotCrouch, pSeat->m_flThirdPersonCrouch);

	tracebox(eye, -box, box, pivot, MOVE_NOMONSTERS, target);
	pivot = trace_endpos;

	tracebox(pivot, -box, box, pivot - fwd * SPEC_CHASE_NEARBACK * rig, MOVE_NOMONSTERS, target);
	near = trace_endpos;
	want = pivot - fwd * Spectator_ChaseDistance(pSeat->m_flSpecDolly) * rig;
	tracebox(near, -box, box, want, MOVE_NOMONSTERS, target);

	/* pull in at once, ease back out so the camera doesn't pop */
	full = vlen(want - near);
	if (full > 0) {
		frac = trace_fraction;
		if (autocvar_pm_thirdPersonReturnSpeed > 0)
			frac = min(frac, pSeat->m_flThirdPersonOut + autocvar_pm_thirdPersonReturnSpeed * clframetime / full);
		pSeat->m_flThirdPersonOut = frac;
		near += (want - near) * frac;
	}

	return eye + (near - eye) * pSeat->m_flSpecChase;
}

void
ncView::ncView(void)
{
	m_viewTarget = __NULL__;
	m_vecPosition = [0,0];
	m_vecSize = [0,0];
	m_iSeat = 0;
	m_flFieldOfView = 90.0f;
	m_client = __NULL__;
	m_flSensitivity = 1.0f;
	m_bDrawEntities = true;
}

string Sky_GetMaterial(void);


int
ncView_Contents(vector org)
{
	int oldhitcontents = self.hitcontentsmaski;
	self.hitcontentsmaski = -1;
	traceline(org, org, MOVE_EVERYTHING, self);
	self.hitcontentsmaski = oldhitcontents;
	return trace_endcontentsi;
}

void
ncView::SetupView(void)
{
	setproperty(VF_DRAWENGINESBAR, (float)0);
	/* Let FTE render its Quake crosshair, controlled by the `crosshair` cvar. */
	if (m_viewmode == VIEWMODE_THIRDPERSON) {
		setproperty(VF_DRAWCROSSHAIR, (float)0);
	} else if (m_viewmode == VIEWMODE_SPECTATING || Client_IsSpectator((ncPlayer)pSeat->m_ePlayer)) {
		/* see spectatorhud_cvars.qc */
		setproperty(VF_DRAWCROSSHAIR, autocvar_cl_spectatorCrosshair ? (float)1 : (float)0);
	} else {
		setproperty(VF_DRAWCROSSHAIR, (float)1);
	}

	if (g_cheats == true) {
		setproperty(VF_DRAWWORLD, autocvar_r_skipWorld ? false : true);
	} else {
		setproperty(VF_DRAWWORLD, (float)1);
	}

	setproperty(VF_ACTIVESEAT, (float)m_iSeat);
	setproperty(VF_MIN, m_vecPosition);
	setproperty(VF_SIZE, m_vecSize);
	setproperty(VF_AFOV, m_flFieldOfView);
	setsensitivityscaler(m_flSensitivity);

	/* if yes, draw everything. */
	if (m_bDrawLocalPlayer) {
		setproperty(VF_VIEWENTITY, 0);
	} else {
		setproperty(VF_VIEWENTITY, m_viewTarget.entnum);
	}

	/* Nasty and we should implement that VF_UNDERWATER/FORCECONTENTS thing Spoike and I discussed */
	if (ncView_Contents(origin) & CONTENTBITS_FLUID) {
		//cvar_set("r_postprocshader", "waterwarp");
		//setproperty(VF_RT_SOURCECOLOUR, "waterwarp");
		//setproperty(VF_RT_DESTCOLOUR, "waterwarp", IMGFMT_R8G8B8A8, m_vecSize);
	} else {
		//cvar_set("r_postprocshader", "");
	}

	/* handle camera override */
	if (pSeat->m_flCameraTime > time || pSeat->m_flCameraTime == -1) {
		setproperty(VF_ORIGIN, pSeat->m_vecCameraOrigin);
		setproperty(VF_CL_VIEWANGLES, pSeat->m_vecCameraAngle);
		setproperty(VF_ANGLES, pSeat->m_vecCameraAngle);
	} else {
		setproperty(VF_ORIGIN, origin);
		//setproperty(VF_CL_VIEWANGLES, angles);
		setproperty(VF_ANGLES, angles);
		pSeat->m_flCameraTime = 0.0f;
	}

	/* the view may not have gotten the chance to set the client angle early on */
	/* honestly this could be handled a lot better, but I don't know of a more reliable solution right now */
	if (m_bSetClientAngle == true || cltime <= 0.5) {
		setproperty(VF_ANGLES, m_vecClientAngle);
		setproperty(VF_CL_VIEWANGLES, m_vecClientAngle);
		m_bSetClientAngle = false;
	}

	m_vecLastOrigin = origin;
}

void
ncView::RenderView(void)
{
	/* Bulwark: EX/Drive slow motion darkens the world but not players */
	setproperty(VF_DIM, GrooveSlowmo_DimAmount());
	renderscene();
}

void
ncView::SetDrawLocalPlayer(bool choice)
{
	m_bDrawLocalPlayer = choice;
}

void
ncView::StairSmooth(void)
{
	/* don't run this on anything going up or down... */
	if (fabs(m_viewTarget.groundentity.velocity[2]))
		return;

	/* handle stair stepping */
	if (GetViewMode() == VIEWMODE_FPS) {
		vector endpos = origin;

		/* Have we gone up since last frame? */
		if ((m_viewTarget.flags & FL_ONGROUND) && (endpos[2] - m_vecLastOrigin[2] > 0)) {
			endpos[2] = m_vecLastOrigin[2] += (frametime * 1000) * autocvar_cg_viewZSmoothingTime;

			if (endpos[2] > origin[2]) {
				endpos[2] = origin[2];
			}
			if (origin[2] - endpos[2] > autocvar_cg_viewZSmoothingMax) {
				endpos[2] = origin[2] - autocvar_cg_viewZSmoothingMax;
			}
		}

		// Teleport hack
		if (fabs(origin[2] - m_vecLastOrigin[2]) > 64) {
			endpos[2] = origin[2];
		}

		origin = endpos;
	}
}

void
ncView::SetViewPosition(vector new_pos)
{
	m_vecPosition = new_pos;
}

void
ncView::SetViewSize(vector new_size)
{
	m_vecSize = new_size;
}

void
ncView::SetViewTarget(ncEntity new_target)
{
	m_viewTarget = new_target;
}

void
ncView::SetCameraOrigin(vector new_origin)
{
	origin = new_origin;
}

void
ncView::SetCameraAngle(vector new_angle)
{
	angles = new_angle;
}

vector
ncView::GetCameraOrigin(void)
{
	return origin;
}

vector
ncView::GetCameraAngle(void)
{
	return angles;
}

void
ncView::SetClientAngle(vector new_angle)
{
	m_vecClientAngle = new_angle;
	m_bSetClientAngle = true;
}

void
ncView::SetViewMode(viewmode_t new_mode)
{
	m_viewmode = new_mode;
}

viewmode_t
ncView::GetViewMode(void)
{
	return m_viewmode;
}

void
ncView::SetSeatID(int new_id)
{
	m_iSeat = new_id;
}

void
ncView::SetClientOwner(ncClient new_owner)
{
	m_client = new_owner;
}

var float autocvar_cg_zoomInTime = 0.10f;
var float autocvar_cg_zoomOutTime = 0.12f;

void
ncView::SetAFOV(float new_fov)
{
	m_flFieldOfView = new_fov;
}

float
ncView::GetAFOV(void)
{
	return m_flFieldOfView;
}

void
ncView::SetSensitivity(float new_fov)
{
	m_flSensitivity = new_fov;
}

float
ncView::GetSensitivity(void)
{
	return m_flSensitivity;
}

vector
ncView::GetHUDCanvasPos(void)
{
	if (autocvar_cg_hudAspect <= 0) {
		return m_vecPosition;
	} else {
		return [m_vecPosition[0] + ((m_vecSize[0] / 2) - ((m_vecSize[1] * autocvar_cg_hudAspect) / 2)), m_vecPosition[1]];
	}
}

vector
ncView::GetHUDCanvasSize(void)
{
	if (autocvar_cg_hudAspect <= 0) {
		return m_vecSize;
	} else {
		return [m_vecSize[1] * autocvar_cg_hudAspect, m_vecSize[1]];
	}
}

float
ncView::GetViewWidth(void)
{
	return m_vecSize[0];
}

float
ncView::GetViewHeight(void)
{
	return m_vecSize[1];
}

void
ncView::AddPunchAngle(vector vecAdd)
{
	angles += vecAdd;
}

void
ncView::SetSoundScape(ncSoundScape newSoundScape)
{
	m_soundScape = newSoundScape;
}

ncSoundScape
ncView::GetSoundScape(void)
{
	return (m_soundScape);
}

void View_PreDraw();
void View_PostDraw();
void View_DrawViewModel();
void View_DebugViewModel(ncPlayer);

void
ncView::UpdateView(void)
{
	ncPlayer pl = (ncPlayer)m_viewTarget;
	ncPlayer cl = (ncPlayer)m_viewTarget;
	ncSpectator spec = (ncSpectator)m_viewTarget;
	entity c;

	clearscene();

	/* is a client attached to this view? */
	if (cl) {
		/* run preframe code on our viewtarget */
		cl.PreFrame();

		/* update our player seat info with predicted info */
		pSeat->m_vecPredictedOrigin = cl.origin;
		pSeat->m_flPredictedFlags = cl.flags;
		pSeat->m_vecPredictedVelocity = cl.velocity;
		pSeat->m_weaponAnimSequence = cl.m_weaponAnimSequence;
		pSeat->m_weaponAnimTime = cl.m_weaponAnimTime;

		/* A PLAYER_WEAPON update can arrive before the weapon entity's CSQC
		 * spawnfunc has installed its vtable. Do not cache fields from that
		 * half-constructed edict or retain the previous viewmodel. */
		if (cl.m_activeWeapon && !wasfreed(cl.m_activeWeapon)
			&& cl.m_activeWeapon._isWeapon && cl.m_activeWeapon.ClientFX) {
			pSeat->m_weaponModel = cl.m_activeWeapon.m_viewModel;
			pSeat->m_weaponClass = cl.m_activeWeapon.declclass;
			pSeat->m_weaponFireInfo = cl.m_activeWeapon.m_weaponLastFireInfo;
		} else {
			pSeat->m_weaponModel = 0;
			pSeat->m_weaponClass = "";
			pSeat->m_weaponFireInfo = "";
			/* Force a full bind when this weapon entity becomes ready. A newly
			 * spawned weapon can legitimately reuse the previous model index. */
			pSeat->m_iLastWeapon = 0;
		}

		SetCameraOrigin(cl.origin);

		/* this player will respawn, so null visual damage cues */
		if (Client_IsDead(cl)) {
			if (_m_bWasAlive == true) {
				pSeat->m_flDamageAlpha = 0.0f;
				pSeat->m_vecDamagePos = g_vec_null;
				pSeat->m_iDamageFlags = 0i;
				pSeat->m_flShakeFreq = 0.0f;
				pSeat->m_flShakeDuration = 0.0f;
				pSeat->m_flShakeTime = 0.0f;
				pSeat->m_flShakeAmp = 0.0f;
			}
			_m_bWasAlive = false;
		} else {
			_m_bWasAlive = true;
		}
	}

	/* put entities into the scene (and call their predraws */
	if (m_bDrawEntities) {
		addentities(MASK_ENGINE);
	}

	/* after predraws we can act upon their new positions */
	if (cl) {
	switch (GetViewMode()) {
	case VIEWMODE_FPS:
		if (Client_InIntermission()) {
			cl.UpdateIntermissionCam();
		} else {
			if (Client_IsDead(pl)) {
				SetAFOV(cvar("fov"));
				SetSensitivity(1.0f);
				pl.UpdateDeathcam();
			} else {
				/* Ease viewzoom instead of snapping, timed like Deadlock's
				 * weapon zoom (abilities.vdata m_cameraSequenceZoom: 0.10 s
				 * in, m_cameraSequenceUnZoom: 0.12 s out). */
				float zoomTarget = (pl.viewzoom > 0.0f) ? pl.viewzoom : 1.0f;
				if (pSeat->m_flViewZoomEased <= 0.0f) pSeat->m_flViewZoomEased = zoomTarget;
				float zoomDur = (zoomTarget < pSeat->m_flViewZoomEased) ? autocvar_cg_zoomInTime : autocvar_cg_zoomOutTime;
				float zoomStep = (zoomDur > 0.0f) ? bound(0.0f, clframetime * 3.0f / zoomDur, 1.0f) : 1.0f;
				pSeat->m_flViewZoomEased += (zoomTarget - pSeat->m_flViewZoomEased) * zoomStep;
				if (fabs(zoomTarget - pSeat->m_flViewZoomEased) < 0.002f) pSeat->m_flViewZoomEased = zoomTarget;
				float totalZoom = pSeat->m_flViewZoomEased;
				
				if (pl.viewzoom == 1.0f && pSeat->m_iZoomed == true) {
					pSeat->m_flZoomTime += clframetime;
				} else {
					pSeat->m_flZoomTime -= clframetime;
				}

				pSeat->m_flZoomTime = bound(0.0, pSeat->m_flZoomTime, 1.0f);
				totalZoom *= lerp(1.0f, 0.5, pSeat->m_flZoomTime);

				SetAFOV(cvar("fov") * totalZoom);
				SetSensitivity(totalZoom);
				cl.UpdateAliveCam();
				StairSmooth();
				View_DrawViewModel();
				_m_bWasAlive = true;
			}
		}
		break;
	case VIEWMODE_THIRDPERSON:
		break;
	case VIEWMODE_SPECTATING:
		spec = (ncSpectator)m_viewTarget;

		drawfill(m_vecPosition, m_vecSize, [0.1, 0.1, 0.15], 1.0f, 0);

		Spectator_UpdateChaseCam(spec);

		switch (spec.m_spectatingMode) {
		case SPECMODE_DEATHCAM:
			vector vecCamEnd;
			c = findfloat(world, ::entnum, spec.m_spectatingEntity);
#if 0
			vector deathAngle;
			vector vecCamStart = c.origin;
			float progression = time - spec.m_flLastSpecTargetChange;

			vecCamStart[2] += 16;
			vecCamStart += (v_right * 4);

			deathAngle[0] = bound(0, progression * 15.0f, 90.0f);
			deathAngle[1] = c.angles[1] + (progression * 22.5f);
			deathAngle[2] = 0.0f;

			makevectors(deathAngle);

			vecCamEnd = vecCamStart + (v_forward * -48) + [0,0,16] + (v_right * 4);
			traceline(vecCamStart, vecCamEnd, FALSE, m_viewTarget);

			SetCameraOrigin(trace_endpos + (v_forward * 5));
			SetCameraAngle(deathAngle);
			SetClientAngle(deathAngle);
#else
			vector vecCamStart = c.origin + [0,0,16];
			float tag = gettagindex(c, "ValveBiped.Bip01");
			vecCamStart = gettaginfo(c, tag);
			vecCamEnd = vecCamStart + (anglesToForward(GetCameraAngle()) * -128);
			other = world;
			traceline(vecCamStart, vecCamEnd, MOVE_OTHERONLY, m_viewTarget);
			SetCameraOrigin(trace_endpos);
			SetCameraAngle(view_angles);
#endif
			break;
		case SPECMODE_LOCKEDCHASE:
			c = findfloat(world, ::entnum, spec.m_spectatingEntity);
			if (Spectator_HasChaseTargetEntity(spec, c)) {
				view_angles = [0, ((ncPlayer)c).v_angle[1], 0];
			} else {
				view_angles = [0, view_angles[1], 0];
			}
		case SPECMODE_THIRDPERSON:
			c = findfloat(world, ::entnum, spec.m_spectatingEntity);
			if (!Spectator_HasChaseTargetEntity(spec, c)) {
				SetCameraOrigin(spec.origin + [0, 0, 16]);
				SetCameraAngle(view_angles);
				break;
			}

			SetCameraOrigin(Spectator_ChaseCamOrigin((ncPlayer)c, view_angles));
			SetCameraAngle(view_angles);
			break;
		case SPECMODE_FIRSTPERSON:
			c = findfloat(world, ::entnum, spec.m_spectatingEntity);

			if (Spectator_HasChaseTargetEntity(spec, c)) {
				ncPlayer bp = (ncPlayer)c;
				removeentity(c);

				/* still gliding in from the chase camera */
				if (pSeat->m_flSpecChase > 0) {
					vector glide = bp.v_angle - view_angles;
					glide[0] = fixAngleDelta(glide[0]);
					glide[1] = fixAngleDelta(glide[1]);
					glide = view_angles + glide * (1 - pSeat->m_flSpecChase);
					glide[2] = 0;
					SetCameraOrigin(Spectator_ChaseCamOrigin(bp, glide));
					SetCameraAngle(glide);
					break;
				}

				SetCameraOrigin(bp.GetEyePos());
				SetCameraAngle(bp.v_angle);
				SetAFOV(cvar("fov") * bp.viewzoom);

				/* 0 means world */
				if (spec.m_spectatingEntity) {
					c = findfloat(world, ::entnum, spec.m_spectatingEntity);

					/* we found them */
					if (c && c != spec) {
						ncPlayer ps = (ncPlayer)c;
						if (ps.health <= 0)
							pl.UpdateDeathcam();
						else
							View_DrawViewModel();
					}
				}
			}
			break;
		case SPECMODE_CHASEOVERVIEW:
			c = findfloat(world, ::entnum, spec.m_spectatingEntity);
			if (Spectator_HasChaseTargetEntity(spec, c)) {
				ncPlayer overviewPl = (ncPlayer)c;
				vector overviewAngles = [45, overviewPl.v_angle[1], 0];

				makevectors(overviewAngles);
				vector overviewStart = overviewPl.GetEyePos();
				vector overviewEnd = overviewStart + (v_forward * -128) + [0, 0, 64];

				traceline(overviewStart, overviewEnd, FALSE, overviewPl);
				SetCameraOrigin(trace_endpos);
				SetCameraAngle(overviewAngles);
			} else {
				SetCameraOrigin(spec.origin + [0, 0, 16]);
				SetCameraAngle(view_angles);
			}
			break;
		case SPECMODE_FREEOVERVIEW:
			SetCameraOrigin(pSeat->m_vecPredictedOrigin);
			SetCameraAngle(view_angles);
			break;
		default:
			SetCameraOrigin(cl.GetEyePos());
			SetCameraAngle(view_angles);
		}
		break;
	default:
		break;
	}

	View_DebugViewModel(pl);
	View_PreDraw();

	}

	/* prepare our scene properties */
	SetupView();

	/* properties are locked in place, run logic that depends on final values */
	if (m_bDrawEntities)
		addentities(MASK_GLOWS);

	SkyCamera_Setup(origin);

	if (cl)
		ncXRManager::UpdateView(m_viewTarget);

	/* render our frame */
	RenderView();
	Cross_DrawArc(m_vecPosition, m_vecSize);
	RenderTarget_Monitor_Update();

	/* all 2D operations happen after this point */
	for (entity b = world; (b = findfloat(b, ::isCSQC, 1));) {
		ncEntity pf = (ncEntity) b;

		if (pf.postdraw)
			pf.postdraw();
	}

	/* the blinding stuff */
	if (cl) {
		Fade_Update(m_vecPosition[0], m_vecPosition[1], m_vecSize[0], m_vecSize[1]);

		View_PostDraw();

		/* move this into ncClient methods */
		cl.PostFrame();
	}

	if (autocvar(r_showView, 0) == false)
		return;

	Font_DrawText(m_vecPosition + [8,8], "ncView Debug Information", FONT_CON);
	Font_DrawText(m_vecPosition + [8,20], sprintf("Seat: %i", m_iSeat), FONT_CON);
	Font_DrawText(m_vecPosition + [8,32], sprintf("FOV: %d", m_flFieldOfView), FONT_CON);
	Font_DrawText(m_vecPosition + [8,44], sprintf("Origin: %v", origin), FONT_CON);
	Font_DrawText(m_vecPosition + [8,56], sprintf("Angles: %v", angles), FONT_CON);
	Font_DrawText(m_vecPosition + [8,68], sprintf("View-Target: %d", num_for_edict(m_viewTarget)), FONT_CON);
	Font_DrawText(m_vecPosition + [8,80], sprintf("View-Mode: %d", m_viewmode), FONT_CON);

	if (!m_soundScape)
		return;

	m_soundScape.DebugDraw();
}
