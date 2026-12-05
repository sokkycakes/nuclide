---
title: "Dedicated Archstiletto server exhausts skeletal objects and writes past the pool"
date: 2026-10-02
type: fix
module: "FTE skeletal objects / server physics"
problem_type: runtime_error
status: resolved
tags: [engine, windows, arena, bots, skeletal-animation]
---

# Reproduction and native evidence

The September 23 dedicated executable crashes during eight-bot Archstiletto
matches on `arch_alley.ftew`, with only ordinary sound precache warnings and
rcon requests at the end of the server log. The reproduction uses
`bot_minClients 8`, `bot_hero random`, `bot_skill 3`, `bot_stiletto 1`,
`g_gametype archstiletto`, and `arena_roundTime 900` with the regular
`progs.dat` / `csprogs.dat`. Four bots delay exhaustion; the crash is not
evidence of an Archstiletto Install regression.

Ran the user's original command under LLDB **before modifying source or
rebuilding**. Captured a main-thread `0xc0000005` write access violation at
`0x7ff7ef02a357`, targeting `0x7ff7ef7c42b4`. The matching September 23
`fteqwsv64.exe.db` symbol table resolves the stack:

```text
skel_create+0xa0             RVA 0x1ba357
PF_skel_create+0x66         RVA 0x1bd13a
PR_ExecuteCode16+0x5ba5
PR_ExecuteCode+0x1d1
PR_ExecuteProgram+0x12b
WPhys_RunThink+0xd9
WPhys_RunEntity+0x2e8
World_Physics_Frame+0x225
SV_Physics+0x4cf
SV_Frame+0x400
ServerMainLoop+0x18
main+0x8f
```

The faulting instruction is `movl %r8d, 0x1c(%rbp,%r12)`:
`rbp = skelobjects`, `r12 = 0x23518 = 1391 * 104`, and `r8d = 36`
(the bone count). It writes `skelobjects[1391].numbones`, well past the
1,024-element table. The matching executable disassembly has no upper-bound
check in the second allocator loop. The source's `<= MAX_SKEL_OBJECTS`
permits an out-of-bounds iteration, allowing optimization to remove the bound.
The stack identifies a server entity think allocating a skeletal object;
it does not identify a particular QC function from this stripped release build.

Original executable SHA-256:
`28c0f820a65adab3932ce6c4f6acd436bd224c230e96141580561f9fecd0babb`.
The deployed executable and worktree's September 23 server executable matched.
Local full evidence, matching symbols, original executable, and server log are
preserved under `worldsrc/build/arch-crash/`:
`lldb-original.log`, `symbolized-stack.txt`, `original.exe.db`,
`original-symbols.txt`, `original.exe`, and `original-runtime.log`.

# Root cause and fix

`skel_delete` marks objects pending deletion; `skel_dodelete` makes them
reusable. The server physics loop never drained these pending deletions.
Listen servers happened to get cleanup from CSQC/menu frames, but a dedicated
server has neither. Temporary skeletons used for melee sweeps and projectile
attachment queries consequently consume the pool over time, even though their
QC callers correctly call `skel_delete`.

Engine source is in the canonical worktree:
`C:/Users/sokky/Documents/Godot/bulwark_proto_funny/workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/`.

- `client/pr_skelobj.c`: bound the allocation scan with `< MAX_SKEL_OBJECTS`.
  A full pool returns zero through `PF_skel_create`, instead of corrupting
  memory. Retained the existing once-per-reset exhaustion diagnostic.
- `server/sv_phys.c`: call `skel_dodelete(&sv.world)` after a completed physics
  step, after entity thinks and `EndFrameQC`, before advancing to another step.
  Guard the call with `SKELETALOBJECTS || RAGDOLL`.

An unbuilt patch for the bound and end-of-`SV_Physics` cleanup already existed
at the start of this investigation. Built and tested it only after capturing
the original crash. The regression caught a remaining timing problem: an
exhausted pool was not reclaimed before the next catch-up `StartFrame`.
Moved reclamation **inside** the simulation-step loop; both regressions then
passed. Preserved unrelated engine and game edits.

`Tools/stiletto/fix_dedicated_skeletons.py` applies the required bound and
per-step cleanup idempotently, including upgrading that earlier patch.
Build and install with `Tools/stiletto/build_engine.sh --server` in MSYS2.
Also ran `Tools/stiletto/build_gamecode.ps1` successfully, refreshing all server,
client, HUD, addon, and rules outputs and the FTEW/Parallel Play aliases.
No gameplay workaround or production QC change is needed for this crash.

# Verification

`python Tools/test_dedicated_skeletons.py` compiles an isolated server test
program and launches the actual dedicated engine without a client:

1. Create/delete 64 skeletal objects per simulation step for at least 8,192
   allocations. The fixed engine completes and exits cleanly. The original
   September 23 engine exits with `0xc0000005`.
2. Hold all 1,024 slots, verify the next allocation returns zero, delete all
   held objects, then repeat the multi-step churn. The fixed engine rejects
   overflow, recovers, and exits cleanly. The original fails; the intermediate
   end-of-outer-frame cleanup also fails recovery during catch-up steps.

The original control can be rerun with:
`python Tools/test_dedicated_skeletons.py --engine worldsrc/build/arch-crash/original.exe --label original`.

The real eight-bot soak is run with
`python Tools/stiletto/test_arch_dedicated_soak.py --seconds 600`.
It uses the reproduction's settings, polls UDP rcon every five seconds after
stripping color codes, records complete serverinfo snapshots, and explicitly
quits its own server at completion. It uses a separate log and disables config
autosave. Results are `soak-samples.json` and `soak-result.json` in the evidence
directory. The final run passed: 602.81 seconds, 120 successful serverinfo
samples, and exit code zero after the test deliberately sent `rcon x quit`.
The server continued through live combat and multiple match/boss transitions;
no access violation, QC exception, or skeletal-pool exhaustion warning occurred.
The test server is stopped; the rebuilt executable remains installed.

Installed file hashes are recorded in `installed-hashes.json` in that directory.
This installs the local dedicated executable; it does not publish playtest
archives or update the public server.
