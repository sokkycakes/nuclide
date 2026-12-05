---
title: Arena character selection with native model preview
date: 2026-09-15
tags: [webcore, arena, figma, models]
---

# Arena character selection

Implemented [Figma node 186:385](https://www.figma.com/design/TwV4BjYuoh7tbV28O6NP2I/Untitled?node-id=186-385), using Figma Free MCP to read the frame and its design tree. The frame's breadcrumb and background illustration are original exports. The illustration is shared placeholder artwork, per the user's request.

## Behavior

- The centered 1024 x 768 composition has a compact header, four hero cards, pink CONFIRM button, RETURN TO QUEUE, and the selected hero's large name.
- Cards change a local draft and live model preview. Only CONFIRM sends `arena_action:hero:<id>`. The server remains responsible for accepting the hero, spawning, and closing the selector. Duplicate confirmation is briefly suppressed; failed submissions remain retryable.
- RETURN TO QUEUE returns to the entry view without selecting a hero or spectating. Queued and competing state remains intact. The browser fixture preserves queue state when opening CHOOSE HERO.
- The browser shows the artwork and controls. The FTE runtime additionally draws the animated model in the separate `(543,56,438,614)` design rectangle, over the transparent WebCore page.

## Implementation

`src/client/webcore_arena.qc` publishes each hero's inherited `model` and `act_idle`. It restores the global tokenizer between roster entries and splits JSON construction into calls below the engine's eight-argument limit.

The engine changes are in the active `workspace/fteqw/_worktrees/webcore-cpu-renderer` tree. `plugins/webcore/webcore.c` validates `arena_preview:<hero>:<model>:<idle>` against the allowed hero roster and a restricted metadata grammar. Its two-pass query handling executes a local command only when the reply buffer is supplied. Preview requests never send a server command.

`engine/client/m_webcore_menu.c` renders the selected model after the menu image. The preview uses the same centered 4:3 rectangle as the page and clears on menu release. IQM/alias fitting samples the first idle pose once; Half-Life models use the idle sequence bounding box because gameplay can reset the model's general bounds to zero. Renderer refdef state is restored afterward. A scoped engine/plugin patch accompanies this note.

## Verification

- Engine and WebCore plugin built successfully. Plugin tests cover valid previews, clear, size-only and short-buffer queries, unknown heroes, traversal, and malformed command metadata.
- Client compiled successfully with 45 existing warnings. Server and Duel rules were rebuilt for the local live-game smoke test without source changes.
- The actual shipped `ftewebcore.dll` decoded all assets and fonts with no JavaScript errors or missing resources. Tested draft-only selection, confirmation, duplicate suppression, queue return/re-entry, failure/retry, empty roster, and Escape.
- Browser checks passed at 1024 x 768, 1920 x 1080, 2560 x 1080, and 640 x 480. Verified letterboxing, scaled card hit areas, and keyboard confirmation.
- Native renderer screenshots cover all four actual hero models. Two Vagrant screenshots differ within the preview region, confirming animation. The model is composited without an opaque viewport background.
- A local `duel_alley` session used real server/client state: join opened the picker, selecting Collier produced the server's `hideArenaSelectionMenu` acceptance, CHOOSE HERO reopened the preview, and spectate closed it. The final run had no QC exception or host/server error. UI bridge calls were checked separately in the WebCore harness; the live smoke drove the equivalent game commands through the console.

Artifacts, scripts, screenshots, logs, checks, and runtime hashes are under `worldsrc/build/character-select/`. Earlier failed smoke attempts exposed the eight-argument JSON issue and zero model bounds; the final saved live log contains the passing run.

## Installed runtime and remaining asset work

Installed `fteqw64.exe`, `fteplug_webcore_x64.dll`, and matching client code at `base/csprogs.dat`, `base/maps/ftew_client.dat`, and `base/maps/parallel_client.dat`. Previous engine/client copies are under `worldsrc/build/character-select/previous-runtime/`; the previous plugin is `fteplug_webcore_x64.dll.before` beside that folder. Restart the local game to load the new engine and client code. Launcher packages were not republished.

Vagrant's IQM references texture files absent from the current project, so its preview uses the existing untextured material appearance. The other models use their current game assets. The large display name uses Arial Black in place of the unshipped Figma display font and shrinks horizontally for long hero names. Hero-specific background illustrations remain future artwork.
