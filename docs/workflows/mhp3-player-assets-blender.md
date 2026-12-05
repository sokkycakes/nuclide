# Monster Hunter Portable 3rd player assets in Blender

Local setup completed September 16, 2026. See
[the workbench guide](../../Tools/mhp3-blender/README.md).

Launch `Tools/mhp3-blender/Open Male Hunter.cmd` or `Open Female Hunter.cmd`.
Both use installed Blender 4.2 and include a textured Yukumo starter, a working
rig, and 778 preserved Actions. The MHP3 sidebar previews clips and swaps from
1,300 male/female armor, face, and hair packages. The underlying files and PNG
textures are available in the ignored `Tools/mhp3-blender/assets/` directory.

The input is the previously decoded archive under the `mgs` Ghidra project.
Its numbering follows the HD equipment index (+23 in the player model section;
+88 in the later shared-animation section). Do not assume one offset globally.
Each clip has a source archive ID and original slot; valid slot zero must not be
dropped. Body animations use 21 original bone IDs, with separate helper and
accessory bones in Blender. The source archive and Nuclide runtime were untouched.

Reopening both files and evaluating all 778 clips at start/middle/end passed.
749 clips changed at the sampled frames; the remaining clips can include static
poses. Representative swaps were checked for all seven equipment categories.
The per-body reports are in `Tools/mhp3-blender/output/validation_*.json`.
Blender 4.2 actions created by bulk F-curve import need `id_root = 'OBJECT'`
before saving and `use_fake_user = True` to preserve unused clips.

Further game integration still needs selected clips, hero scale/foot offset,
and IQM export. See [the existing IQM guide](../../Documentation/Models/IQM.md).
