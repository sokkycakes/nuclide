# Paige Plot Armor on guard

The supplied Bookworm/Paige shield asset is rendered by native FTE client QuakeC
while a player's replicated `m_heroGuardState` is active. A green ring around
the feet, a green model tint, and a silhouette outline remain visible even
at zero HP; each remaining `m_heroGuardHP` adds
one orbiting shield. This is a guard visual
for every hero, not a new ability or a change to directional damage blocking.

## Trying it

Restart the FTEW playtest after rebuilding client code. Load any gameplay map
and hold the existing guard binding (currently **Q**). For console testing,
use `+hero_guard`, close the console, then use `-hero_guard` to release.
`pm_thirdPerson 1` shows the ring and remaining orbiting shields around the player;
`pm_thirdPerson 0` restores first person. Other clients receive guard state
through the existing player networking fields.

`cg_guardFX 0` hides the effect on that client without changing guard gameplay;
`cg_guardFX 1` restores it. `cg_guardFX_debug 1` logs guard visual transitions,
entity numbers, positions, collision bounds, and changes in shield count.

The normal `ai.bsp` path also requires the corrected player render callback
and linked shield positions; see [the BSP guard visibility fix](../solutions/runtime-errors/guard-shields-invisible-on-bsp.md).

## Native implementation

- `src/shared/game/HeroGuardFX.qc` submits one render copy per remaining guard HP of
  `models/vfx/paige_plot_armor.iqm`, at radius 30, rotating 45 degrees per
  second. Slots are equally spaced using maximum guard HP (180 degrees for
  the normal two-HP capacity), so losing HP never snaps surviving shields
  to new angles. Model scale is 0.7. The center is 14 units below the
  player's current eyes (50 above the feet with the standard 64-unit standing
  eye height), so crouching follows naturally. Remote visual extrapolation uses
  the same rendered origin as the player's body and never changes network state.
- A native, unlit green ring follows the player at collision-box bottom + 2
  units, including crouching and jumping. It has inner/outer radii 35/38,
  64 segments, and a two-sided additive material with normal depth testing.
  It remains visible for the entire guard state, including empty guard.
- `HeroGuardFX_DrawModel` adds a green tint and silhouette outline to the
  actual animated player model after finalizing the camera visibility flags
  and remote render origin. The outline uses an expanded back-face shell
  (1.5 units); the tint uses a faint additive pass at the original surface
  depth, preserving the skin. Both respect world depth and first-person body
  hiding. All temporary render fields are restored after submission. These
  passes follow guard state at every HP value and use the same release fade.
  `View_DrawViewModel` reuses these passes for right/left viewmodels and all
  additional model parts after their normal draw. A 0.2-unit shell gives the
  close-up viewmodel a finer edge than the 1.5-unit world-model shell. It keeps their first-person
  depth flags, animation, and existing hide/holster/third-person gates.
  Guard state transitions are shared so drawing the viewmodel before the
  player cannot restart the fade or delay a release.
  At zero HP, their colors switch to 30% HSV saturation while preserving hue
  and value, and both passes use 50% of their normal opacity (outline 0.45,
  tint 0.15 before fades). Positive HP restores the original colors and opacity. The foot
  ring keeps its original color at every HP value.
- Guard fades in over 0.12 seconds and fades out over 0.25 seconds on release.
  At zero guard HP, shields disappear immediately and body-glow emission stops,
  even while guard remains held; the green state ring stays visible. Releasing and raising guard preserves the
  remaining HP, including zero. HP is restored by respawning; arena round setup
  respawns competitors through that same resource-reset path. A raise after
  that reset shows the shields again. Existing short-lived glow particles finish naturally. Death,
  fake spectating, and disabling the effect hide shields, ring, tint, and outline immediately.
  The owned scratch model entity is removed with the player.
- `base/particles/paige_plot_armor.cfg` supplies a short-lived native green
  body glow. `base/textures/vfx/paige_plot_armor/*.mat` are unlit, two-sided,
  additive FTE materials. Model and particles are precached at renderer startup.
- Held guard input sends a refresh every 0.4 seconds from client input handling.
  Previously the press set guard once and the server's existing 1.5-second
  lost-input timeout silently ended it. Release still sends immediately; the
  timeout remains in place.

## Asset conversion and limits

Run `python Tools/stiletto/import_paige_plot_armor.py` to regenerate the IQM
and textures from `worldsrc/assets/deadlock_decomp/bookworm_shield.gltf` and
its adjacent files. The converter preserves the original Source-unit, Z-up
vertex data, UVs, and two illustrated textures, bypassing the glTF root's
meter/axis conversion wrapper. Output: 6,991 triangles, two materials.

This is an authored native port, not a general Source 2 particle importer.
`bookworm_shield_symbol.vpcf`, `bookworm_shield_flow_energy.vpcf`, and the
original `glow07.vtex` are absent from the supplied assets. The first two
children are omitted; the body glow uses a local radial texture. Source 2
shader operators are not reproduced exactly. Guard's actual damage rules
remain directional even though the visual surrounds the player.

## Building and validation

`Tools/stiletto/build_gamecode.ps1` rebuilds the editor's native framework and
client programs. For isolated tests, compile `base/src/client/progs.src` into
`base/maps/guard_fx_test_client.dat` and `base/src/server/progs.src` into
`base/maps/guard_fx_test_server.dat` using `Tools/stiletto/compile_map.ps1`.
Then run:

```text
python Tools/stiletto/test_guard_fx.py
python Tools/stiletto/test_guard_fx_remote.py
python Tools/stiletto/test_guard_fx.py --installed-map ai --depletion
```

The first test exercises real guard input, a hold longer than the server
timeout, movement, release, and both camera modes. The second connects a
separate local client and checks the remote player's effect before, during,
after movement, and after release. Each script reports pass/fail; render
captures and runtime logs are written under `worldsrc/build/paige_plot_armor/`.
The scripts terminate only the engine processes they launch and disable
automatic configuration saving.

The depletion test applies two real one-point damage inputs while guarding as
Vagrant on `ai`, releasing/re-raising between hits to verify that partial HP
does not refill. It checks visibility with one HP remaining, no shields at
zero HP while the state ring stays visible during the hold and movement, and
no refill after another release/raise. A downward camera checks the ring in
both camera modes; release must clear the effect. Debug output must show
shield counts changing from two to one to zero.
It then kills and respawns the player and checks that guard is restored. Logs
must confirm server absorption and the client's replicated `guard=1 hp=0` state.

Validation on 2026-09-14: both gamecode compilations succeeded; the local
test passed all 11 captures, sustained guard, movement, both camera modes,
and release. The second client repeatedly stopped progressing just after
`CSQC_WorldLoaded`/MOTD, before the host started guarding. This occurred
with both player and spectator observers and with WebCore menus disabled.
The remote test reports failure and saves its log; multiplayer rendering
is wired but remains unverified. Do not treat a local third-person capture
as proof of a remote-client render.

Published outputs for this port are `base/maps/ftew_client.dat`,
`base/maps/ftew_framework.dat`, and `base/csprogs.dat`. Original binaries are
backed up under `worldsrc/build/paige_plot_armor/before_*.dat`. Existing running
clients retain their loaded code; restart the playtest to use the new build.

Guard ring update, 2026-09-14: the client compiled and was published to both
main and editor client programs. The installed `fteqw64.exe` depletion test
passed all 14 captures on `ai`: two/one/zero shield counts, ring-only empty
guard while moving and re-raising, release cleanup, and restored shields after
respawn. First-person ring captures look down toward the feet. Evidence is in
`worldsrc/build/paige_plot_armor/installed/depletion/`.

Guard model highlight update, 2026-09-14: compilation and all 14 installed
`ai` depletion captures passed. An additional head/shoulder crop above the
ring confirms visible model highlighting at zero HP, with release clearing
the effects. The captured third-person pose shows the tint and expanded
silhouette, while first person retains normal body hiding.

Empty-guard desaturation update: the client compiled and the installed `ai`
depletion test passed all 14 captures. Visual inspection confirms a pale
green outline/tint at zero HP while the ring remains vivid green.

Viewmodel guard update: the shared model-highlight client compiled and passed
all 14 installed `ai` depletion captures, including an isolated weapon-tip
check above the ring/HUD at empty guard and after release. Visual inspection
confirms a fine outline and tint in first person, pale and half-opacity at
zero HP, with normal green returning on respawn. The main and editor client
programs are both published.
