# Shared EX: Phantom Dust Double Lasers

All current heroes inherit `groove_action_z = double_laser` from hero_base. With the default bindings, hold Shift and press Z. The move requires the full 100-point EX gauge, spends it once, emits two arcing projectiles 0.25 seconds apart and imposes 25/60 seconds of attack recovery. It is blocked while guarding, warping/recovering, performing melee, during weapon attack recovery or holding Juliet's charge. Dead players and spectators cannot cast. Normal EX regeneration resumes after spending.

Each projectile deals 1 damage, for 2 if both hit (an explicit Stiletto balance choice). The direct hits bypass the ordinary hit-invulnerability interval so the first laser cannot invalidate the second. Existing guard/parry, invulnerability, friendly-fire, parallel-instance and projectile attribution paths apply. The pair cannot collide with each other. Actor hits use swept hull traces to include stationary players; engine movement handles brush collision. Surviving shots expire half a second after completing their arc.

## Original evidence

The source is the extracted original Xbox disc and Ghidra exports in `C:/Users/sokky/Documents/code/ghidra projects/phantomdust`, associated with Codex task 01a0d5ba-9351-7601-b8c1-f138492e7696. Nothing in that source project was modified.

- `gstorage/gsdata_en.dat`: skill record 45 (display number 69), name Double Lasers, description �[Arc] Shoots 2 lasers simultaneously.� Action 45, effect 45, protagonist motion 67, recovery 25 frames.
- `0012b1b0`: subtype dispatch uses the skill's +0x7a field. Subtype 6 selects the callback table at 0x2d60f0: init 0012d860, update 0012dd70.
- `0012d860`: +0x86 gives two projectiles; bend +0x82 is -25 degrees; roll +0x84 is -15 degrees plus +0x8a (-150 degrees) per index. Radius is distance/(2*sin(bend)); angular rate is -speed/radius; arc duration is twice abs(bend/angular rate).
- Speed +0x7e is 160 multiplied by the float at 0x294c30 (0.0925925896) per original 60 Hz frame. This adaptation uses 0.4 Hammer units per original unit, yielding about 355.56 HU/sec.
- `0012dd70` advances the curve and position. Its original moving-target correction is not ported: this adaptation acquires an opponent near the crosshair and uses its own homing steering. Without a lock, the crosshair trace chooses a fixed convergence point up to 1024 HU away.
- Effect index entry 45: pack a0.e, offset 5810176, length 196608. The recovered native readers decode the original textures, exported losslessly to TGA. Flight uses texture 7 (E1A_LINE15), casting texture 2 (E1A_FLARE18), impact texture 10 (E1A_RING_29).

This is an FTE adaptation of the recovered arc behavior and selected original textures, not a bit-exact port of the Xbox effect renderer. Particle sizes/lifetimes, world scale, crosshair targeting, homing, damage and muzzle offsets are Stiletto choices. The casting sound is the Ogg-encoded PSZ SE_PLAYER_CHARGE cue. Full effect layering and the original moving-target correction are not ported.

## Animation feasibility

The Phantom Dust recovery now decodes compressed bone tracks and evaluates the protagonist's 101-bone skeleton. Motion 67 is identifiable and can be sampled/exported, so retargeting is technically feasible. Current Stiletto heroes use different GoldSrc/IQM rigs; bone correspondences, bind-pose correction, scale/root handling, baking, and in-engine animation checks are still required per rig. This implementation does not modify player animations or claim retargeting is complete.

## Code and validation

- `src/shared/game/HeroDoubleLaser.qc`: casting and server-owned curved projectile.
- `base/decls/def/weapons/ex_double_laser.def`: projectile/damage declarations.
- `base/particles/ex_double_laser.cfg`: original-texture FTE effect adaptation.
- `Tools/stiletto/export_pd_double_laser.cpp`: original recovered ALR readers; takes the extracted effect block and output directory. Compile against the source project's assets/texture/scene/preview sources and SDL3.
- `double-lasers-source.json`: raw skill/action records and source/texture hashes.
- `python Tools/test_ex_double_laser.py`: native activation, ownership, charge consumption, recovery, curve and paired damage checks.
- `python Tools/test_ex_double_laser_live.py`: isolated two-client deathmatch; real server casts, both clients receive two live projectiles, screenshot captures, and stationary-target collision damage. Test grants EX only to exercise repeated casts; production does not.

Rebuild server/client programs and restart/rehost to load the new code. No external playtest distribution was published.

## Casting windup (2026-09-25)

Double Lasers now holds the caster motionless in place, including midair, for 30 original 60-Hz frames (0.5 seconds). The recovered Phantom Dust preview clock triggers at frame 30; its action record separately specifies 25 recovery frames. On release, the server restores normal movement, spends the EX meter and launches the first laser; the second launches 0.25 seconds later. Death or spectator transition cancels the cast.

The windup uses Phantasy Star Zero SE_PLAYER_CHARGE (SEQARC_PLAYER, cue 24) from sound_data_se.sdat. Tools/stiletto/export_psz_just_attack.cpp renders it through the recovered PSZ audio player; the shipped base/sound/weapons/psz_just_attack.ogg is Ogg Vorbis encoded from that render.

## Shift release (2026-09-25)

With the default binding, press and release Shift to request the current Groove-Z action. The server accepts the release only when the selected EX or Drive gauge is full; a partial gauge remains untouched. Existing hero action, guard, recovery and spectator checks still apply. Shift+Z remains an explicit shortcut; releasing Shift during its cast cannot start another cast. The default bind uses +groove_cast/-groove_cast aliases in base/autoexec.cfg, which keep the existing +groove modifier behavior.

## Stronger homing and stagger (2026-09-25)

The FPS adaptation locks onto a visible opponent within 25 degrees and 1024 HU. Homing now blends 97% toward the target after the initial 0.12-second arc, with steering increased from 14 to 24 per second at the 60-Hz think interval. The second launch delay increased from 0.15 to 0.25 seconds. Speed, damage, EX cost and recovery are unchanged. Moving targets can still alter the spacing between impacts.

The compiler crash was caused by calling the nonvirtual `WorldSpaceCenter()` method through generic `entity` references. Typing the homing target field, lookup result and local as `ncPlayer` fixes it; see `docs/solutions/runtime-errors/fteqcc-untyped-homing-target.md`.

Validation passed: 26 native assertions, plus the two-client test with real scheduled launches and collision damage. Launches were 0.250 seconds apart; hits were 0.267 seconds apart on the stationary target and 0.350 seconds apart on the target moving sideways at 120 HU/s. Both clients received both projectiles. Production server and client programs were rebuilt and copied to `base/progs.dat` and `base/csprogs.dat`, with matching output hashes. Restart/rehost to load them.
