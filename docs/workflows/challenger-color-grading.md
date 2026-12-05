# Challenger colors

Challengers in Archstiletto mode force **Secondary/outer clothing to blue `#2F3FB7`**
using FTE custom-skin `q1lower`. Primary/body colors remain the
player's own. Saved userinfo is untouched. Ordinary cel lighting stays active,
and the boss retains its enforced charcoal textures.

`HeroCel.qc` selects a cached custom skin per material/bodygroup configuration
and team role. `HeroPlayerSkinData` shares bodygroup and Collier material setup
with `_UpdateGeomset`. Role changes select the normal skin again. No new entity
fields or network layout changes are needed; rebuild the client and refresh
`base/csprogs.dat`, `base/maps/ftew_client.dat`, and `base/maps/parallel_client.dat`.

The native `test_challenger_colors.py` compares all four heroes against ordinary
rendering with an explicit `#2F3FB7` Secondary override, checks Primary changes,
and verifies the matching scoreboard team color, real team membership, boss
exclusion and spectator exit. The ruleset uses RGB `[47, 63, 183]`; rebuild
`base/progs/archstiletto.dat` after changing it.

## Retained experimental grading (inactive)

The blend code and material variants below are preserved for later reuse.
`HeroCel_AddEntity` no longer selects them.

The reference is the user's Clip Studio Paint stack: a solid `#00C1FF` layer
in Vivid Light followed by the same color in Hue. Current strengths are
**10% Vivid Light and 25% Hue** (the original reference used 33% each). The shader
uses color burn/dodge for Vivid Light and the nonseparable saturation/luminosity
Hue operation. This intentionally lifts dark colors into blue and desaturates
warm colors toward purple, while retaining the distinction between player colors.

## Implementation

- `base/glsl/challenger_grade.h`: shared blend math. FTE external includes are
  rooted at the game directory, so callers use `glsl/challenger_grade.h`.
- `base/scripts/challenger_colors.shader`: `#CHALLENGER` variants of Killer7,
  stock skin shading, and the retained optional Joker gradient shader.
- `killer7_skin.glsl`: grades the material before cel gradation, toon ramp,
  shadow filtering and entity modulation. The stock and optional Joker paths
  retain their final-color grading before world fog.

No model textures, saved userinfo, or networked fields change. Rebuild the client
and update `base/csprogs.dat`, `base/maps/ftew_client.dat`, and
`base/maps/parallel_client.dat`. Restart FTE to reload the shaders and client.

## Validation

`python Tools/stiletto/test_challenger_colors.py` exercises the active blue skin
selection. Its screenshots compare an explicit `#2F3FB7` Secondary reference (top)
with the live Challenger role selection (bottom), including swapped user colors,
cel shading off and the optional Joker material. The independent blend function
still checks the original reference samples for the retained shader math.

## Engine requirement: skin overrides before material replacement

FTE must resolve `q1upper` / `q1lower` in `CSQC_EntToRender` before handing
an entity to model-specific rendering. GoldSrc replacements (Collier) bypass
the alias renderer's late color assignment, and alias surface mappings can
return before that assignment too. This made forced color depend on the model
and surface path. `Tools/stiletto/fix_csqc_skin_colors.py` applies the fix to the
canonical WebCore engine worktree; rebuild with `build_engine.sh`.

The regression now additionally compares Challenger rendering to a separate
frame with actual `#2F3FB7` Secondary userinfo. It fails for Collier on the old
engine and passes on the patched engine. Comparing two custom skins alone
was insufficient because both could silently ignore the same color override.
