/* Juliet orb hum: spawns real charged orbs next to the first client and logs
 * their lifetimes, so a capture of the client's mixed audio can be lined up
 * against them. Insert before #endlist in base/src/server/progs.src.
 * Prints JOH_SPAWN / JOH_GONE / JOH_DONE with server time. */
float johStart;
int johStage;
ncProjectile johWall, johFull;
bool johWallGone, johFullGone;

static vector
JOH_WallDir(vector from)
{
	/* Pick the yaw with the closest wall, so the orb has to hit it. */
	float bestYaw = 0, bestFrac = 2;
	for (float yaw = 0; yaw < 360; yaw += 15) {
		makevectors([0, yaw, 0]);
		traceline(from, from + v_forward * 800, MOVE_NOMONSTERS, world);
		if (trace_fraction < bestFrac && trace_fraction > 0.2) {
			bestFrac = trace_fraction;
			bestYaw = yaw;
		}
	}
	print(sprintf("JOH_WALL yaw=%g dist=%g\n", bestYaw, bestFrac * 800));
	return [0, bestYaw, 0];
}

static vector
JOH_OpenDir(vector from)
{
	float bestYaw = 0, bestFrac = -1;
	for (float yaw = 0; yaw < 360; yaw += 15) {
		makevectors([0, yaw, 0]);
		traceline(from, from + v_forward * 800, MOVE_NOMONSTERS, world);
		if (trace_fraction > bestFrac) {
			bestFrac = trace_fraction;
			bestYaw = yaw;
		}
	}
	return [0, bestYaw, 0];
}

__wrap void StartFrame(void)
{
	prior();
	if (!johStart && time > 1 && time < 1.1) print(sprintf("JOH_ALIVE t=%g\n", time));
	entity pl = findflags(world, ::flags, FL_CLIENT);
	if (!pl) return;
	if (!johStart) {
		if (time < 4) return;
		johStart = time;
		precache.Sound("weapon_juliet.orb_hum");
		print(sprintf("JOH_START t=%g\n", time));
	}
	float t = time - johStart;
	vector from = pl.origin + '0 0 24';

	if (johStage == 0 && t >= 2) {
		johStage = 1;
		vector a = JOH_WallDir(from);
		johWall = ncProjectile_SpawnDefAtPosition("projectile_juliet_near", (ncActor)pl, from, a);
		print(sprintf("JOH_SPAWN wall t=%g\n", time - johStart));
	}
	if (johStage == 1 && t >= 6) {
		johStage = 2;
		vector b = JOH_OpenDir(from);
		johFull = ncProjectile_SpawnDefAtPosition("projectile_juliet_full", (ncActor)pl, from, b);
		print(sprintf("JOH_SPAWN full t=%g\n", time - johStart));
	}
	if (johWall && !johWallGone && (wasfreed(johWall) || johWall.removed)) {
		johWallGone = true;
		print(sprintf("JOH_GONE wall t=%g\n", time - johStart));
	}
	if (johFull && !johFullGone && (wasfreed(johFull) || johFull.removed)) {
		johFullGone = true;
		print(sprintf("JOH_GONE full t=%g\n", time - johStart));
	}
	if (johStage == 2 && t >= 14) {
		johStage = 3;
		print(sprintf("JOH_DONE t=%g\n", time - johStart));
	}
}
