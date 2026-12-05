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
Spawn_ObserverCam

Find a spawnpoint for spectators and set origin and angle of the 'pl' target.
=================
*/
void
Spawn_ObserverCam(ncPlayer pl)
{
	entity eTarget;
	entity eCamera = find(world, ::classname, "trigger_camera");

	if (eCamera) {
		pl.origin = eCamera.origin;
		
		if (eCamera.target) {
			eTarget = find(world, ::targetname, eCamera.target);
			if (eTarget) {
				pl.angles = vectoangles(eTarget.origin - eCamera.origin);
				//pl.angles[0] *= -1;
			}
		}
	} else {
		/* can't find a camera? CS chooses to pick a spawnpoint instead */
		eCamera = find (world, ::classname, "info_player_start");
		
		if (eCamera) {
			pl.origin = eCamera.origin;
			pl.angles = eCamera.angles;
		}
	}

	Client_FixAngle(pl, pl.angles);
	setorigin(pl, pl.origin);
	pl.SendFlags |= (PLAYER_ORIGIN | PLAYER_ANGLES);
}

/*
=================
Spawn_PlayerRange

Returns how close the closest player is to any given spot.
=================
*/
float Spawn_PlayerRange(entity spot) {
	entity pl;
	float bestdist;
	float dist;

	bestdist = 9999999;

	for (pl = world; (pl = next.Player(pl));) {
		if (pl->health <= 0) {
			continue;
		}
		dist = vlen(spot.origin - pl.origin);
		if (dist < bestdist) {
			bestdist = dist;
		}
	}

	for (pl = world; (pl = findfloat(pl, takedamage, DAMAGE_AIM));) {
		if (pl->health <= 0) {
			continue;
		}
		dist = vlen(spot.origin - pl.origin);
		if (dist < bestdist) {
			bestdist = dist;
		}
	}

	return bestdist;
}

/*
=================
Spawn_CountClass
=================
*/
static float
Spawn_CountClass(string cname)
{
	float count = 0;

	for (entity e = world; (e = find(e, ::classname, cname));) {
		count++;
	}

	return count;
}

/*
=================
Spawn_SelectRandom

Return a point in the map that's both 'random' and also not too close to any
living player.
=================
*/
entity Spawn_SelectRandom(string cname) 
{
	static entity lastspot;
	entity spot = world;

	float max = Spawn_CountClass(cname);

	if (max <= 0) {
		return __NULL__;
	}

	/* random(1, max) converted to int overwhelmingly selected 1 on a two-point
	 * map, so the first authored point (duel_alley's red side) won nearly every
	 * time. Pick a zero-based integer explicitly, then walk to that entity. */
	int selected = (int)floor(random(0.0f, max));
	for (int i = 0; i <= selected; i++) {
		spot = find(spot, ::classname, cname);
	}

	if (spot == __NULL__) {
		spot = find(world, ::classname, cname);
	}

	entity firstspot = spot;
	do {
		if (spot) {
			if (Spawn_PlayerRange(spot) > 128) {
				if (spot.origin == [0,0,0]) {
					spot = find(spot, ::classname, cname);
					continue;
				}
				lastspot = spot;
				return spot;
			}
		}
		spot = find(spot, ::classname, cname);
	} while (spot != firstspot);

	if (!spot) {
		return __NULL__;
	}

	/* everyone is clustered; use the last random pick anyway */
	lastspot = spot;
	return spot;
}

/* When teams 1 and 2 intentionally share one two-point spawn classname (the
 * duel setup), bind team 1 to the first authored point and team 2 to the
 * second. This keeps opposite duel slots on opposite map sides without making
 * explicit classname teleports/freeplay deterministic. */
static entity
Spawn_SelectTeamPair(entity targetEnt, string cname)
{
	int teamNum = (int)targetEnt.team;
	entity spot = world;

	if (teamNum < 1i || teamNum > 2i) {
		return (__NULL__);
	}

	if (Spawn_CountClass(cname) != 2.0f) {
		return (__NULL__);
	}

	if (teams.SpawnPoint(1i) != cname || teams.SpawnPoint(2i) != cname) {
		return (__NULL__);
	}

	for (int i = 0i; i < teamNum; i++) {
		spot = find(spot, ::classname, cname);
	}

	return (spot);
}

/*
=================
Spawn_SendAngles
=================
*/
static void
Spawn_SendAngles(entity targetEnt, entity spawnPoint)
{
	WriteByte(MSG_MULTICAST, SVC_CGAMEPACKET);
	WriteByte(MSG_MULTICAST, EV_ANGLE);
	WriteFloat(MSG_MULTICAST, spawnPoint.angles[0]);
	WriteFloat(MSG_MULTICAST, spawnPoint.angles[1]);
	WriteFloat(MSG_MULTICAST, spawnPoint.angles[2]);
	msg_entity = targetEnt;
	multicast([0,0,0], MULTICAST_ONE_R);
}

/*
=================
Spawn_PlaceAtSpot

Move the player to a spawn entity or a nearby floor slot. Never stack players
vertically or commit an occupied/startsolid position.
=================
*/
/* Source spawn points (info_player_teamspawn) sit at the player's feet;
 * Nuclide's own sit at the hull centre. Set while placing at those. */
static float g_spawnFeetOrigin;

bool
Spawn_PlaceAtSpot(entity targetEnt, entity spawnPoint)
{
	vector testorg;
	vector offset;
	float radius;
	int direction;

	if (!spawnPoint) {
		return (false);
	}

	/* An intermission point is an authored camera, often suspended in the air.
	 * Observers must retain its exact pose instead of searching for a floor. */
	if (spawnPoint.classname == "info_intermission" && is.Client(targetEnt)) {
		ncSpectator observer = (ncSpectator)targetEnt;
		if (observer.IsFakeSpectator() || observer.IsRealSpectator()) {
			observer.Unspectate();
			targetEnt.velocity = g_vec_null;
			targetEnt.angles = spawnPoint.angles;
			targetEnt.v_angle = spawnPoint.angles;
			setorigin(targetEnt, spawnPoint.origin);
			targetEnt.SendFlags |= (PLAYER_ORIGIN | PLAYER_ANGLES | PLAYER_VELOCITY | PLAYER_SPECTATE);
			Spawn_SendAngles(targetEnt, spawnPoint);
			return (true);
		}
	}

	/* Slot 0 is the authored origin. If it is occupied, try three horizontal
	 * rings around the same anchor. The 48-unit spacing exceeds the normal
	 * 32-unit hull width, so successful slots cannot overlap another player. */
	for (int i = 0; i < 25; i++) {
		offset = g_vec_null;

		if (i > 0) {
			radius = 48.0f * (float)(((i - 1) / 8) + 1);
			direction = (i - 1) % 8;

			switch (direction) {
			case 0: offset = [ 1.0f,  0.0f, 0.0f] * radius; break;
			case 1: offset = [-1.0f,  0.0f, 0.0f] * radius; break;
			case 2: offset = [ 0.0f,  1.0f, 0.0f] * radius; break;
			case 3: offset = [ 0.0f, -1.0f, 0.0f] * radius; break;
			case 4: offset = [ 0.7071f,  0.7071f, 0.0f] * radius; break;
			case 5: offset = [-0.7071f,  0.7071f, 0.0f] * radius; break;
			case 6: offset = [ 0.7071f, -0.7071f, 0.0f] * radius; break;
			case 7: offset = [-0.7071f, -0.7071f, 0.0f] * radius; break;
			}
		}

		testorg = spawnPoint.origin + offset;

		if (g_spawnFeetOrigin) {
			testorg[2] += 1.0f - targetEnt.mins[2];
		}

		tracebox(testorg, targetEnt.mins, targetEnt.maxs, testorg, MOVE_NORMAL, targetEnt);

		/* Occupied by a player, world brush, or any other solid: try another
		 * horizontal slot. Do not nudge upward onto the blocker. */
		if (trace_startsolid) {
			continue;
		}

		/* An offset slot must have walkable support close below it. This avoids
		 * moving a spawn sideways through a wall or out over a ledge. The authored
		 * origin is checked too, which rejects malformed floating spawn points. */
		tracebox(testorg, targetEnt.mins, targetEnt.maxs,
			testorg - [0.0f, 0.0f, 64.0f], MOVE_NORMAL, targetEnt);

		if (trace_startsolid || trace_fraction >= 1.0f || trace_plane_normal[2] < 0.7f) {
			continue;
		}

		/* A player is not valid floor support; accepting it would recreate the
		 * same vertical stack at a nearby slot. */
		if (trace_ent && (trace_ent.flags & FL_CLIENT)) {
			continue;
		}

		testorg = trace_endpos;
		targetEnt.origin = testorg;
		targetEnt.angles = spawnPoint.angles;
		setorigin(targetEnt, testorg);
		/* MakePlayer() often sets SendFlags=UPDATE_ALL before teleport. A full
		 * CSQC update can leave with origin still at 0/death; after placement, force
		 * origin+angles so observers are not stuck at world origin until movement. */
		targetEnt.SendFlags |= (PLAYER_ORIGIN | PLAYER_ANGLES);
		Spawn_SendAngles(targetEnt, spawnPoint);
		return (true);
	}

	return (false);
}

/*
=================
Spawn_TryClassname
=================
*/
static bool
Spawn_TryClassname(entity targetEnt, string cname, bool preferTeamPair)
{
	entity spawnPoint = __NULL__;

	if (!STRING_SET(cname)) {
		return (false);
	}

	if (Spawn_CountClass(cname) <= 0) {
		return (false);
	}

	if (preferTeamPair) {
		spawnPoint = Spawn_SelectTeamPair(targetEnt, cname);
	}

	if (!spawnPoint) {
		spawnPoint = Spawn_SelectRandom(cname);
	}

	if (!spawnPoint) {
		return (false);
	}

	if (spawnPoint && Spawn_PlaceAtSpot(targetEnt, spawnPoint)) {
		return (true);
	}

	/* The randomly selected anchor can be boxed in even when another point of
	 * the same class has a free slot. Try every remaining authored spawn before
	 * falling back to a different spawn class. */
	for (entity alternate = world;
		(alternate = find(alternate, ::classname, cname));) {
		if (alternate == spawnPoint) {
			continue;
		}

		if (Spawn_PlaceAtSpot(targetEnt, alternate)) {
			return (true);
		}
	}

	return (false);
}

static bool
Spawn_TryFallbackChain(entity targetEnt)
{
	/* intermission / observer fallbacks before generic player starts */
	if (Spawn_TryClassname(targetEnt, "info_intermission", false)) {
		return (true);
	}

	if (Spawn_TryClassname(targetEnt, "info_player_deathmatch", false)) {
		return (true);
	}

	if (Spawn_TryClassname(targetEnt, "info_player_coop", false)) {
		return (true);
	}

	if (Spawn_TryClassname(targetEnt, "info_player_start", false)) {
		return (true);
	}

	/* Source / TF2 maps (arch_crux_test) only carry team spawns */
	g_spawnFeetOrigin = true;
	if (Spawn_TryClassname(targetEnt, "info_player_teamspawn", false)) {
		g_spawnFeetOrigin = false;
		return (true);
	}
	g_spawnFeetOrigin = false;

	/* trigger_camera (with target look-at) or a lone info_player_start */
	Spawn_ObserverCam((ncPlayer)targetEnt);
	if (vlen(targetEnt.origin) > 0.1) {
		return (true);
	}

	return (false);
}

void
Spawn_TeleportToSpawn(entity targetEnt)
{
	string desiredSpawn = teams.SpawnPoint((int)targetEnt.team);

	/* singleplayer landmark transitions */
	if (STRING_SET(startspot)) {
		targetEnt.origin = Landmark_GetSpot();
		setorigin_safe(targetEnt, targetEnt.origin);
		targetEnt.SendFlags |= (PLAYER_ORIGIN | PLAYER_ANGLES);
		return;
	}

	if (Spawn_TryClassname(targetEnt, desiredSpawn, true)) {
		return;
	}

	/* ruleset spawn classname missing or not on map — try the usual fallbacks */
	if (Spawn_TryFallbackChain(targetEnt)) {
		return;
	}

	print("^1Error: no player spawn points found on this map.\n");

	/* rather than drop the player into the void forever, let them fly
	 * around the map they asked for */
	if (is.Player(targetEnt)) {
		centerprint(targetEnt, "This map has no player spawn points.\nFlying (noclip) so you can look around.");
		targetEnt.movetype = MOVETYPE_NOCLIP;
		targetEnt.velocity = [0,0,0];
	}
}

bool
Spawn_TeleportToClassname(entity targetEnt, string cname)
{
	if (Spawn_TryClassname(targetEnt, cname, false)) {
		return (true);
	}

	return (Spawn_TryFallbackChain(targetEnt));
}

void
Spawn_RepositionPlayersAtOrigin(void)
{
	for (entity pl = world; (pl = next.Player(pl));) {
		if (vlen(pl.origin) < 1.0) {
			Spawn_TeleportToSpawn(pl);
		}
	}
}
