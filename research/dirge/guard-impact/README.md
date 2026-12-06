# Dirge barrier impact on Nuclide Guard

Implemented 2026-09-17 in the existing Nuclide game project.

The source is `data/effect/anything/a0000/a0033/fer/a0033.fed`, definition slot 6, `BARIA_01_HIT_01A`. All three non-null visual units (0, 1, 3) are included: four geometry batches and three texture files, including the neutral untextured texel. The exporter retains the FED-derived geometry, tint/alpha sequence, transforms and UV scroll. It does not use an FTE particle approximation.

## Trigger and placement

`ncPlayer::Damage` compares damage before and after the existing Guard rules. If Guard reduces the damage, it sends one `EV_GUARD_IMPACT` event before the zero-damage early return. This covers perfect parries, ordinary partial/full blocks, and successful blocks during release linger. It does not emit on raising Guard, unguarded damage, rear attacks that bypass Guard, depleted ordinary Guard, or hits rejected earlier by friendly-fire/invulnerability rules.

The barrier is centered on the player's current collision hull and placed ten units beyond its surface toward the attacker. The attacker position determines facing when available; the damage direction is a fallback because some projectile callers pass normalized Euler angles there. The source mesh's local **-Z** faces the attacker, with a proper 180-degree rotation rather than a mirrored basis. Its positive-Z depth curves back toward the body.

The server includes the current body height in the impact event. The client scales the original 55.43104-unit barrier diameter to that height, including crouching. `cg_guardImpact_scale=1` now means body-sized; it is an additional multiplier rather than a fixed source-to-world conversion. The transient stays at its world-space position after the hit.

The server sends a reliable PVS event. Its `self` is temporarily the victim so Nuclide's existing Parallel Play multicast wrapper selects the victim's arena. Every receiving client creates its own finite playback, with up to 32 overlapping instances. The oldest is replaced at the limit. Standard `MASK_ENGINE` predraw submits the polygons in normal game views; a think removes the entity after playback.

## Installed files

- `src/shared/game/HeroGuardImpact.qc`: server contact and event.
- `src/shared/game/Player.qc`: confirmed damage-reduction trigger.
- `src/client/guard_impact.qc`: event decoder, orientation, lifetime and predraw.
- `src/client/dirge_barrier_data.qc`: generated FED geometry and source-tick animation.
- `base/scripts/dirge_barrier.shader`, `base/glsl/dirge_barrier.glsl`, `base/textures/dirge_barrier/`: native renderer materials and source textures.
- Shared event enum, client event dispatch, include lists and renderer precache are updated.

The full normal game-code build passed and published matching client/server, framework, Parallel Play aliases and rules modules. Reload the map or restart FTE to load those programs; do not mix old client/server binaries because the shared event enum gained an entry.

## Controls and fidelity limits

Enabled by default, independently of the persistent Guard ring/shields:

| Console setting | Default | Purpose |
| --- | --- | --- |
| `cg_guardImpact` | 1 | Enable the transient barrier flash |
| `cg_guardImpact_scale` | 1 | Multiplier on player-height sizing; sampled at spawn |
| `cg_guardImpact_tickRate` | 30 | Source ticks per second; sampled at spawn |
| `cg_guardImpact_debug` | 0 | Print received effect positions |

The source definition spans 30 ticks; drawing is active at ticks 0–19. At the reference clock this means about 0.67 seconds of drawing and cleanup at 1 second. This clock and the gameplay attachment/scale are port integration choices, not a retail timing measurement. The generated samples retain the existing deterministic random realization rather than reproducing Dirge's complete live random stream. A multi-frame retail capture is still needed to claim a measured 1:1 match. The original Godot reference remains in `worldsrc/dirge_lab/combat/preview.tscn`.

The OpenGL shader preserves the recovered GS modulation/alpha convention with premultiplied RGB and additive ONE/ONE blending. This port was rendered and checked with FTE's OpenGL renderer; other renderers were not validated.

## Validation

The native disposable server exercised the actual `ncPlayer::Damage` path for parry, partial block, unguarded, rear, depleted, release-linger and overlapping hits. It produced exactly five events across seven stages. The real client decoded those events, rendered the barrier using the native shader, and passed the ordinary engine-predraw, 32-instance cap and expired-entity cleanup checks. Diagnostic screenshots isolate the received effect for visual inspection.

The existing Guard/parry suite also passed all 52 native assertions. The tests used isolated FTE processes and did not control PCSX2 or a running user session.

The facing/size correction adds native assertions for the front facing the attacker, a non-mirrored basis, diameter equal to replicated body height, and both the current standing hull and a half-height crouching fixture. Native preview frames now show the player beside the effect from an oblique angle.

Reproduction tools in the Ghidra research workspace:

1. `tools/dirge/export_combat_fte.py --effect barrier_hit --output exports/dirge/guard-impact/staging`
2. `tools/dirge/install_guard_impact.py`
3. Nuclide's `Tools/stiletto/build_gamecode.ps1`
4. `tools/dirge/test_guard_impact_native.py`

Evidence: `exports/dirge/guard-impact/build.log`, `exports/dirge/guard-impact/native/runtime.log`, and `exports/dirge/guard-impact/native/dirge_guard_native_0.png` through `_3.png` in the research workspace. The existing parry regression evidence is under Nuclide `worldsrc/build/guard_parry/`.
