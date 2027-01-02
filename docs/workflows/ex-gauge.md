# EX gauge foundation

## Practice cheat

In the host/server console, enter `sv_cheats 1`. In a player's console, enter `cmd infinite_groove 1` to fill and retain that player's Groove meter. `cmd infinite_groove 0` turns it off; `cmd infinite_groove` toggles it. The server validates the cheat setting, and each player has a separate toggle. It applies to EX and Drive, persists through respawns, and stops when `sv_cheats` is disabled. Restart or rehost after installing the rebuilt `base/progs.dat`.

All heroes inherit EX Groove with a single 100-point charge. Explicit groove_type "drive" remains available for future work.

### Fill rules (sokky, 2027-01-02)

- Taking a hit from another player: +25 (`groove_ex_onHit`). Landing one gives nothing.
- A bullet clash (two shots meeting, a hitscan bullet stopped by a charge shot, a ball eating a shot) or a melee clash: +25 to each side (`groove_ex_onClash`), at most once per `groove_ex_clashCooldown` (0.5 s) per player, so a stream of trading bullets can't fill the bar in a second.
- Blocking an attack with Guard or a perfect parry: +10 (`groove_ex_onBlock`) instead of the hit bonus. The hit that breaks Guard counts as a block.
- The meter carries over respawns and rounds. A new match starts empty (the arena rules set `*exreset` at round 1); a different hero starts empty.
- Losing a round: +50 (`groove_ex_onRoundLoss`), given at the start of the next round (`*exbonus`), so a time-up loss counts too. Winning keeps the meter. A draw gives nobody the bonus.
- Outside arena rounds (deathmatch, freeplay warmup, freeze tag) a death counts as a lost round: +50 once, instead of the old fill to full.
- Passive regen (below) is unchanged.

Tests: `Tools/tests/ex_gauge.qc`, `Tools/tests/ex_gauge_rules.qc`, `Tools/tests/ex_gauge_duel.qc` (live bot duel; header has the command).

The server updates once per tick, retaining fractional points and networking the EX value as a float. Rate is `1 + 2 * (1 - clamp(distance / 300, 0, 1))` points/sec. Distance is 3D origin-to-origin distance to the nearest living enemy in the same parallel-play instance, without a line-of-sight requirement. Teammates in team modes, dead players and spectators do not contribute. With no eligible enemy, regen is 1 point/sec. Dead players and spectators do not regenerate. Charge caps at 100 without banking overflow.

The HUD uses separate gray empty and yellow full textures based on the original gauge silhouette. Full texture is clipped left-to-right by charge/max; the count reads 0 until full, then 1 and MAX. Retained rendering invalidates on charge changes. Existing grapple/tool pips are independent of EX.

HeroActions_AddEX / HeroActions_SpendEX operate in points. Default test-action bindings are cleared; no new hero abilities are defined by this change. The existing opt-in ex_pulse placeholder now requires and spends a full meter, and action checks enforce the matching Groove.

## Validation

- `python Tools/test_ex_gauge.py`: isolated native server tests for defaults, continuous rates, fractional accumulation, eligible enemies, death, spectator exclusion, cap and spending.
- `python Tools/tests/test_ex_gauge_hud.py`: installed WebCore host; empty/half/full pixel checks and retained redraw, charge count and MAX.
- Rebuild both server and client together because the EX network field changed from integer to float. Restart running clients/servers after installing.

Local runtime outputs are base/progs.dat and base/csprogs.dat. This change does not publish a playtest distribution.

## Live HUD bridge correction (2026-09-25)

The initial HUD queried `cvar:` / `get_cvar`, neither of which is implemented by the WebCore plugin. Its fallback kept charge at zero, while the old `gethud` response pushed a hardcoded EX count of 3. The isolated visual test had stubbed cvarNum, masking this integration failure.

The canonical WebCore plugin now reads the CSQC gauge cvars and sends numeric `groove`, `resource`, `resourceMax`, and derived `exLevel` through `gethud` and the native push callback. Both paths share applyHudData; refreshState no longer resets the gauge from unsupported queries. The original hardcoded count is gone.

Validation: the plugin's C regression verifies a fractional 37.25-point payload from cvars; the installed WebCore host test checks actual gethud responses for empty/half/full, pixel colors, retained redraw, and a 12.5-point native push. The rebuilt fteplug_webcore_x64.dll is installed in the Nuclide root and matches the tested build hash. A full game restart is required. No distribution was published.

## Hero entity eligibility correction (2026-09-25)

Real deathmatch spawns have hero entityDef classnames such as hero_collier, not player. The initial literal classname checks excluded both regeneration recipients and nearby opponents. Eligibility now uses the existing _isPlayer marker and explicitly excludes spectators/dead players. The native unit fixture now uses hero classnames too.

`python Tools/test_ex_gauge_live.py` starts an isolated dedicated deathmatch server and two real rendered clients, through ordinary hero spawning, with instrumented game programs. It checks increasing fractional EX on both clients and equality with their HUD cvars, and captures the rendered HUD in base/exLiveA.png and base/exLiveB.png. No test assigns charge or manually initializes the players. The existing dedicated test engine is used; user game processes are left running. The production base/progs.dat is rebuilt separately without test instrumentation. Restart/rehost the server to load it.
