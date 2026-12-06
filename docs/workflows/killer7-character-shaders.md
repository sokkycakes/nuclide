# Killer7 Character Cel Shader Port (FTE)

Port of the killer7 (GameCube, sysdolphin/HSD) character material path to an
FTE GLSL program, applied to all four playable heroes.

Source of truth: `D:\Documents\killer7\killer7\Src` — `fujita/c_shader.*`
(`C_ToonShader`, the fallback 3-step ramp), `sysdolphin/baselib/mobj.c`
(`RENDER_TOON`, `HSD_MObjSetToonTextureImage`, TEV expression) and
`sysdolphin/baselib/tobj.c` (`TEX_COORD_TOON`, gradation texgen). No source
code or geometry is copied; only two authored ramp images are extracted.

## Files

| Path | Role |
| --- | --- |
| `base/glsl/killer7_skin.glsl` | GLSL program (vertex-lit ramp lookup, gradation, alpha-masked shade). |
| `base/scripts/killer7.shader` | Forced material `models/player/killer7_cel`: `$diffuse` + toon ramp + gradation. |
| `base/textures/killer7/dan_toon.tga`, `dan_gradation.tga` | Dan's authored ramps, decoded from `Dan_M00.dat` (see `provenance.json`). |
| `Tools/stiletto/import_killer7_ramps.py` | Re-extracts the ramps from the HSD archive (GX RGB5A3 / RGBA8 tiles). |
| `src/shared/game/HeroCel.qc` | `HeroCel_AddEntity()` sets `forceshader` only for the four hero models, only for the base draw. |
| `Tools/stiletto/test_killer7_preview.py` + `Tools/tests/killer7_preview.qc` | Renders all four heroes cel vs. stock and checks shading changed without breaking cutouts. |
| `Tools/stiletto/fix_forcedshader_skin.py` | Engine patch (`gl/gl_alias.c`): a forced program keeps the surface's default textures. |

## How the original works

1. Lighting is evaluated per vertex (`GX_DF_CLAMP`), then `GX_TG_SRTG` turns the
   lit colour's R/G into texture coordinates for the toon ramp.
2. The ramp is an RGBA image. The TEV expression is
   `(1 - TEXA) * diffuse + TEXA * TEXRGB`: the ramp's alpha blends a shade
   colour over the base texture. Alpha never makes the character transparent.
3. Characters with `ToonGraded` materials also sample a screen-projected
   gradation ramp (`TEX_COORD_GRADATION`) as a diffuse stage, with a 0.33
   camera-pitch dead zone, before the toon stage.

## Adaptations for FTE

- The character carries its own key light (`r_killer7_keylight 1`, the
  default), as in Killer7 / No More Heroes, so the bands are present on
  fullbright or flat-ambient maps. `r_killer7_keydir` (default
  `-0.45 0.55 0.7`) is the direction toward the light in camera space
  (x right, y up, z toward the viewer): upper-left, in front. Mode 2 treats
  the same vector as a fixed world-space direction. Brightness fed to the ramp
  is `r_killer7_ambient` (0.2) + `r_killer7_diffuse` (1.0) * N.L.
- `r_killer7_keylight 0` falls back to engine lightgrid lighting
  (`e_light_ambient`, `e_light_mul`, `e_light_dir`) with the same two cvars
  scaling it, since Quake ambient is far brighter than authored GX scenes.
  Overbright is never applied after the ramp.
- Killer7 is Y-up, FTE is Z-up; the gradation pitch reads `-m_view[2][2]`.
- `surfaceparm nodlight` blocks additive realtime-light passes that would wash
  the bands out. `FAKESHADOWS` (r_shadows 2) multiplies after shading.
- `cull disable` is required: the MHP3 hunter's face/hair/chest cutouts are
  double-sided in their stock materials. A forced shader is whole-model, so
  interior back faces inside the hat also become visible (a few hundred
  pixels). Default culling instead loses ~5,000 cutout pixels.
- The forced material must keep each mesh's own skin. Stock FTE dropped IQM
  default textures under `forcedshader`; `fix_forcedshader_skin.py` patches
  the engine worktree (`workspace/fteqw/_worktrees/webcore-cpu-renderer`).
  Collier's `.mdl` and HL upper/lower colormaps are handled by `$diffuse` /
  `UPPERLOWER`.

## Toggle and tuning

- `cg_killer7Cel 0` restores the stock materials at runtime (client cvar).
- `r_killer7_ambient` / `r_killer7_diffuse` shift which band the lit surface
  lands in; `r_killer7_keydir` moves the key light. All take effect
  immediately. Swap `dan_toon.tga` / `dan_gradation.tga` in `killer7.shader`
  to use another character's ramps (re-run the importer with `--source`).

## Validation

`python Tools/stiletto/test_killer7_preview.py --engine fteqw64.exe` compiles a
preview CSQC, launches the engine headless, and writes
`base/killer7_preview.png` (cel) and `base/killer7_stock.png`. It asserts the
GLSL compiled, every hero changed appearance, no cutout pixels were lost, and
silhouettes grew by fewer than 1,000 pixels. Add `--fullbright` to confirm the
key light still bands under `r_fullbright 1`.
