# Native FTE particle editor

Reopen the Godot project after installing this plugin update. Click **FTE Particles** beside Godot's other main workspaces, or use **Project → Tools → Stiletto: Particle editor**.

The editor opens `base/particles/vfx_zoo.cfg` initially. Select an effect, choose a layer, and click **Start preview**. FTE renders the effect and Godot displays those frames in the editor. A separate FTE renderer window remains open while previewing; you can return focus to Godot. Do not minimize the renderer if that stops rendering on your desktop. **Stop** closes the renderer owned by this workspace.

## Editing

- **Effects / layers:** select a named effect; its `r_part +name` blocks are the layers. Duplicate or remove layers, create effects, or preview one layer alone.
- **Properties:** choose All properties, Appearance, Emission, Motion & collision, Lifetime ramp, or Light. Edit numeric values, choose native modes, browse textures, and use color pickers. Hover a property name for its units and behavior.
- **Ramps:** each `ramp` row is one equally spaced lifetime stop. Edit its color, opacity and scale. Add another with `ramp` in the property menu; remove one with ×. The gradient shows the stored color stops. Its appearance is illustrative for `delta`/`nearest` modes; FTE's rendered preview is authoritative.
- **Layer source:** edit advanced native directives and nested shaders, then click **Apply layer source**. Unknown directives and comments are retained. Existing untouched sections are not regenerated when saving.
- **Undo / Redo:** restore document edits. Source text also has Godot's normal text-edit undo before it is applied.
- **Live edits:** applied property changes reach the running FTE preview after a short debounce. They restart the effect. Uncheck Live edits to batch changes; use Restart effect to apply them.
- **Save / Save as:** publish the native `.cfg` file. Previewing uses a temporary copy and does not save your document. An outside file modification blocks overwriting that file; Save as preserves both versions.

Colors in `rgbf` use 0–1. Colors in `rgb` and `ramp` use 0–255. Light RGB can exceed 1. **Lifetime (`die`) uses maximum then minimum**, while scale uses minimum then maximum. These are native FTE values, including its historical particle scale convention. The editor preserves omitted optional values rather than guessing replacements. This project uses 32 Quake units per Godot meter; FTE's Z axis points up.

The **Every (s)** control is the preview emitter interval. For the zoo use explosion **4**, energy **0.05**, impact **1.25**, and fire **0.055**. This interval belongs to the map emitter, not the particle definition; changing the preview interval does not change map entities. Turning **Emit** off stops new particles and lets existing particles finish. Camera distance, orbit and tilt affect the preview only.

To use a saved effect in a map, click **Copy effect name**, then paste it into an `FTEEntity3D` node with classname `info_particle_system`, under `properties.effect_name`. Set `start_active` to `1` and `interval` to the desired seconds between emissions. Export and play normally. For example, the fire station uses `vfx_zoo.fire` with interval `0.055`.

## Current preview scope

### Model particles

After updating, stop the old preview, save your edits, and reopen the Godot project. Select a layer (duplicate it first if you want to retain its sprites), choose **model** in the property menu, and click **+ Add**. Use the **Model** property category to find the controls, then **Browse…** to choose a model inside `base`. A static OBJ or animated IQM is a useful starting point; the model's dependencies must also be available to FTE. Raw Source 2 compiled models/materials are not imported by this picker.

Adding a `model` directive changes that layer from sprites to mesh instances. Other layers remain separate. Set `count` to 1 for one mesh per emission. Multiple model directives in one layer are a random-choice pool, not a collection rendered together; use separate layers for simultaneous meshes.

**Model scale min / max** are multipliers on the model's authored size; set both equal for a fixed size. **First frame**, **Frame count**, and **Frames / second** control its frame sequence and duration. For a static frame, frame count 1 and frame rate 1 give approximately one second. Native model particles use this frame lifetime instead of the sprite `die` setting. Their opacity also follows FTE's temporary-model fade behavior.

Use **Unlit / fullbright** and **Additive glow** for simple luminous geometry. These do not recreate a Deadlock material: the mesh's own native material provides its textures and shader. Model RGB and opacity are separate from sprite color/size ramps. Gravity, spawn offsets, count and initial velocity still affect model emission; other advanced sprite behaviors are not automatically available to native temporary models. Existing model instances finish their frame lifetime when definitions change; Stop and Start gives a fresh preview process.

The native preview now includes FTE's temporary model entities. Its test creates a small OBJ mesh, confirms it is visible, and checks that changing the visual model-scale controls changes its rendered size.

This is FTE's actual particle simulator and renderer, with the game's native textures/materials. There is no Godot particle-system conversion. The studio has a collision floor and an emitter at native `[0, 0, 64]`, pointing upward. Its camera and lighting context differ from a gameplay map, so confirm effects in their final map as well.

Godot receives up to **8 frames per second at 768×432**. FTE continues simulating/rendering at its native frame rate. This initial transport uses a bounded three-image ring on disk, not a shared GPU texture. There is no simulation pause/scrub, deterministic seed control, moving trail emitter, stock Godot particle import, or Deadlock import in this version. Beam/trail definitions can be edited, but a stationary point emitter cannot exercise their moving-trail behavior.

The file importer supports literal `r_part` blocks, including `+` chains and nested shaders. Files that also execute top-level commands or change namespaces can be preserved/edited, but preview reports that they need a dedicated configuration rather than silently evaluating a different script. Texture thumbnails browse loose PNG/TGA/JPEG files under `base`; FTE can still resolve other supported native textures and packed assets by their VFS names. Changing texture pixels or an already-registered embedded shader may require restarting the preview process.

The editor compiles two small dedicated QC programs and creates the studio map on first use. It uses the project's configured FTEW executable and FTEQCC. It does not replace the game's framework or client programs. Each Godot process now has separate control files, image buffers and an effect namespace, so simultaneous editors/tests do not overwrite each other's live preview. The client exits after losing the editor heartbeat for 15 seconds while its view is active.

## Verification

Run Godot with `--path worldsrc --script res://addons/stiletto_tools/test_particle_editor.gd`. The test checks lossless edits, nested shader preservation, base-layer promotion, undo/redo, real native color changes from the color-picker signal, emission stop, process ownership, save publication, and outside-change protection. It leaves the original zoo file untouched. Results and rendered captures are in `worldsrc/build/particle_editor/`.

Runtime diagnostics: `base/fte_particle_preview_<Godot process ID>.log`. Preview support code lives in `worldsrc/addons/stiletto_tools/preview/`; only this isolated client consumes its session's numeric control file.
