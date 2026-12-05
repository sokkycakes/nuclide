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

/*
=================
Predict_EntityUpdate

We're part way through parsing new player data.
Propagate our pmove state to whatever the current frame before its stomped on 
(so any non-networked state updates locally).
=================
*/
void
Predict_EntityUpdate(ncPlayer pl, float new)
{
	/* people expect a static camera when paused */
	if (Util_IsPaused())
		return;

	/* Class-setup only on first appearance. Do NOT re-run on !is.Player(pl):
	 * IsPlayer() is virtual on the Client→Spectator→Player hierarchy that already
	 * had FTEQCC virtual-dispatch failures (ReceiveEntity). A false negative here
	 * called Util_ChangeClass on later deltas that omit PLAYER_ORIGIN, wiping the
	 * remote back to world origin until they move. Gate on the networked bool. */
	if (new || !pl._isPlayer) {
		Util_ChangeClass(pl, "player");
		pl._isPlayer = true;

		/* is this **us** ? */
		if (pl.entnum == player_localnum + 1) {
			/* this will prevent the client-game from running its own physics between updates */
			pl.customphysics = Empty;
		} else {
			/* Remote players are network snapshots, not client-side missiles.
			 * ncPlayer::predraw may perform a bounded visual extrapolation, but
			 * engine physics must never advance the
			 * collision entity between snapshots. */
			pl.solid = SOLID_SLIDEBOX;
			pl.movetype = MOVETYPE_FLY;
			pl.customphysics = Empty;
		}

		pl.Physics_SetViewParms();
		pl.drawmask = MASK_ENGINE;
		return;
	}

	/* Remotes: keep the authoritative clip linked without enabling engine-side
	 * movement. A blocked server player can retain attempted velocity; allowing
	 * MOVETYPE_FLY to integrate that velocity makes observers see the player fly
	 * away until a later origin delta snaps them back. */
	/* FTE's player_localentnum follows native chase cameras. Input belongs to
	 * our client slot even while that global names another player. During
	 * playback even the recorder's slot must remain a network snapshot. */
	if (isdemo() || pl.entnum != player_localnum + 1) {
		if (pl.solid != SOLID_NOT) {
			pl.solid = SOLID_SLIDEBOX;
			pl.movetype = MOVETYPE_FLY;
			setsize(pl, pl.mins, pl.maxs);
		}
		pl.customphysics = Empty;
		return;
	}

	/* this is us, so we know about this clients' input_ fields */
	/* run the player physics from the last approved servercommandframe to the current one */
	for (int i = pl.sequence+1; i <= servercommandframe; i++) {
		/* ...maybe the input state is too old? */
		if (!getinputstate(i)) {
			break;
		}
		input_sequence = i;
		pl.Physics_Run();
	}
}
