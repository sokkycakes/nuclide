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

typedef enumflags
{
	SPECFL_ORIGIN,
	SPECFL_VELOCITY,
	SPECFL_TARGET,
	SPECFL_MODE,
	SPECFL_FLAGS,
	SPECFL_TYPE,
} ncSpectatorFlags_t;



#ifdef CLIENT
string g_specmodes[] = {
	"Death Cam",
	"Locked Chase Cam",
	"Chase Cam",
	"Free Cam",
	"Player View",
	"Free Overview",
	"Chase Overview"
};
#endif

enumflags
{
	SPECFLAG_MODE_RELEASED,
	SPECFLAG_TARGET_RELEASED,
};

/* client impulses relayed through input_impulse (see entry.qc) */
#define IMPULSE_SPEC_NEXT	210
#define IMPULSE_SPEC_PREV	211
#define IMPULSE_SPEC_PLAYERVIEW	212	/* zoomed all the way in */
#define IMPULSE_SPEC_CHASE	213	/* zoomed out of the player view */
/* toggle the free camera; the chase zoom step (0-5) is added on top so the
 * free camera starts where the chase camera was */
#define IMPULSE_SPEC_FREE	214

#define SPEC_KEY_FREECAM	99	/* C, Deadlock's default */

/* Deadlock's observer camera, see docs/spectator-camera.md. The distances are
 * for a Deadlock-sized hero and get scaled by ncPlayer::ThirdPersonCameraScale. */
#define SPEC_DOLLY_STEPS	5		/* zoom steps past the player view */
#define SPEC_CHASE_DIST_MIN	80		/* distance at step 1 */
#define SPEC_CHASE_DIST_MAX	330		/* distance at the last step */
#define SPEC_CHASE_PIVOT_MIN	0.75	/* of the pivot height, at step 1 */
#define SPEC_CHASE_NEARBACK	10		/* the wall trace starts here */
#define SPEC_EASE_ACCEL		20		/* zoom and player view blend */
#define SPEC_FREE_SPEED		600
#define SPEC_FREE_ACCEL		5
#define SPEC_FREE_FRICTION	4

/** Distance behind the pivot at a (fractional) zoom step, for a Deadlock-sized hero. */
float Spectator_ChaseDistance(float dollyStep);
/** Moves a spectator's free camera by one input frame. */
void Spectator_FreeMove(entity spectator);

/** True when target is an alive in-game ncPlayer (not an observer or round-spectator). */
bool Spectator_TargetIsPlayablePlayer(entity target);
/** True when target matches the spectator's server-chosen chase slot and is drawable. */
bool Spectator_HasChaseTargetEntity(entity spec, entity target);
bool Spectator_IsValidChaseTarget(entity spectator, entity target);

/** This entity class represents every spectator client.

These types of clients are not meant to interfere with the gameplay,
they are merely observers.

ncPlayer is a sub-class which has the ability to interact with games.

When clients connect via the `spectate` command, they will findthemselves
of type ncSpectator.

@ingroup baseclass
*/
class
ncSpectator:ncClient
{
public:
	void ncSpectator(void);

	/* overrides */
	virtual void ProcessInput(void);
	virtual void PreFrame(void);
	virtual void PostFrame(void);
	virtual bool IsFakeSpectator(void);
	virtual bool IsRealSpectator(void);
	virtual bool IsDead(void);
	virtual bool IsPlayer(void);
	virtual void SharedInputFrame(void);

	/** Call to spectate the next spectating target. */
	virtual void InputNext(void);
	/** Call to spectate the previous player target. */
	virtual void InputPrevious(void);
	/** Call to change the spectating mode. */
	virtual void InputMode(void);
	/** Call to cycle spectating mode backward. */
	virtual void InputModePrevious(void);
	/** Call to switch between the free camera and following a player. */
	virtual void InputToggleFree(float dollyStep);
	/** Call to forcefully un-spectate a thing. */
	nonvirtual void Unspectate(void);
	virtual void OnRemoveEntity(void);
	virtual void Respawn(void);

	/** Re-teleport to the target we're spectating. 
	Called once by InputNext/Previous. */
	virtual void WarpToTarget(void);

	nonvirtual bool IsValidChaseTarget(entity target);

	/** Called every frame to track with our target player. */
	virtual void SpectatorTrackPlayer(void);

#ifdef CLIENT
	virtual void ClientInputFrame(void);
	virtual void ReceiveEntity(float,float);
	virtual float predraw(void);
#endif
	
#ifdef SERVER
	virtual void Save(float);
	virtual void Restore(string,string);
	virtual void EvaluateEntity(void);
	virtual float SendEntity(entity,float);
	virtual void ServerInputFrame(void);

	nonvirtual void SpectatorDeathcam(ncRenderableEntity, ncEntity, float);
#endif

private:
	NETWORKED_FLOAT(m_spectatingEntity)
	NETWORKED_FLOAT(m_spectatingFlags)
	ncSpectatorMode_t m_spectatingMode; ncSpectatorMode_t m_spectatingMode_net;
	float m_flDeathCam;
	float m_flLastSpecTargetChange;
	vector spec_org;
	float m_spectatingLast;	/* who we followed before the free camera */
	int sequence;
};

#ifdef CLIENT
void Spectator_ReadEntity(float new);
#endif
