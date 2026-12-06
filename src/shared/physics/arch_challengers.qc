/*
 * Archstiletto: challengers pass through each other but still collide with
 * the boss, the world and brush entities.
 *
 * FTE lets A collide with B only when A.dimension_hit & B.dimension_solid.
 * Challengers are solid in bit ARCH_CHALLENGER_DIM alone and never hit that
 * bit; the boss and everything else keep the engine default of all bits, so
 * they still stop on challengers and challengers still stop on them. Bit 1
 * stays in dimension_hit: CSQC treats engine-networked brush entities as
 * solid in that bit only.
 *
 * Both VMs apply it every frame: the server for the real move, the client so
 * prediction against other challengers agrees with it. Challenger traces
 * (melee sweeps, probes) also pass through teammates. Parallel Play owns the
 * dimension masks, so this stays out of its way.
 */
#define ARCH_CHALLENGER_DIM 128

void
ArchChallengers_UpdateCollision(entity e)
{
	ncPlayer pl = (ncPlayer)e;

	if (!pl || !pl._isPlayer) {
		return;
	}
	if (serverinfo.GetString("mode") != "archstiletto") {
		return;
	}
	if (serverinfo.GetInteger("parallel_play") != 0) {
		return;
	}

	if (pl.GetDefFloat("stiletto_arch_boss") > 0.0f) {
		/* Only undo our own mask, e.g. a challenger rotated into the boss. */
		if (pl.dimension_solid == ARCH_CHALLENGER_DIM) {
			pl.dimension_solid = 255;
			pl.dimension_hit = 255;
		}
		return;
	}

	pl.dimension_solid = ARCH_CHALLENGER_DIM;
	pl.dimension_hit = 255 - ARCH_CHALLENGER_DIM;
}
