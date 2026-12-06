# Juliet Power Beam viewmodel

Imported from the user-supplied Source port at
`D:/c drive/Godot/metroidprime/metroidprime`, using
`assets_output/armcannon/gun.smd`, `c_power_anims`, and the Power Beam VMT/VTF materials.

Runtime model: `base/models/weapons/juliet_armcannon/v_armcannon.iqm`.
Materials: `base/scripts/juliet_armcannon.shader` and adjacent PNG textures.
Juliet's weapon entityDef selects the IQM. The shared weapon firing path plays
sequence 1 for shots below 25% charge and sequence 5 for stronger shots, then
returns to idle. Gameplay projectile definitions and cooldowns are unchanged.

The model has the user's preferred position baked into its geometry and all root
poses: forward -11, right 0, up -2 relative to the original import. Keep
`cg_gunX`, `cg_gunY`, and `cg_gunZ` at 0 to use this default without doubling
the offset. This placement affects only Juliet's arm cannon.

The importer rotates Source -Y forward into FTE +X forward for geometry and root
motion. It converts the supplied VTF 7.2 ABGR/BGRA textures to PNG and preserves
the 8/10 FPS animated material strips. Source Phong/reflection-warp effects are
approximated by FTE diffuse lighting; emissive surfaces remain fullbright.

IQM sequences: 0 idle, 1 fire, 2 draw, 3 charge, 4 charge_loop, 5 charge_fire.
Draw and charging clips are retained for future use; only idle and firing clips
are currently driven by gameplay. Equip keeps the existing no-lock behavior.

Reimport from the Nuclide root (Python with Pillow installed):

```powershell
python Tools/stiletto/import_juliet_armcannon.py 'D:\c drive\Godot\metroidprime\metroidprime'
python Tools/test_juliet_armcannon_preview.py
```

The native FTE preview checks the actual entityDef/model mapping and shared
weapon transitions for charge start, low-charge fire, full-charge fire, and
idle recovery, including the existing 0.5/1.7 second attack locks. Screenshot:
`base/juliet_armcannon_preview.png`. Both client and server compile successfully;
updated binaries are installed in `base/`. Restart the game to load the assets.

## Charging preview

`src/client/juliet_charge_fx.qc` draws a blue core, halo and rotating ring using
the fired orb's existing VFX textures. Charge level drives continuous growth
from 20% to 100% of the chosen maximum. These are cosmetic sizes independent
of projectile size/collision:

- `cg_julietChargeViewSize 5`: base first-person core half-width; all levels now
  receive the requested 1.3 multiplier (maximum 6.5 with the default setting).
- `cg_julietChargeWorldSize 20`: maximum world core half-width.

The view version follows the IQM nozzle attachment including animation, bob,
model scale and gun offsets. The world version follows the animated right arm
and hand, extending 18 units past the hand toward the muzzle. It uses existing
networked charge state; no new network fields or server entities are required.
Charge amount is in `PLAYER_HERO_ACTIONS`, which reaches other players;
`PLAYER_STILETTO` is owner/chase-target-only and must not carry visible growth.
Only active charging is shown. Firing, storing/canceling, death, and spectator
state suppress the effect. First-person rendering hides the corresponding world
orb. Both versions depth-test. The effect uses a two-triangle IQM quad with
`RF_USEAXIS`; first-person copies the gun's `RF_DEPTHHACK | RF_FIRSTPERSON`
flags so both occupy the same depth range. Do not use `nodepthtest` or world
polygons for the first-person orb: they bypass or mismatch the gun's depth.
Scene queues reset on every clear/render, including
multiple views, so no particle trails or effect entities linger after cancel.

`python Tools/test_juliet_charge_preview.py` checks visibility gating, growth,
separate sizes, sockets and scene cleanup, and renders both views at 0/50/100%
in `base/juliet_charge_preview.png`.

The preview uses the actual gun render flags and the live client's 3:2 viewport
aspect. `python Tools/test_juliet_charge_remote.py` launches a dedicated server
and two real clients, verifying remote 0/50/100% charge and release through
normal player delta updates. It captures `base/jc_owner_*.png` through the live
viewmodel path and `base/jc_observer_*.png` from a separate player's camera.
After the charge-field network fix, restart both server and clients together.

The quad is generated with `Tools/iqmtool64.exe
base/models/effects/juliet_charge_quad.iqm worldsrc/assets/juliet_charge_quad.obj`.
The OBJ importer converts the source YZ plane to IQM XZ; the render axes account
for this. Entity shader color/alpha and depth testing are shared by both views.

### Scaled viewmodel alignment

`base/default_video.cfg` sets scale **1.5** and gun offsets **2,2,0**. Earlier
test captures forced scale 1 and offsets 0,0,0, so they were not representative
of normal startup. The remote test now keeps startup settings and logs the
actual values; `--view-scale` is available only for explicit scale regressions.

There was also a real attachment bug: `RenderFXPass` sets `drawflags=0`, so
FTE's `R_RotateForEntity` scales around the model's vertical center. `gettaginfo`
does not apply that scale or pivot shift. Charge positioning now scales the
socket and adds the renderer's matching shift along the rotated model up axis.
The bounds come from the loaded model, not the viewmodel's cleared collision
box. This preserves the existing rendered cannon placement. The preview checks
scale 1.5 with pitch/roll and origin versus center scaling, uses startup scale
and offsets, and verifies the exact 30% first-person increase at five levels.

## Projectile muzzle launch

All Juliet projectile tiers opt into `aim_from_muzzle` in `ncProjectile::Launch`.
The authored IQM idle socket measures `22.567 -4.32909 -8.81332` in model space,
or `22.567 4.32909 -8.81332` in forward/right/up coordinates. Both the low-charge
projectile and charged-orb parent use that offset. This follows FreeHL's
eye-relative projectile offsets (e.g. `../freehl/decls/def/weapons/rpg.def` and
`crossbow.def`) with crosshair convergence added: trace 8192 units from the eye,
then aim from the muzzle toward that hit. A projectile-hull sweep from eye to
muzzle shortens placement beside cover. Close targets never turn shots backward.

The server uses the authored default muzzle; purely cosmetic client gun offsets,
bob, lag and scale do not change authoritative projectile origins. The charging
preview still follows the animated client muzzle. No client position is trusted
for spawning projectiles. Other weapons retain their existing launch behavior.

Native regression: `python Tools/test_projectile_collision.py` (27 assertions,
including muzzle placement, convergence, yaw/pitch, full charge, speed, and thin
cover). The charge preview also compares the projectile offset to the IQM socket.
