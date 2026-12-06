# Source-style chat font

Follow-up: chat now stays at 12 physical pixels across window sizes; see
`2026-09-15-fixed-pixel-chat-font.md`.

## Change

`base/fonts/chat.font` now uses installed `tahoma.ttf`, with the shipped
`fonts/IBMPlexSans-Medium.otf` as glyph/font fallback, at the existing size 12.
Monochrome FreeType rasterization and a one-pixel black outline give the chat
crisp edges and contrast over gameplay. No system font is copied into the game.
The QC HUD kill feed also uses this font definition. Console, menus and WebCore
fonts are unchanged.

The local Source reference
`D:/c drive/Godot/stiletto-proto/sourcesdk_reference/AlienSwarm/l4dresource/chatscheme.res`
defines HL2ChatFont as regular Tahoma, small resolution-dependent sizes and a
drop shadow. This is a visual approximation of that treatment: FTE's existing
outline is used instead of Source's directional drop shadow. The provided TF2
screenshot alone does not establish its exact font or custom HUD settings.

## Engine support

Added `?mono=1` / `?mono=0` font-path options to `Font_LoadFont` in
`engine/gl/gl_font.c`, in both the canonical FTE tree and its active
`_worktrees/webcore-cpu-renderer` tree. This selects the existing `FONT_MONO`
FreeType path per font. Without the option, existing behavior is preserved.
QC's loadfont builtin did not previously expose the console command's mono
option. The companion patch records only this change, independently of other
engine work in those trees.

Rebuilt with `Tools/stiletto/build_engine.sh` and installed as root
`fteqw64.exe`; the build also produces `fteqw-world.exe`.
The previous root executable is saved under
`worldsrc/build/chat-font/fteqw64-before-chat-font.exe`.
Restart the local game to use the new engine and font definition.
The launcher distribution has not been republished.

## Verification

- Engine release build passed.
- An isolated MenuQC preview used the actual engine loadfont/drawtextfield
  paths at 760 x 460 with `r_font_linear 1`, matching the saved filtering setting.
- Compared the previous Plex Mono font, monochrome Tahoma, the shipped Plex
  Sans fallback alone, and Tahoma with `mono=0` as a smoothing control.
- Visually checked the screenshot: proportional widths, sharp monochrome
  strokes, black outline, colored names, digits and accented Latin characters.
- Engine log confirmed Tahoma and both shipped Plex fonts loaded successfully.
- This is a renderer preview; gameplay placement and non-Latin coverage were
  not tested. Existing chat placement and sizing code are unchanged.

Preview and reproducible fixture:
`worldsrc/build/chat-font/base/chat-font-comparison.png` and `probe.qc`.
