# Enlarge the size-8 chat glyphs by 2x

The original font is now restored by default. The experimental treatment is
optional via `cg_chatPixelFont 1`; see `2026-09-15-chat-font-cvar.md`.

Current configuration: the user subsequently requested source size 12, retaining
2x enlargement. `chat.font` now uses `raster=12`, `size 24`, and
`rendersize "24 outline=1"`. This configuration-only change uses the existing
engine support; the size-8 verification below records the original implementation.

## Intended appearance

The user clarified that the font should retain its small size-8 letter shapes
while those pixels are enlarged. The earlier fixed size-12 treatment missed
this distinction between glyph rasterization size and physical display size.

`base/fonts/chat.font` now requests a 16-pixel display with
`?mono=1&pixels=1&raster=8`: Tahoma is rasterized at size 8 and each pixel is
replicated into a 2 x 2 block. The existing one-pixel outline is applied after
enlargement. The shared kill-feed font follows the same definition.

## Engine change

Added optional `raster=` to `Font_LoadFont` in both canonical FTE and the active
`workspace/fteqw/_worktrees/webcore-cpu-renderer` tree. The requested display
height is quantized to an integer multiple of the raster height. FreeType loads
the smaller glyph and expands its bitmap by direct pixel replication before
atlas upload. Advances and baseline offsets use the same integer multiplier.
The existing atlas sampler and global font settings are unchanged.

Monochrome, grayscale and BGRA FreeType glyphs support replication. The chat
uses monochrome scalable TTF/OTF glyphs; other formats retain their existing
loading paths. This option does not change fonts that omit `raster=`.

## Verification

- Engine release build passed.
- Compared a size-8 Tahoma source, its 2x enlargement, a native size-16 control,
  the outlined chat, and the bundled Plex fallback in the actual engine.
- Exact pixel test passed: the unoutlined enlarged sample equals the source
  resized with nearest-neighbor sampling (180 x 7 becomes 360 x 14 ink pixels).
- Native size-16 rendering differs from the enlarged size-8 sample as intended.
- Chat's drawtextfield and drawstring paths rendered identical pixels.
- All samples stayed pixel-identical when the same running engine resized from
  760 x 460 to 1520 x 920 with a fixed virtual canvas and `r_font_linear 1`.
- Visually inspected the resulting outlined chat and fallback.

Fixture, screenshots, log and pixel verification script:
`worldsrc/build/chat-font-upscale/`. The companion engine patch applies after the
earlier fixed-pixel patch. Gameplay placement was not separately tested.

Installed the verified local build as `fteqw64.exe`, matching `fteqw-world.exe`.
Previous binary: `worldsrc/build/chat-font-upscale/fteqw64-before-upscale.exe`.
Restart the local game to use the change. Launcher packages were not republished.
