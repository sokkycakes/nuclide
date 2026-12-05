---
title: "Combat crash: BZ_Malloc allocation of 18446744073709543424 bytes"
date: 2026-09-24
type: diagnosis
status: diagnosed-not-fixed
severity: high
module: FTE QuakeC temporary-string allocator
category: runtime-errors
tags: [engine, gameplay, memory, gc]
---

# Finding

The reported allocation failure comes from expansion of the QuakeC temporary-string pointer table. It is an integer-size overflow in the engine, with unnecessary table growth contributing to reaching it. The enormous number is not a legitimate memory requirement.

The user reports intermittent failures during ordinary combat on the latest public playtest. The public staging manifest read during investigation identified version `2026.0923.0827`, with both engine names using SHA-256 `e948858501f5b94fe39aa70c24162e2e07974dfc7c8c381b73da63b461d67b7c`. That matches the local `Tools/qml-runtime-launcher/actual final dist/game/stiletto.exe`.

## Direct crash evidence

Local dump `C:/Users/sokky/AppData/Local/CrashDumps/fteqw64.exe.115596.dmp`, last written September 20, contains the exact error in both ASCII and UTF-16. Its engine timestamp (`0x6aada79f`) and image size (`0x2d02000`) match that deployed executable. This is a saved earlier occurrence of the same error; it is not claimed to be the particular screenshot's session.

The main thread (107544) contains the allocation-error text and these return addresses, verified against the matching executable's disassembly:

| Engine-relative return address | Call site |
| --- | --- |
| `0x135543` | `BZ_Malloc` calling `Sys_Error` |
| `0x31efc3` | `PR_ExpandTempStrings` calling the allocation callback |
| `0x320def` | `PR_AllocTempStringLen` calling table expansion |
| `0x320edc` | `PR_TempString` calling the temporary-string allocator |
| `0x32c323` | `PF_ArgV` calling string conversion |

These were checked as stack words and matching machine-code call sites, not obtained from a fully symbolized debugger stack. A newer debug file was used only to locate candidate functions; its addresses differ, so the actual call instructions were checked in the matching old executable.

The exception stream records a separate access violation on a worker thread while the main thread was already handling the allocation failure. Do not mistake that worker exception for the origin of the displayed error. The full VM instance was not captured, so live-string counts cannot be recovered from this dump.

## Mechanism

Canonical source: `../workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/`:

- `qclib/initlib.c: PR_AllocTempStringLen` waits for pending garbage collection when the table is full, then unconditionally calls `PR_ExpandTempStrings(maxtempstrings * 2 + 1024)`. It does not recheck whether collection made room. `PR_RunGC` can itself expand the table, making the unconditional second expansion unnecessary as well.
- `qclib/initlib.c: PR_ExpandTempStrings` passes `sizeof(pointer) * newmax` to the allocation callback without a range check.
- `qclib/progslib.h` declares that callback's byte count as signed `int`.
- `common/pr_bgcmd.c: PR_CB_Malloc(int size)` passes it to `BZ_Malloc(size_t size)`.

At capacity 268,434,432, the next `2*n+1024` expansion requests 536,869,888 pointer slots. On this 64-bit engine:

```text
536,869,888 * 8 = 4,294,959,104 bytes = 0xffffe000
converted to signed 32-bit int:       -8,192
converted to unsigned 64-bit size_t:  18,446,744,073,709,543,424
```

That exactly reproduces the screenshot's decimal value. The matching binary explicitly truncates the pointer-table byte count to 32 bits and sign-extends it in `PR_CB_Malloc`.

The earlier [frame-hitch investigation](../performance/temporary-string-gc-frame-hitches.md) measured the same table growing during ordinary gameplay, including waits at capacities 523,264, 1,047,552, 2,096,128 and 4,193,280. Its ordinary `argv()` callers include entityDef/dictionary lookups used by movement, animation, weapons and arena UI. The dump confirms `argv()` on the failing path, but does not identify a particular hero/action or prove one game-code caller solely responsible.

Timing depends on allocation pressure and background collection timing. This explains intermittent gameplay failures without requiring a particular map transition or malformed asset.

## Required repair and validation

1. Recheck table occupancy after completing pending collection; expand only if still full.
2. Range-check table growth against the signed allocation-callback byte limit and string-index limits before converting the size. A guard alone only changes the eventual error; it does not resolve unnecessary growth.
3. Test reuse of slots freed during the wait, genuinely full tables that still need expansion, and size-limit rejection before allocation.
4. Run a sustained gameplay comparison and verify bounded table behavior with live references preserved. Check both client and server VMs.

`pr_gc_threaded 0`, set before loading/creating a map VM, was a successful short-session hitch workaround in the earlier investigation. It has **not** been validated as a long-session fix for this crash, so do not label it a confirmed crash fix.

## Work performed

Read the existing source and performance notes, inspected the public manifest, matched the local engine, searched local crash dumps, checked the matching executable's disassembly, and reproduced the exact integer conversion without allocating gigabytes. Compact evidence is at `worldsrc/build/bz-malloc-diagnosis/evidence.json`.

No engine source, executable, gameplay configuration, or deployed payload was changed. This document records a diagnosis, not a shipped fix.
