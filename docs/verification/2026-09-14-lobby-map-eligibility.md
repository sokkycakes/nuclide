# Lobby map eligibility

The lobby now offers Duel, Archstiletto, and Freeze Tag. Its map picker reads an engine-generated catalog instead of four hardcoded development maps.

| Ruleset | Prefix | Current eligible maps | Gameplay module |
| --- | --- | --- | --- |
| Duel | `duel_` | `duel_alley` | `duel.dat` installed |
| Archstiletto | `arch_` | `arch_nucleus` | `archstiletto.dat` absent |
| Freeze Tag | `ft_` | None | `freezetag.dat` absent |

`arch_` and `ft_` are the chosen naming conventions. Gameplay implementation for the latter two modes is outside this lobby change; both are selectable, with Start unavailable until the required content exists.

## Behavior

- Discover installed BSP and FTEW files through the VFS, including packages.
- Exclude map sources and names containing `test`, `dev`, `prototype`, or `incomplete`.
- Sort and deduplicate up to 64 maps per mode; reload on ruleset change or lobby creation.
- Validate default maps, explicit map changes, manual Start, and automatic ready countdowns in the engine.
- On mode change, preserve an eligible map or select the first eligible map; clear the map if none exist. Replicate the resulting map to guests.
- Never substitute another gameplay mode when the chosen module is absent.
- Display friendly mode/map names and an explanation when Start is unavailable.

## Implementation and installation

UI sources: `base/data/web/lobby-menu/src/`; rebuilt `app.js` includes the existing roster changes.

Active engine tree: `../workspace/fteqw/_worktrees/webcore-cpu-renderer/`.
Changes are in `engine/common/lobby_session.c`, `plugins/webcore/webcore.c`, and the plugin's command tests. The accompanying engine patch contains only this task's changes, preserving previously modified engine work.

Rebuilt and installed `fteqw64.exe`, `fteqw-world.exe`, and `fteplug_webcore_x64.dll`. Previous main executable and plugin were retained with `before-lobby-catalog` names. Already running user processes were left running; restart to load the new binaries.

## Verification

- Lobby bundle build passed.
- WebCore plugin helper/bridge tests passed, including both new mode IDs and rejection of removed modes.
- `Tools/test_webcore_lobby.py` passed in the actual WebCore DLL: exact mode list, cross-mode filtering, test-map exclusion, empty Freeze Tag list, native input, chat, guest locks, dialogs, and letterboxing.
- `Tools/test_lobby_catalog.ps1` passed in the rebuilt engine: actual installed maps, invalid default repair, rejection of test/cross-mode maps and old modes, missing-rules and missing-map start guards, and Duel gameplay handoff.
- `Tools/test_lobby_ui_engine.ps1` passed with three actual engine clients: chat, settings synchronization, countdown/cancellation, and successful Duel handoff for host and both guests.

Artifacts: `worldsrc/build/lobby-catalog/` and `_lobby_diag/figma-port/lobby_ui_20260914_234921/`.
