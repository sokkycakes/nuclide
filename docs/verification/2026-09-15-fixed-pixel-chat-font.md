# Chat text stays at 12 physical pixels

Superseded sizing: the user clarified they want size-8 glyphs enlarged 2x.
See `2026-09-15-chat-font-integer-upscale.md`. Fixed physical sizing is retained.

## Problem and fix

The Source-style chat font used size 12 in virtual HUD units. FTE multiplied
both the rasterization size and drawing size by the window/HUD scale, so chat
grew with the window resolution.

Added the opt-in font-path parameter `pixels=1` (`FONT_PIXELSIZE`) in both the
canonical FTE tree and active `workspace/fteqw/_worktrees/webcore-cpu-renderer`:

- `Font_LoadFont` rasterizes at the requested physical pixel height, including
  after a renderer restart. This avoids shrinking larger glyphs into blurry text.
- `Font_BeginScaledString` interprets text sizes as physical pixels for this flag.
- Positions and field bounds still use the existing virtual HUD coordinates.
  String-width measurements still return virtual units for callers' alignment.
- `pixels=0` or an absent option preserves the existing scaling behavior.

`base/fonts/chat.font` now opts in with `?mono=1&pixels=1`. Size 12, outline,
colors and fallback fonts remain as before. The shared kill-feed font also uses
fixed pixel sizing. No chat-placement or global HUD-scaling settings changed.

## Verification

Release engine build passed. An isolated MenuQC fixture resized the same running
engine while retaining a 760 x 460 virtual canvas and `r_font_linear 1`:

| Actual window content size | Chat sample ink bounds | Original scaled control |
| --- | --- | --- |
| 760 x 460 | 285 x 14 px | 285 x 14 px |
| 1140 x 690 | 285 x 14 px | 406 x 20 px |
| 1520 x 920 | 285 x 14 px | 543 x 26 px |
| 1920 x 1061 | 285 x 14 px | 629 x 31 px |

Windows reduced the requested 1920 x 1080 decorated window to 1920 x 1061.
Ink bounds include accents and the outline; the configured font size is 12 px.

Pixel comparisons passed: Tahoma chat, the bundled Plex Sans fallback, and the
drawstring path rendered identical cropped pixels at all four sizes. Engine
stringwidth returned an invariant 284 physical pixels. Visually checked a narrow
bottom-aligned wrapping field and the measured-width underline. Existing fonts
without the new option continued to scale in the same fixture.

Artifacts: `worldsrc/build/chat-font-fixed/base/fixed-*.png`, `base/probe.qc`,
`base/probe.cfg`, `check_pixels.py`, `pixel-verification.json`, and engine log.
This verifies renderer sizing and resizing; a gameplay session was not run.

## Local installation

Installed the verified build as root `fteqw64.exe` and confirmed its hash matches
`fteqw-world.exe`. Previous executable preserved at
`worldsrc/build/chat-font-fixed/fteqw64-before-fixed-pixels.exe`.
Restart the local game to use it. Launcher distribution was not republished.

The companion engine patch applies on top of the earlier monochrome-font patch:
`docs/verification/2026-09-15-fixed-pixel-chat-font-engine.patch`.
