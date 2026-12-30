# Deadlock VFX port

Deadlock weapon/tracer/projectile effects and the wall-jump burst + trail, rebuilt for Bulwark.

In the game:
- `base/particles/deadlock.cfg` — tracer, muzzle, impact, bullet/Kelvin/Thumper trails and impacts
- `base/particles/deadlock_move.cfg` — `wall_jump` burst and `wall_jump_trail`
- `base/textures/particles/deadlock/` — our own plain stand-in textures, drawn by
  `Tools/deadlock_vfx/make_plain_textures.py` (same names, sizes and atlas layouts; nothing from Deadlock).
  These ship in the playtest. Re-run the script after changing a shape.
- `deadlock_private/textures/particles/deadlock/` — optional, the textures converted from Deadlock's
  own particle materials. **Not in git** (Valve assets, gitignored): generate them from your own Deadlock
  install, see below, and load them on your PC only with `-game deadlock_private` in `game/launch-local.txt`.
- `base/decls/def/weapons/deadlock.def` — `weapon_dl_pistol` (hitscan), `_rifle` (simulated 16000 u/s bullets),
  `_kelvin`, `_thumper`; numbers from Deadlock `scripts/abilities.vdata`
- `src/shared/game/Player.qc` `ncPlayer::UpdateDeadlockMoveFX` — client-side wall jump: a pulse ring drawn
  flat on the wall (`DeadlockWallRing_Draw`, material in `base/scripts/deadlock_fx.shader`), a small light, and the trail.
  Cvars: `cg_dlWallJumpFX`, `cg_dlWallJumpRingSize` (radius, 96), `cg_dlWallJumpRingTime` (0.6),
  `cg_dlWallJumpRingAlpha` (0.85), `cg_dlWallJumpRingPreview 1` (pulses a ring on the wall you look at, for tuning),
  `cg_dlWallJumpTrail`, `cg_dlWallJumpFX_debug`.
  Trail (QC ribbon, `DeadlockTrail_Render`): `cg_dlWallJumpTrailTime` (how long it emits, 0.6),
  `cg_dlWallJumpTrailFade` (each point's fade, 0.45), `cg_dlWallJumpTrailWidth` (14),
  `cg_dlWallJumpTrailHeight` (fraction of the hull up from the feet, 0.72), `cg_dlWallJumpTrailSpacing` (units between points, 6),
  `cg_dlWallJumpTrailPreview 1` (restarts your own trail every second, for tuning while moving)
- `base/deadlock_test.cfg` — exec in a running game to get the four test guns

Iterating: edit the .cfg, then `r_partreload` in the console (no restart). `r_effect deadlock.impact 96`
or `r_effect deadlock_move.wall_jump 160` spawns an effect on the wall you look at; `r_trail deadlock.tracer 800`
draws a trail along the view. Def changes need a map restart; Player.qc changes need a csprogs rebuild.

Re-extracting from Deadlock (needs ValveResourceFormat's Source2Viewer-CLI, set `VRF_CLI`):

    python3 -I Tools/deadlock_vfx/pull_particles.py /tmp/dl particles/generic/wall_jump.vpcf ...
    python3 -I Tools/deadlock_vfx/build_textures.py /tmp/dl deadlock_private

The textures are Valve's: keep them out of the repo and out of public builds.
