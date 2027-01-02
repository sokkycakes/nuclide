# Arena entry artwork

Source: [Figma Arena UI entry, node 183:264](https://www.figma.com/design/TwV4BjYuoh7tbV28O6NP2I/Untitled?node-id=183-264), exported 2026-09-15.

The PNG/SVG files are the original Figma exports. `player-plate.png` is an isolated export of node `184:375`. The lower plate uses matching Canvas geometry in lavender. The symbol combines the original image and slot SVG before applying opacity, avoiding bright overlap seams.

`arena-entry.js` renders the 1024 x 768 design through Canvas 2D. The static header's concentric effect is evaluated once on the CPU using the supplied shader's circle/ring/falloff parameters; no WebGPU runtime is required. Player names use the existing `base/fonts/TradeGothic-Bold.ttf` (W02 condensed edition); Figma names the W04 edition. Body text uses the existing `standard_07_57` face.

After replacing an export, run `python Tools/stiletto/pack_arena_entry_assets.py` from the repository root. This regenerates `arena-entry-assets.js`, including the existing name font. Packed data URLs and in-document image elements allow the shipped WebCore host to decode images for Canvas without remote requests.

## Character selection

Source: [Figma character select, node 186:385](https://www.figma.com/design/TwV4BjYuoh7tbV28O6NP2I/Untitled?node-id=186-385), inspected through Figma Free MCP on 2026-09-15. `character-breadcrumb.png` and `character-backdrop.png` are original exports. The backdrop is shared placeholder artwork, as requested; future hero-specific art can replace it. The large name uses Arial Black in place of the unshipped Berthold Akzidenz Grotesk Bold Extended face.

The separate `(543,56,438,614)` preview rectangle is rendered by FTE after the transparent WebCore page. It displays the selected hero's actual model and idle animation. A normal browser shows the artwork and picker only. Selection changes a local draft and model preview; CONFIRM submits through the existing Arena action bridge. RETURN TO QUEUE returns to the entry view without submitting or spectating.

## Bulwark Panorama port

Bulwark draws this page as Panorama panels (`data/panorama/layout/web/ql-menu/arena-entry.xml` in bulwark-engine) from the same exports. Three pieces are flattened once, at 2x, because Panorama can't draw them: `panorama-header.png` (rotated logos, the concentric ring field and the blue-gray glaze), `panorama-symbol.png` (the arena symbol with its two slots) and `player-plate-lower.png` (the lavender lower plate). After replacing an export, regenerate them with `node Tools/stiletto/arena-entry-panorama/render.js` from the repository root (Playwright).
