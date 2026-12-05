# Original chat restored; pixel font is optional

`cg_chatPixelFont` controls chat appearance:

- `0` (default): the original IBM Plex Mono font, size 12 in HUD units, with
  normal resolution scaling.
- `1`: the experimental Tahoma/Plex Sans treatment, size-12 glyphs enlarged 2x
  to a fixed 24-pixel display size, monochrome with a one-pixel outline.

Changes apply on the next chat draw. Use `seta cg_chatPixelFont 1` to save the
optional mode, or `seta cg_chatPixelFont 0` to save the original mode.

## Implementation

Restored `base/fonts/chat.font` and moved the experimental definition into
`base/fonts/chat_pixel.font`. `Chat_Reload` caches both fonts; `Chat_Draw`
selects the font from the cvar without reallocating fonts on each toggle.
The kill feed and vote text retain their original font regardless of this
chat-specific toggle. Engine support for the optional font parameters remains
available, and is unused by the restored original font.

## Verification and installation

- Production client code compiled successfully (existing warnings only).
- An isolated MenuQC fixture includes the production `font.qc` and `chat.qc`.
  Its only stub is the unused vote key-label helper. It exercised the real
  font definitions, automatic cvar binding, and Chat_Draw path.
- At 760 x 460 and 1520 x 920, `0 -> 1 -> 0` restored pixel-identical original
  screenshots. The initial default was tested without explicitly setting the
  cvar. Original chat ink height grew from 24 to 47 pixels as the window grew;
  optional chat ink stayed pixel-identical at 262 x 50 in both windows.
- Both fonts load once; toggling does not call Font_Load again.
- Installed the rebuilt client to `base/csprogs.dat`, `base/maps/ftew_client.dat`
  and `base/maps/parallel_client.dat`, with matching hashes. Previous clients
  are under `worldsrc/build/chat-font-cvar/previous-client/`.

Restart the local game once to load the new client code; subsequent toggles
are live. Launcher packages were not republished.
Fixture, screenshots, log and assertions: `worldsrc/build/chat-font-cvar/`.
