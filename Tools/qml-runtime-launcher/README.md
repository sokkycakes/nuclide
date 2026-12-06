# Nuclide QML Runtime Launcher

A Windows launcher template for an editable QML frontend with all Qt runtime
files tucked into a sibling `runtime/` directory.

The visible entry point is a tiny, non-Qt `NuclideLauncher.exe`. It starts
`runtime/qml.exe app/main.qml`. This matters on Windows: an EXE linked to Qt
needs `Qt6*.dll` before its `main()` runs, so it cannot relocate those DLLs into
a subdirectory by calling `AddDllDirectory()` from inside `main()`.

## Release layout

```text
NuclideLauncher/
├── NuclideLauncher.exe   # the only EXE a playtester launches
├── app/
│   └── main.qml          # editable QML frontend
└── runtime/
    ├── qml.exe           # Qt's generic QML interpreter
    ├── Qt6*.dll
    ├── platforms/qwindows.dll
    ├── qml/
    └── qt.conf
```

The bootstrap deliberately has no Qt dependency. Because `qml.exe` lives in
`runtime/`, Windows resolves its Qt DLL imports there automatically. `qt.conf`
sets the local plugin and QML module paths.

## Build the bootstrap

Only a Windows C compiler and CMake are required for this part; Qt is **not**
needed to build the bootstrap.

From this directory in a Visual Studio developer shell:

```powershell
cmake -S . -B build
cmake --build build --config Release
```

For a single-config generator, the output is usually
`build/NuclideLauncher.exe`. For Visual Studio generators it is normally
`build/Release/NuclideLauncher.exe`; copy it to `build/NuclideLauncher.exe` or
pass a matching `-BuildDirectory` to the packaging script.

## Package a private Qt runtime

No system-wide Qt installation is required. By default the packaging script:

1. downloads the pinned Qt 6.8.0 MSVC 2022 x64 component archives directly
   from Qt's public package repository;
2. verifies every archive against its Qt-hosted SHA-1 checksum;
3. downloads the standalone `7zr.exe` extractor from 7-Zip's official site;
4. caches the kit and downloads in `.qt-cache/` (ignored by Git); and
5. uses the kit's `qml.exe` and `windeployqt.exe` to create the private runtime
   below `dist/runtime/`.

It needs only Windows PowerShell and network access for the one-time download.
It does **not** require Python, `aqtinstall`, or a system-wide Qt installation:

```powershell
.\scripts\package-runtime.ps1
```

The downloaded components include Qt Base, Declarative/Quick Controls, Tools,
SVG, and the Qt-provided graphics fallback libraries. Repeat runs reuse
`.qt-cache/`. Pass `-RefreshQt` to discard and redownload the cached Qt archives
and extracted kit. The cached standalone `7zr.exe` is retained.

For offline builds or CI with a pre-provisioned kit, retain the explicit override:

```powershell
.\scripts\package-runtime.ps1 -QtBin 'C:\Qt\6.8.0\msvc2022_64\bin'
```

The script copies `qml.exe`, `app/`, and the compiled bootstrap to `dist/`, then
uses `windeployqt` to collect only the needed DLLs, plugins, QML imports, and,
the MSVC runtime beneath `dist/runtime/`. If `windeployqt` cannot find the
compiler runtime, packaging searches the installed MSVC redist directory and
fails if required DLLs remain missing. The Qt runtime needs no installation.

Start the packaged application with:

```powershell
.\dist\NuclideLauncher.exe
```

## Updater behavior

`app/main.qml` reads `app/config.json`, compares the server manifest version
with `game/version.txt`, and offers an Update button. The native executable's
`--apply` mode downloads and verifies files before replacing them. Uncheck
**Verify checksums** before pressing Update to skip the extra disk read and
SHA256 comparison for that update. Verification is on whenever the app opens;
direct `--apply` runs also keep verification on. `launcher/`
manifest entries install beside the updater; other entries install under
`game/`. Updating the running launcher uses an `.old` rename. Press **Play** to
launch `game/stiletto.exe` (falling back to `game/fteqw64.exe`) with `game/` as
its working directory. Play remains available when offline, is disabled during
updates, and leaves the updater open. Direct `NuclideLauncher.exe --play` also
works. If the game is missing or cannot start, the launcher displays an error.

See [docs/updater.md](docs/updater.md) for the publish scripts and file allowlist.
The shared gameplay inventory includes models, sound, textures, music, effects,
UI and selected playable maps. Development maps and player data are excluded.
`-PreviousManifest` skips unchanged uploads while retaining the complete file
list for clients that skipped releases. `scripts/package-playtest.ps1` builds
both clean archives from this same inventory and checks their manifest hashes.

The native bootstrap links its C runtime statically. The packaging script
bundles Qt's Visual C++ runtime DLLs and fails if required DLLs are missing.

## Qt licensing

This uses Qt's open-source packages. Before distributing a release, include the
applicable Qt LGPL license notices and allow replacement of the loose Qt runtime
libraries in `runtime/`. Review the Qt licensing terms for the exact Qt version
you ship.
