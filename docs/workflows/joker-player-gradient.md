# Joker: baked gradient and player colors

Joker/Vagrant uses real baked texture layers with the existing Killer7 cel
shader. Primary (`topcolor`) colors the body, face, hair, shirt, trousers,
gloves, boots and knife. Secondary (`bottomcolor`) colors the jacket shell,
sleeves, collar, lapels, tails and buttons. Source painted RGB is discarded;
the source UVs and alpha cutouts are retained.

All parts use the same bind-pose height range, -36.006 to 42.263 game units,
with a smoothstep brightness gradient from 0.24 at the feet to 1.0 at the top.
Because this is baked, it moves with the skin when posing or animating;
it does not recalculate from posed height. Both body LODs are baked separately.

## Assets

- `base/models/player/joker_colors/*_shirt.png`: primary grayscale gradient.
- `base/models/player/joker_colors/*_pants.png`: secondary grayscale gradient.
- Unsuffixed PNGs: black additive base with original alpha cutouts, as required
  by FTE's standard upper/lower color-layer convention.
- `*_neutral.png`: combined, viewable grayscale gradient for DCC use.
- `base/scripts/joker_colors.shader`: explicit diffuse/upper/lower maps for
  each mesh. Stock and Killer7 shading both use these texture layers.
- `base/models/player/joker.iqm`: material references point to the baked maps.
  Positions, UVs, triangles, weights, 132 joints, 23 animations and 918 frames
  remain byte-identical. Vertex-color jacket masks are retained for the optional
  procedural shader.

`base/autoexec.cfg` no longer resets both player colors to gray on startup.
Those first-run defaults live in `base/default.cfg`, before saved settings load.
The WebCore settings panel already converts its color picker to FTE RGB values.

## Retained procedural shader

The earlier shader is kept in `base/glsl/joker_gradient.glsl` and
`base/scripts/joker_gradient.shader`. `cg_jokerGradient 1` opts into it for
experiments. It defaults to **0**, so Joker uses the baked textures and normal
cel shading. `r_joker_gradient_dark` and `r_joker_gradient_light` affect only
this optional procedural mode.

`cg_killer7Cel 0` disables cel shading while retaining the baked gradient and
both player colors. Enable cel shading with `cg_killer7Cel 1`.

## Rebuilding

1. Extract packed source images (only alpha is used), without changing the
   source scene. Run Blender with `--background --factory-startup`, the source
   `joker.blend`, and `--python Tools/smash-animator/extract_joker_alpha.py`.
2. Run `python Tools/smash-animator/prepare_joker_colors.py` on a fresh IQM to
   add the optional procedural jacket mask if needed.
3. Run `python Tools/smash-animator/bake_joker_colors.py` (numpy and Pillow).

The first bake keeps its IQM source in
`Tools/smash-animator/output/joker-before-texture-bake.iqm`. Subsequent bakes
rebuild from that source and reject unexpected changes to the live IQM, rather
than overwriting a new export. After a deliberate re-export, review its geometry
and replace that bake-source backup. Source alpha extraction lives under
`output/joker-source-textures/`; reports and backups are not shipped.

The bake checks for conflicting body/jacket UV coverage. The current UV layout
has no color-channel conflicts. Repeated UVs within a mesh agree in height to
within 0.35 game units (under half a percent of the full gradient range).
Island colors are padded for filtering. No new rig or animation export is needed.

Changes to `HeroCel.qc` require rebuilding `base/csprogs.dat` and copying it to
`base/maps/ftew_client.dat` and `base/maps/parallel_client.dat`. No networked field
layout or server/rules code changed. Restart the game to reload the IQM,
textures, material scripts and client program.

## Validation

`python Tools/stiletto/test_joker_live_colors.py` launches a local FTE deathmatch,
selects Vagrant through the real server command, and captures the real player's
third-person model. It then draws that same player in a stable inspection view,
preserving/restoring all modified entity fields, and changes the same RGB cvars
used by settings. It checks body/jacket color swapping, neutral top-to-bottom
brightness, cel-shading differences and unchanged cutout silhouettes.

Evidence under `Tools/smash-animator/output/`:

- `joker_live_gameplay.png`: actual spawned player in the map.
- `joker_live_colors.png`: RGB body/jacket, neutral, and rear inspection views.
- `joker_live_swapped.png`: the same player's two RGB colors swapped live.
- `joker_live_uncel.png`: baked gradient with cel shading disabled.
- `joker-live-render-report.json`, `joker-texture-report.json`: checks and hashes.

`Tools/stiletto/test_joker_gradient.py` still exercises the optional procedural
shader. Its older palette-based preview alone does not verify gameplay behavior.
