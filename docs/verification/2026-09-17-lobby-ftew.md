# Duel Alley FTEW pool selection

The lobby catalog deduplicates BSP and FTEW files into an extensionless map
ID. Previously only Parallel Play appended `.ftew` when starting, so ordinary
Duel selected Alley's BSP. The existing **Alley** choice now explicitly launches
`duel_alley.ftew`. Extensionless pool entries prefer an installed FTEW; maps
without one retain their existing loading behavior. Explicit `.map` selections
remain unchanged.

Updated the active engine's `engine/common/lobby_session.c` under
`../workspace/fteqw/_worktrees/webcore-cpu-renderer/`. The adjacent engine patch
records only this change; `Tools/stiletto/fix_lobby_ftew_preference.py` applies it
with an anchor check and source backup.

Rebuilt with `Tools/stiletto/build_engine.sh` and installed matching
`fteqw-world.exe` and `fteqw64.exe`. The previous main executable is retained in
`worldsrc/build/lobby-ftew/before-publish-20260917-081855/`. Existing running game
processes were left running and must restart to use the new executable.

Verification passed with the rebuilt engine:

- `Tools/test_lobby_catalog.ps1`: lobby handoff reached INGAME with Parallel Play
  disabled, and runtime status reported `current map : duel_alley.ftew`.
- `Tools/test_lobby_catalog.ps1 -RawMap`: handoff preserved the explicit raw-map
  choice and runtime status reported `current map : duel_alley.map`.
- Both runs also checked all three rulesets, catalog eligibility, cross-mode
  rejection, and missing Archstiletto gameplay blocking.

Logs and snapshots are in `worldsrc/build/lobby-catalog/probe-20260917-081944/`
and `probe-20260917-082017/`. The test now checks actual engine logging instead
of relying on the lobby's extensionless map ID. Its raw-map selection runs
before ready-up locks settings.
