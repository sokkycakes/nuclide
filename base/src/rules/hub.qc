/* Stiletto Online Hub ruleset (progs/hub.dat).
 *
 * Runs locally on hub_lounge.bsp:
 * - Peaceful open-top diorama concourse by default (no lethal damage)
 * - Deadlock-Hideout-style Sparring Pit volume (x 288..928, y -320..320)
 *   setting *hub_sparring userinfo for seamless top-down <-> FPS transition
 * - Fast-travel warps (cmd hub_warp <zone>) and 10 Hz local avatar sync to
 *   bulwark-engine's cl_hub.c (hub_pub_local). */

#define HUB_SPAR_MIN_X 288.0f
#define HUB_SPAR_MAX_X 928.0f
#define HUB_SPAR_MIN_Y -320.0f
#define HUB_SPAR_MAX_Y 320.0f
#define HUB_SPAR_MIN_Z -16.0f
#define HUB_SPAR_MAX_Z 256.0f

var float g_hubNextPub;
var string g_hubSeatCab;
var int    g_hubSeatIdx;
var vector g_hubSeatPos;
var float  g_hubSeatYaw;

static vector
Hub_CabinetCenter(string cabId)
{
	switch (strtolower(cabId)) {
	case "cab_01": return [-672, -288, 0];
	case "cab_02": return [-672,  -96, 0];
	case "cab_03": return [-672,   96, 0];
	case "cab_04": return [-672,  288, 0];
	case "cab_05": return [-352, -288, 0];
	case "cab_06": return [-352,  -96, 0];
	case "cab_07": return [-352,   96, 0];
	case "cab_08": return [-352,  288, 0];
	default:       return [-512,    0, 0];
	}
}

static vector
Hub_CabinetSeatOrigin(string cabId, int seat, float dist)
{
	vector c = Hub_CabinetCenter(cabId);
	/* Seat 0 sits on the east side facing west (180); seat 1 sits on the west side facing east (0). */
	float ox = (seat == 0i) ? dist : -dist;
	return [c[0] + ox, c[1], 40.0f];
}

static float
Hub_CabinetSeatYaw(int seat)
{
	return (seat == 0i) ? 180.0f : 0.0f;
}

static bool
Hub_InSparringBounds(vector org)
{
	return (org[0] >= HUB_SPAR_MIN_X && org[0] <= HUB_SPAR_MAX_X &&
	        org[1] >= HUB_SPAR_MIN_Y && org[1] <= HUB_SPAR_MAX_Y &&
	        org[2] >= HUB_SPAR_MIN_Z && org[2] <= HUB_SPAR_MAX_Z);
}

static vector
Hub_ZoneOrigin(string zone)
{
	switch (strtolower(zone)) {
	case "cabinets": return [-512, 0, 40];
	case "servers":  return [0, 620, 40];
	case "sparring": return [440, 0, 40];
	case "clubs":    return [-208, -680, 40];
	case "private":  return [208, -680, 40];
	default:         return [0, 0, 40];
	}
}

static float
Hub_ZoneYaw(string zone)
{
	switch (strtolower(zone)) {
	case "cabinets": return 180.0f;
	case "servers":  return 90.0f;
	case "sparring": return 0.0f;
	case "clubs":    return 270.0f;
	case "private":  return 270.0f;
	default:         return 180.0f;
	}
}

static void
Hub_PlayerSpawn(entity pl)
{
	if (teams.Valid((int)pl.team) == false) {
		ents.Input(pl, "SetTeam", "1", pl);
	}
	string heroID = Hero_ResolveSpawnHero(pl);
	ents.ChangeToClass(pl, heroID);
	game.TeleportToSpawn(pl);
	userinfo.SetFloat(pl, "*hub_sparring", 0);
	userinfo.SetString(pl, "*hub_seated", "");
	g_hubSeatCab = "";
}

void
CodeCallback_Precaches(void)
{
	Util_SharedPrecaches();
}

void
CodeCallback_StartGameType(void)
{
	game.SetSpawnPoint("info_player_deathmatch");
	serverinfo.SetString("team_1", "Stiletto");
	serverinfo.SetString("hub_mode", "1");
	serverinfo.SetString("g_gametype", "hub");
	Hero_RegisterRoster(1);
	Hero_SetPolicy(HEROSWAP_ATSPAWN, HEROCOMP_DUPLICATES);
	Util_RemoveAllMonsters();
	g_hubNextPub = 0.0f;
}

void
CodeCallback_PlayerSpawn(entity pl)
{
	Hub_PlayerSpawn(pl);
}

bool
CodeCallback_PlayerRequestRespawn(entity pl)
{
	Hub_PlayerSpawn(pl);
	return (true);
}

void
CodeCallback_PlayerDamage(entity victim, entity inflictor, entity attacker)
{
	/* Keep players alive in the peaceful Hub & local sparring pit. */
	if (victim.health < 25) {
		victim.health = 100;
	}
}

void
CodeCallback_FrameStart(void)
{
	bool doPub = (time >= g_hubNextPub);
	if (doPub) {
		g_hubNextPub = time + 0.08f;
	}

	for (entity pl = world; (pl = next.Player(pl));) {
		if (clienttype(pl) != CLIENTTYPE_REAL) {
			continue;
		}
		bool inPit = Hub_InSparringBounds(pl.origin);
		float prevPit = userinfo.GetFloat(pl, "*hub_sparring");
		if (inPit && prevPit == 0) {
			userinfo.SetFloat(pl, "*hub_sparring", 1);
			pl.health = 100;
		} else if (!inPit && prevPit != 0) {
			userinfo.SetFloat(pl, "*hub_sparring", 0);
			pl.health = 100;
		}

		bool isSeated = (g_hubSeatCab != "");
		if (isSeated) {
			/* Keep seated player pinned horizontally at the cabinet seat facing the screen,
			 * while letting gravity settle their crouched posture naturally on the floor. */
			vector dxy = [pl.origin[0] - g_hubSeatPos[0], pl.origin[1] - g_hubSeatPos[1], 0];
			if (vlen(dxy) > 4.0f) {
				setorigin(pl, [g_hubSeatPos[0], g_hubSeatPos[1], pl.origin[2]]);
			}
			pl.velocity[0] = 0;
			pl.velocity[1] = 0;
			pl.angles = [0, g_hubSeatYaw, 0];
		}

		if (doPub) {
			int fl = 0i;
			if (pl.maxs[2] < 24 || isSeated)
				fl |= 1i;
			if (!(pl.flags & FL_ONGROUND) && !isSeated)
				fl |= 2i;
			if (inPit)
				fl |= 4i;
			if (isSeated)
				fl |= 16i;
			float spd = isSeated ? 0.0f : vlen([pl.velocity[0], pl.velocity[1], 0]);
			float pubYaw = isSeated ? g_hubSeatYaw : pl.angles[1];
			string p1 = sprintf("hub_pub_local %.1f %.1f %.1f %.1f %.1f ",
			                    pl.origin[0], pl.origin[1], pl.origin[2],
			                    pubYaw, pl.v_angle[0]);
			string p2 = sprintf("%.1f %.1f %.1f %.1f %i none\n",
			                    pl.velocity[0], pl.velocity[1], pl.velocity[2],
			                    spd, fl);
			stuffcmd(pl, strcat(p1, p2));
		}
	}
}

bool
CodeCallback_ClientCommand(entity pl, string cmd)
{
	int argc = (int)tokenize(cmd);
	string verb = argv(0);

	if (verb == "hub_seat" && argc >= 2i) {
		string cabId = argv(1);
		int seat = (argc >= 3i && stoi(argv(2)) != 0i) ? 1i : 0i;
		g_hubSeatCab = cabId;
		g_hubSeatIdx = seat;
		g_hubSeatPos = Hub_CabinetSeatOrigin(cabId, seat, 56.0f);
		g_hubSeatYaw = Hub_CabinetSeatYaw(seat);
		setorigin(pl, g_hubSeatPos);
		pl.velocity = [0, 0, 0];
		pl.angles = [0, g_hubSeatYaw, 0];
		pl.v_angle = [0, g_hubSeatYaw, 0];
		pl.fixangle = 1;
		userinfo.SetString(pl, "*hub_seated", sprintf("%s:%i", cabId, seat));
		userinfo.SetFloat(pl, "*hub_sparring", 0);
		return (true);
	}

	if (verb == "hub_unseat") {
		if (g_hubSeatCab != "") {
			vector exitPos = Hub_CabinetSeatOrigin(g_hubSeatCab, g_hubSeatIdx, 76.0f);
			setorigin(pl, exitPos);
			pl.velocity = [0, 0, 0];
		}
		g_hubSeatCab = "";
		userinfo.SetString(pl, "*hub_seated", "");
		return (true);
	}

	if (verb == "hub_warp") {
		string zone = argv(1);
		vector pos = Hub_ZoneOrigin(zone);
		float yaw = Hub_ZoneYaw(zone);
		g_hubSeatCab = "";
		userinfo.SetString(pl, "*hub_seated", "");
		setorigin(pl, pos);
		pl.velocity = [0, 0, 0];
		pl.angles = [0, yaw, 0];
		pl.v_angle = [0, yaw, 0];
		pl.fixangle = 1;
		return (true);
	}

	if (verb == "selecthero" && argc >= 2i) {
		string wanted = argv(1);
		if (Hero_TrySelect(pl, wanted)) {
			vector savedOrg = pl.origin;
			vector savedAng = pl.angles;
			Hub_PlayerSpawn(pl);
			setorigin(pl, savedOrg);
			pl.angles = savedAng;
			pl.fixangle = 1;
			return (true);
		}
	}

	return (false);
}
