# Hero baked gradients and player colors

The selectable roster uses baked top-light/bottom-dark gradients with the
existing Killer7 cel shading. Joker's optional procedural shader remains intact.

| Hero | Primary | Secondary |
| --- | --- | --- |
| Collier | Body and hair | Vest, shorts, collar, boots, gloves, optional accessories |
| Archstiletto | Face, hair, trousers/legs, axe | Hat, coat, belt, gauntlets |
| Juliet | Base suit, inner limbs, visor | Helmet shell, shoulder/chest/shin/foot plates, arm cannon |

Archstiletto's boss model is an enforced charcoal exception: its diffuse PNGs
contain the fixed dark-gray gradient, and both player-color layers are empty.
Player settings cannot recolor it, with cel shading enabled or disabled.
It participates in the existing cel-shader selection. Scale and animations are unchanged.

## Assets and rebuild

`Tools/smash-animator/bake_hero_colors.py` generates PNG diffuse, `_shirt`, `_pants`
and `_neutral` layers under `base/models/player/hero_colors/`, plus
`base/scripts/hero_colors.shader`. It requires numpy and Pillow. Each character
uses a single normalized body-height range, with a smoothstep gradient from
0.24 to 1.0. The baked gradient moves with the animated skin.

The IQMs are patched only at material references and their text-table headers.
Positions, UVs, weights, bones, animations and frame payloads remain identical.
The baker checks those bytes and retains source backups and reports under
`Tools/smash-animator/output/hero-colors/`. A changed model export is rejected
until the source backup is deliberately reviewed/replaced. Duplicate source
meshes have separate baked maps to prevent UV overlap across surfaces.

Juliet's rigid armor components determine the second color. Archstiletto uses
its separate equipment meshes. Collier's body/hair UV islands determine its
primary mask; the rest is outer clothing. Original painted RGB is discarded;
original alpha cutouts are retained.

Collier's GoldSrc MDL is not re-exported or modified. Its baked images are
applied through an FTE custom skin in `ncRenderableEntity::_UpdateGeomset`,
preserving bodygroup selections. The masked main texture uses its original UVs;
optional backpack/hat skins use the existing 1024-pixel HL atlas layout.
`ncPlayer::ReceiveEntity` refreshes that skin when a player/model changes.
This also clears Collier's mapping when switching to another hero.

Collier as a hero now uses `models/player/collier.iqm` (built from that MDL by
`Tools/build_collier_iqm.sh`). Its body mesh references
`models/player/hero_colors/collier` directly, the same masked UVs, so the IQM
gets the gradient and both player colors without a custom skin. The MDL path
above still applies to jennifer2 as a plain player model.

Rebuild `base/src/client/progs.src`, then update `base/csprogs.dat`,
`base/maps/ftew_client.dat`, and `base/maps/parallel_client.dat`. These changes
add no networked fields and do not require server or rules builds. Restart FTE
to reload cached models/materials and the client program.

## Validation

Run `python Tools/stiletto/test_hero_colors.py <hero>` with `collier`,
`archstiletto`, or `juliet`. Each run selects the actual hero through the normal
server command in a local deathmatch, captures gameplay, then renders the same
player in stable inspection views. It changes the RGB cvars used by settings,
checks that both regions swap colors, compares cel and stock shading, checks
neutral gradient brightness, and verifies matching cutout silhouettes.

The screenshots and per-hero render reports are saved in
`Tools/smash-animator/output/hero-colors/`. Bake reports separately verify the
unchanged IQM animation payloads (Archstiletto/boss: 4 clips; Juliet: 36 clips).
Collier keeps all original embedded and external sequences untouched.

See also `docs/workflows/joker-player-gradient.md` and
`docs/workflows/killer7-character-shaders.md`.
