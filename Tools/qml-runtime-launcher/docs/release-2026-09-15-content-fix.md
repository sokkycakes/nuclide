# Stiletto gameplay distribution correction — 2026.0915.0835

The previous sync/publish list updated gamecode, definitions and Web UI but
omitted gameplay media. The archives also inherited old assets from an existing
playtest directory. This left current definitions referring to missing files.

## Changes

- One shared gameplay inventory now feeds sync, publishing and both clean
  archives. It includes sounds, music, models, textures, particles, shaders,
  UI, selected playable maps and their sidecars, and BSP pickup models.
- Development/test maps, editor source assets, saved controls, player identities
  and runtime logs are excluded. Sync preserves existing extra files; the clean
  archive builder copies only the inventory into a new directory.
- Restored warmup music, Juliet's model/materials, charge sounds and orb
  particles/textures, Paige guard meshes/materials and current impact sounds.
- Fresh defaults bind B/M to selectors, Mouse4 to melee and T to chat. The
  canonical default.cfg loads the shipped defaults; existing saved controls
  remain. Users can explicitly reset with `exec default_controls.cfg`.
- Default video settings select script particles and `high tsshaft`, matching
  the gameplay effects used by the development setup.
- Added libjpeg.dll (from the local MinGW libjpeg-8.dll), libgcc_s_seh-1.dll and
  libwinpthread-1.dll. A clean runtime previously could not decode JPEG textures.
- Gamecode build now compiles all eight rules modules alongside client/server
  code, instead of only Duel. Several other mode binaries were from August.
- Both engine executable names receive updates. Incremental manifests retain
  the complete inventory while only changed payloads need uploading.

## Verification

- Sync, publish allowlist and skipped-release regression fixtures pass.
- Native updater installed and SHA256 verified all 4,194 entries of the first
  corrected inventory. Three JPEG runtime libraries were added afterward.
- Clean distribution with only Windows directories in PATH passed 1,690 native
  warmup-music assertions: audible decoded samples, playback progression, loop,
  countdown fade, cancellation and cleanup.
- Clean gameplay runtime rendered Juliet's charged blue orb and Paige guard
  shields, with no QC exception after waiting for player initialization.
- JPEG initialization and unsupported-JPEG errors disappeared with the bundled
  decoder and its dependencies.
- Fresh control bindings were queried in the native engine.
- The archive builder checks every final manifest hash against its bundled
  contents and runs a full 7-Zip integrity test on both archives.

These checks cover packaging and the reported regressions; they are not an
exhaustive multiplayer or all-map gameplay test. Logs and rendered evidence are
retained under build-release/content-fix-evidence/ (ignored development output).

## Published and verified

The public staging manifest exactly matches all 4,197 local entries. Uploaded
3,570 changed payloads, retained 627 unchanged entries, and published the manifest
last. Downloaded and SHA256-verified 32 representative runtime/gameplay files,
including both engine aliases, all eight rules modules and the reported missing
assets. One initial ICU download failed verification; a direct retry and the
subsequent complete verification pass matched the expected bytes.

Both archives were replaced at the existing public URLs and downloaded in full
to verify their SHA256 hashes:

| Archive | Bytes | SHA256 |
| --- | ---: | --- |
| updater.7z | 216716401 | 609c982872923a402800426c9f04729ad5698512608759549ff77efccf4cf41d |
| stiletto-proto.7z | 189695833 | 151df9884dfde372caa2aefbdc9f03c8e1a7770de291edabe7fccee8af3d0f1d |

Local `actual final dist/`, sibling `stiletto-proto/`, both archive paths and
`staging-drop/` now contain the corrected release. Previous versions were kept
in explicitly named backups.
