# Panorama patcher UI (recovered)

These files are the front end of the Panorama-based Stiletto patcher that
sokky built outside git. They were extracted on 2026-12-17 from the only copy
that exists: a compiled Linux x86-64 binary named `Stiletto`
(sha256 `25bb833f6061323e8340e48f41f2ff4fc0368029005485e1747f8dd64766e747`,
3,701,128 bytes, GCC 14.2.0 Debian, built in `/workspace/panorama-patcher`).
The binary itself is kept in the private assets repository (see below).

Since 2026-12-17 the Linux launcher draws this UI again: `../src/ui_panorama.cpp`
is a new front end (not decompiled) that drives these files, and its
`--capture` frames match the original build's (frames 1, 2, 4, 5 and 7
pixel-identical; frame 3 differs in 66 pixels at the progress bar's end,
frame 6 in 12 pixels of the "-" build number). See `../README.md`.

## How sure each part is

Labels: **source-confirmed** means the exact bytes came out of the binary.
**Observed** means seen by running the binary. **Inferred** means read from
strings or code, not checked by running it.

| File | Status |
| --- | --- |
| `launcher.xml` | source-confirmed, byte for byte |
| `launcher.css` | source-confirmed, byte for byte |
| `fusion.css` | source-confirmed. Identical to bulwark-engine `data/panorama/styles/qt/fusion.css` (branches ltlxcx and upkyrb). |
| `glyphs/**` | source-confirmed. Xelu controller prompts, CC0 (`licenses/Xelu.txt`). |
| `licenses/*.txt` | source-confirmed. Shown by `Stiletto --licenses`. |

There was **no JavaScript** in the binary's resource table. The launcher has
no Panorama script file. All behaviour (button labels, state changes, glyph
choice, progress text) lives in compiled C++, which is not recoverable as
source. See "Behaviour" below for what was observed instead.

## Files kept private

These were embedded too, but they can't go in this public repository. They
are in `sokkycakes/bulwark-private-assets`, branch
`claude/project-thread-34737d`, under `sources/stiletto-launcher-panorama/`:

- `panorama/art.bmp`: the 1280x720 background with the "stiletto" logo.
  Its origin isn't known, so it's kept private until sokky says otherwise.
- `panorama/fonts/standard_07_57.ttf/standard_07_57.ttf` (family "standard")
  and `.../hooge-0557-regular_ufonts.com.ttf` (family "hooge"): pixel fonts
  with no licence text in the binary. The odd folder name is the real
  embedded path.
- `panorama/fonts/arial.ttf` (family "Arial"): Microsoft Arial, the same file
  as the `ms-fonts` pack (sha256 starts `35c0f3559d8d`). Not copied again.
- `Stiletto`: the original binary.

## Behaviour (observed and inferred)

Running `Stiletto --capture` with no network writes seven 1280x720 frames,
`state1.bmp` to `state7.bmp`, one per UI state (observed). Copies are in the
project files under `stiletto-launcher-panorama/`.

| Frame | Big button | Other buttons | Status line | Extra |
| --- | --- | --- | --- | --- |
| 1 | PLAY | CHECK FOR UPDATES, REPAIR GAME FILES, OPEN GAME FOLDER, QUIT | Ready | keyboard hints |
| 2 | CHECKING... (disabled) | Check/Repair disabled | Connecting to update server... | |
| 3 | CHECKING... | Check/Repair disabled | Verifying installed files... | bar, "Checked 412 of 1250 files" |
| 4 | UPDATING 64% | Check/Repair disabled | Downloading the latest playtest build... | bar, "640 MB of 1000 MB 12 MB/s", build 0925 |
| 5 | PLAY OFFLINE | RETRY replaces CHECK FOR UPDATES | Update server unavailable. Your installed build is ready to play. | |
| 6 | NOT INSTALLED | RETRY focused | Couldn't connect to the update server. Please retry. (red, `.error`) | build "-" |
| 7 | PLAY | as frame 1 | Ready | Xbox glyphs (A, B, D-pad) |

Other facts:

- Header text is "current build: 0926" (observed), from the string
  `current build: ` plus the installed version.
- The "WHAT'S NEW" panel shows the release notes. Placeholders are
  "Checking for release notes..." and "No release notes available." The
  frames show built-in sample notes (Online Hub, Bot matches) (observed).
- The hint bar picks a glyph set from the active controller: keyboard,
  xbox, xbox360, ps4, ps5, switch, steamdeck, steamcontroller. Up, Down,
  Select and Quit use `dup`, `ddown`, `south`, `east` (inferred from strings;
  keyboard and Xbox observed).
- Min and Close are drawn panels in the top right (observed).
- Arial is drawn with Bulwark's gdifont rasterizer. The log says
  "Arial: N glyphs rasterized by Bulwark gdifont" (observed).
- Command line flags in the binary: `--licenses` (prints licences, observed),
  `--capture` (writes the seven frames, observed), `--test` (renders
  headless and exits, observed), `--sync` (runs the updater with no window,
  observed failing offline), `--repair` (inferred).
- The update back end is the existing C updater. Its messages match
  `../src/update.c` and `../src/platform.c` word for word ("Checking for
  updates...", "Up to date. Ready to play.", the state.txt format), so it
  was compiled in, perhaps with edits (inferred). New front-end messages
  include "Stiletto is already updating this installation." (a
  `.launcher/update.lock` file), "Repair game files before playing." and
  "Preview only. No game was launched." (inferred).
- Manifest URL:
  `https://github.com/sokkycakes/nuclide/releases/download/playtest/manifest.json`.
- Libraries linked in: PanoramaEngine (MIT, CitroenGames), QuickJS,
  FreeType, SDL2 2.30.10, libcurl loaded at run time, stb_image.

## Re-extracting

`../tools/extract_panorama_resources.py` reads a launcher binary (it never
runs it) and writes every embedded resource with its path:

```sh
python3 -I tools/extract_panorama_resources.py path/to/Stiletto out/
```

The table is in `.data.rel.ro`. Each 32-byte record holds the name length,
name pointer, size, compressed size and data pointer, and each file is one
zlib stream.
