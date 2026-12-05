# Collier's Godot bullet

Source: `worldsrc/assets/bullet.tscn`. Edit the capsule, flare, and procedural
gradient in Godot, then rebuild with:

```powershell
python Tools/stiletto/build_collier_bullet.py --godot "PATH/TO/Godot_console.exe"
```

The exporter evaluates Godot's primitive mesh arrays and parent transforms,
bakes the linear GradientTexture2D, and writes a two-surface IQM through the
bundled `Tools/iqmtool64.exe`. Material UV scaling is baked into the mesh.
The opaque capsule stays unlit; the flare is unlit, additive, and double-sided.
No Godot runtime is required in the game.

Godot +Z maps to the projectile's +X (180-degree visual correction).
The visual is now 60% of its original export size: length 29.82397 and width
14.91198 game units. It stays centered inside the previous collision hull.
Original scene proportions are preserved.
The larger flare is visual only and extends behind/around the capsule.

Runtime assets:

- `base/models/projectiles/collier_bullet.iqm`
- `base/models/projectiles/collier_bullet/body.png` and `flare.png`
- `base/scripts/collier_bullet.shader`
- `projectile_collier` in `base/decls/def/weapons/collier_sidearm.def`

The build verifies the actual exported capsule vertices against Godot's
bounds. Gameplay collision stays at its previous size by default; only use
`--sync-collision` when explicitly changing collision to the new visual size.
Runtime modelscale is 1, because visual scale is baked. `rotate_collision_bounds`
encloses the configured gameplay hull at the firing angle; it is an axis-aligned
box, not mesh-exact collision. The trail is independent of visual resizing.

Validation:

```powershell
python Tools/test_projectile_collision.py
python Tools/test_collier_bullet_preview.py
```

The first runs native launch/collision checks. The second renders an isolated
FTE preview to `base/collier_bullet_preview.png`. Intermediate geometry and
export reports live in `worldsrc/build/collier_bullet/`.
Restart the game after re-exporting to refresh cached models and materials.
