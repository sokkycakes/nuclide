---
title: Arena entry Figma styling
date: 2026-09-15
tags: [webcore, menu, arena, figma]
---

# Arena entry Figma styling

Implemented [Figma node 183:264](https://www.figma.com/design/TwV4BjYuoh7tbV28O6NP2I/Untitled?node-id=183-264) in `base/data/web/ql-menu/arena-entry.js`, with original exports and a generated local asset pack. The panel remains centered in a 4:3 safe area, and the outer canvas remains transparent in the engine. Arena rasterization now uses the design's native 1024 x 768 resolution while retaining the shared 640 x 480 input coordinates.

Map, names, queue count, phase, and round use the existing snapshot. JOIN QUEUE retains the `join` command for a new entrant and `play` for a spectator. The existing hero, ready, choose-hero, leave-queue, and close commands remain intact. Only Collier, Vagrant, Archstiletto, and Juliet appear. Added Tab/arrow navigation and Enter/Space activation; Escape and the back icon close the selector.

## Verification

- Loaded the actual shipped `ftewebcore.dll` with local `fte://` resource callbacks and a simulated Arena bridge. All image/font resources decoded, with no missing resources or JavaScript errors. Confirmed zero canvas alpha outside the panel before applying a test-only screenshot backdrop.
- Exercised new entrant join, all four visible hero options, hero selection, ready-up, queued/competing choose-hero and leave-queue, spectator re-entry, failed-action feedback, back, and Escape. Spectate also issues the existing defensive close request.
- Playwright checks passed at 1024 x 768, 1920 x 1080, 2560 x 1080, and 640 x 480, including centered letterboxing and correct scaled mouse hit areas. Checked keyboard activation, long-label truncation, singular queue count, an empty first player slot, inactive snapshots, and the unchanged legacy 640 x 480 canvas path.
- JavaScript syntax checks and scoped `git diff --check` passed.

Screenshots and JSON results: `worldsrc/build/arena-entry/`. The bridge was simulated; no new multiplayer game session was launched. This is a runtime web asset change and needs no QC/engine rebuild. Reopen the Arena menu to reload it; packaged playtest copies need their web assets refreshed separately.

The Figma API supplied the full design context, screenshot, original art, and first player plate, then reached its Starter-plan call limit. The static header shader was adapted to cached CPU pixels for WebCore. The existing shipped Trade Gothic condensed font substitutes for the Figma W04 edition. See the artwork README for asset provenance and regeneration.
