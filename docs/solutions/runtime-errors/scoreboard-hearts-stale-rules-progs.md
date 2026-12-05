---
title: "WebCore scoreboard hearts never update: arena rules progs were stale"
date: 2026-10-02
type: fix
module: "Duel/arena rules build / WebCore HUD scoreboard"
problem_type: runtime_error
status: resolved
tags: [hud, webcore, duel, arena, build, fteqcc, rcon]
---

# Symptom

The two HP hearts beside the scoreboard nameplates in `base/data/web/hud/`
stayed at their default state. Scores and names updated, hearts did not.

# Cause

The data path was already complete: `Arena_BroadcastState` publishes
`arena_health1/2` and `arena_healthmax1/2`, `src/client/webcore_arena.qc`
mirrors them into `hudPlayers[]` of the `getarena` snapshot, and `app.js`
draws full / low / dead marks from `hudPlayers[i].health`.

The server never sent the keys because the arena rules do **not** live in
`base/progs.dat`. `base/src/rules/arena.qc` is pulled in by
`base/src/rules/<mode>.src` and compiles into **`base/progs/<mode>.dat`**
(`duel.dat`, `freezetag.dat`, `archstiletto.dat`), which are gitignored
build artifacts. Those modules predated the health-publishing edit, so
`grep -c arena_health base/progs/duel.dat` returned 0 while the source had it.

# Fix

Rebuild every rules module (the project helper does one at a time):

```powershell
foreach ($s in Get-ChildItem base/src/rules -Filter *.src) {
  Tools/stiletto/compile_map.ps1 -Compiler fteqcc.exe -Source $s.FullName -Output "base/progs/$($s.BaseName).dat"
}
```

`Tools/stiletto/build_gamecode.ps1` does the same as part of a full build.

The scoreboard hearts were also given the center-heart convention: blue tint
only at full HP, white once damaged, cracked icon at 1 HP, dead icon at 0.

# Verification technique

Launch the duel with `+set rcon_password <pw> +set net_enable 1` and poll
`serverinfo` / `webcore_arena_snapshot` over UDP rcon from Python. The
`screenshot <name>.png` console command also works over rcon and captures the
WebCore HUD, so timed captures can be keyed to `arena_health2`. Keep polling
under `sv_rconlim` (4/s) or the server stops answering.
