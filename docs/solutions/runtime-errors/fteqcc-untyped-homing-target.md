---
title: FTEQCC crash on untyped Double Lasers homing target
date: 2026-09-25
type: fix
status: verified
module: QuakeC Double Lasers
category: runtime-errors
tags: [fteqcc, compiler, homing, entity]
---

FTEQCC exited with Windows access violation `0xC0000005` while compiling the server. Buffered output ended at unrelated code in `Attack.qc` or `Projectile.qc`; disabling optimizations and trying the bundled 32/64-bit compilers did not resolve it.

In `src/shared/game/HeroDoubleLaser.qc`, `m_homingTarget` and the target lookup result were generic `entity` values, but the homing code called the nonvirtual class method `WorldSpaceCenter()` on them. The lookup only selects players. Use `ncPlayer` for the stored target, lookup return type, lookup accumulator and launch local, with `__NULL__` for the empty accumulator. This lets the compiler resolve the inherited method and removes the crash.

Verified by compiling production server/client programs, passing all 26 native Double Lasers assertions, and passing the real two-client test covering target acquisition, scheduled launches 0.25 seconds apart, and separate collision hits against stationary and moving players. See `docs/workflows/ex-double-lasers.md` for gameplay details.
