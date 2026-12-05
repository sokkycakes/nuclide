# Guard perfect parry and release linger

Implemented and verified 2026-09-14.

A new Guard raise opens a 0.1-second perfect-parry window (six gameplay frames
at 60 Hz, independent of rendering FPS). Bullets, melee, and splash damage are
fully absorbed inside that window, including its endpoint, when the existing
directional guard check passes. A perfect parry consumes neither guard HP nor
Drive, even when either pool is empty.

Normal Guard remains active for **0.75 seconds after release**, including its
attack lock and ordinary damage absorption. Repeated release commands cannot
extend this linger. Re-pressing during linger keeps the existing Guard raised
without restarting the perfect-parry window. A new window requires Guard to
have cleared first. Held-input heartbeats also never restart the window.

A successful perfect parry is the exception to release linger:

- If Guard is already released, the perfect parry clears it immediately.
- If Guard is held, it stays up, but its next release clears immediately.
- A brief tap can therefore still parry during the original six-frame window
  and immediately counterattack. The 0.75-second linger does not extend that
  perfect-parry window.

Counterattacks remain subject to existing weapon cooldowns and other action
locks. The client predicts held Guard and follows server state during ordinary
release linger. Once a perfect parry is confirmed, local release can immediately
unlock attacks even before the guard-off snapshot arrives. Remote players use
replicated state. Existing cosmetic release fades do not lock attacks.

## Damage paths

Hitscans and physical bullet shots qualify: shotguns, nails/supernails, Collier,
Juliet at every charge level, and Motionblue's direct slug. Physical projectile
definitions opt in with `guardParry`; hitscans qualify via `is_bullet`.

The base melee path, Vagrant's melee overrides, and monster melee mark their
damage dictionaries as parryable. The radius-damage API does the same for splash,
including explosions without a named damage definition. Directional checks
continue to use the attacker position, as before.

Unmarked environmental damage and non-bullet direct projectiles retain ordinary
guard rules. Outside the six-frame window, ordinary guard spends its per-life
HP pool and applicable Drive. Fully absorbed hits play the block sound without
pain, view punch, damage invulnerability, ignition, or knockback.

## State and verification

`m_heroGuardState` carries off, held, successfully parried, or lingering state.
Server-owned timers track the parry and release deadlines. Expiry is checked
before input actions, attack gates, and damage, so input ordering cannot leave
an expired guard effective. Resource/respawn reset and lost-input heartbeat
expiry clear Guard immediately. Dash recovery still prevents raising Guard.

- `python Tools/test_guard_parry.py`: 52 native server assertions covering the
  exact six-frame and 0.75-second boundaries, duplicate releases, re-presses,
  tap parries, ordinary absorption, resource costs, directional rejection,
  reset, and real projectile, melee, and radius-damage paths.
- `python Tools/test_guard_parry.py --client`: 17 native client assertions
  covering normal linger, perfect-parry release, remote state isolation,
  and dead/spectator/dash rejection.
- `Tools/stiletto/build_gamecode.ps1`: rebuilds and publishes client/server
  programs for both normal and FTE world launch paths.

Logs are under `worldsrc/build/guard_parry/`. Tests launch isolated processes
with automatic configuration saving disabled. Restart the game to load the
updated programs and definitions.
