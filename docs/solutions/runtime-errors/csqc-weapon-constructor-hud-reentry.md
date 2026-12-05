---
title: "Respawn CSQC weapon constructor crash caused by HUD script reentry"
date: 2026-09-15
type: fix
module: "FTE QC interpreter / WebCore HUD"
problem_type: runtime_error
status: resolved
tags: [quakec, csqc, webcore, multiplayer, respawn]
---

# Symptom

A remote player dies, the round ends, and the next round's inventory creation
disconnects that client with `NULL function from qc (inside spawnfunc_ncWeapon)`.
The stack includes `Entity_EntityUpdate+1535` and `CSQC_Ent_Update+6`. Reproduced
with Vagrant and Juliet in Parallel Play. The earlier movement-settings fix is
separate and does not resolve this exception.

# Root cause

The weapon constructor exists. Its call to `ncPhysicsEntity::ncPhysicsEntity`
initially points at function 2016, but the global holding that pointer is later
overwritten with zero.

The client loads the HUD as a separate QC program. `WebCoreHud_Ensure` calls
`gecko_create`, which registers a shader and can invoke the main program's
`CSQC_GenerateMaterial` callback. These nested QC calls overwrite the VM's public
`callprogs` field with program zero. The builtin return path in
`engine/qclib/execloop.h` then uses that changed field to select its caller.

Returning from the HUD function consequently restores its local `media` value
into the main program's globals. In the affected build, HUD local slot 1866 is
also the main program's physics-constructor function pointer. Restoring the old
local value, zero, corrupts the constructor. The next weapon spawn exposes it.

A watch on the affected slot caught the write as `WebCoreHud_Draw:478` returned
from `WebCoreHud_Ensure`. Adding the watchpoint builtin to the diagnostic build
shifted the constructor to slot 1867, temporarily masking the crash; watching
slot 1866 with a nonzero sentinel exposed the same erroneous write.

# Fix

The interpreter saves the caller program in a C local before invoking a
builtin, and restores both the public caller field and the active program from
that saved value afterward. Nested renderer callbacks can no longer redirect
the outer builtin's return or local-variable restoration.

Apply with `Tools/stiletto/fix_qc_reentrant_builtin.py` to the canonical
`workspace/fteqw/_worktrees/webcore-cpu-renderer` tree. A reviewable engine patch
is in `docs/verification/2026-09-15-csqc-hud-reentry-engine.patch`. The script
touches `pr_exec.c` because existing make dependency paths can otherwise leave
the old interpreter object in use after editing its included header.

# Verification

- Before: four real OpenGL clients with WebCore HUD enabled; three reproduced
  the exact constructor exception. Logs: `worldsrc/build/csqc-weapon-constructor/ui-reproduced/`.
- Watch evidence: `worldsrc/build/csqc-weapon-constructor/watch-evidence/`.
- After: the unchanged production client/server gamecode on the fixed engine
  passed four clients, two arenas, independent scoring and damage, void death,
  queue leave/rejoin and six additional death/respawn cycles per arena. All
  processes exited normally and no QC exceptions occurred.
- Parallel Play disabled also passes with the normal WebCore HUD active.
- The test now enables the normal HUD by default; `--no-ui` is an explicit
  reduced-coverage alternative. Diagnostic gamecode is optional and is not
  published to the normal launch paths.

Run `python Tools/stiletto/test_parallel_runtime.py` and repeat with `--off`.
For constructor diagnostics, first run `build_parallel_client_probe.py` from
the same tools directory, then pass `--weapon-probe` to the runtime test.

Restart every running game after installing the new engine executable.
