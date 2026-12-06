# Stiletto Updater — System Overview

**Location:** `Tools/qml-runtime-launcher/`
**Stack:** QML UI (Qt Quick) + native C apply (WinHTTP, BCrypt)
**Distribution:** Single `NuclideLauncher.exe` that either boots the QML UI or runs `--apply` mode.

---

## Architecture

```
NuclideLauncher.exe
├── Normal mode (no --apply flag):
│     → reads its own location
│     → launches runtime\qml.exe app\main.qml
│     → QML updater window appears
│     → user sees progress, presses Update
│
└── Apply mode (--apply flag OR apply.request file present):
      → same binary, different entry point
      → downloads manifest.json from server
      → Phase 1: skips manifest entries whose local file already matches
        size (when present) and SHA-256; downloads the rest to <dest>.partial
        on one WinHTTP session, up to 4 files at a time
        (default dest: game/<path>; launcher/... → install root beside exe)
      → SHA256 is computed while each file is written when Verify checksums is on
      → Phase 2: atomically renames all .partial → final path
      → writes game/version.txt
      → writes apply-status.json for QML to poll
      → exits

The QML UI polls apply-status.json every 250ms to show progress.
```

Status strings are JSON-escaped, including Windows path separators. Download
labels show the current file and file count before connecting to its URL.
Progress covers the whole update: files share the first 95% equally (with byte
progress within each file still downloading). A file already on disk counts as
soon as its hash matches. Byte progress is written a few times a second. 100%
is reported only after installation completes.
Fetching the manifest starts at 0% rather than reaching 100% before files begin.

Each failed payload gets up to three attempts, waiting one then two seconds
between attempts. Errors identify the file and HTTP status or Windows operation
and error number. Other payloads continue downloading if a file exhausts its
retries. The game phase is installed only once every payload in that phase has
succeeded, and `version.txt` is not advanced on failure.

Completed `.partial` downloads survive an unsuccessful or interrupted run.
Pressing **Retry** rechecks them against the current manifest's SHA-256 and size,
then downloads only missing or damaged files. Cached downloads are always
hashed, even with **Verify checksums** off; entries without hashes cannot reuse
the cache. This resumes at file boundaries, not within an incomplete file.
Fresh downloads must match the manifest size even when checksums are disabled.
The native regression fixture is `scripts/test-download-recovery.py`.

## File Layout (installed client)

```
NuclideLauncher.exe
runtime/
└── qml.exe          # Qt QML interpreter (bundled)
app/
├── main.qml         # updater logic (controller)
├── MainForm.ui.qml  # updater layout (Design Studio form)
├── config.json      # manifest URL + local version path
├── fonts/
├── images/
└── imports/
game/                # ← the actual game install (default manifest dest)
├── fteqw64.exe      # the engine binary
├── version.txt      # version string, e.g. "2026.0727.0452"
├── fteplug_cef_x64.dll       # CEF plugin (when changed)
├── fteplug_webcore_x64.dll   # WebCore plugin (when changed)
├── resources/icudt67l.dat    # WebCore ICU (required with WebCore)
├── base/progs.dat            # compiled game progs (when changed)
├── base/decls/               # entity defs (when changed)
└── base/data/web/            # web UI assets (when changed)
NuclideLauncher.exe.old       # previous launcher exe; deleted on next UI launch

apply.request        # "1" verifies; "skip-checksums" skips hashing; "play" launches game
apply-status.json    # progress file: apply process writes, QML polls
```

The QML uses XMLHttpRequest to read/write local files (enabled via
`QML_XHR_ALLOW_FILE_READ` and `QML_XHR_ALLOW_FILE_WRITE` env vars).

**Verify checksums** is checked whenever the updater opens. Uncheck it before
pressing Update to skip hash verification for that update. When it is on, the
hash is computed as the file is written, so a match does not reread the file.
The choice stays in effect for this window, including retries. Direct `--apply`
runs, legacy `"1"` requests, and unrecognized requests still verify checksums.

**Play** launches `game/stiletto.exe`, falling back to `game/fteqw64.exe`, with
the game folder as the working directory. It stays available when the update
server is offline and is disabled while applying an update. The updater stays
open. Missing game files or launch failures produce an error dialog. The native
`--play` option also launches the game without opening the updater UI.

## Version Comparison

### Rule

Version strings are **opaque tokens**. The updater does:

```javascript
if (localVersion === remoteVersion) → "up to date"
if (localVersion !== remoteVersion) → "update available"
if (localVersion is empty)          → "nightly" (first install)
```

### Where versions live

- **Client:** `game/version.txt` — plain text, one line, just the string.
- **Server:** `manifest.json` key `"version"` — same string.
- **Publish script:** both are generated from a single `-Version` argument.

### Convention

`publish-staging.ps1` generates date-based versions by default:

```
2026.0727.0452   # July 27, 4:52 AM
2026.0727.1615   # July 27, 4:16 PM
```

Numeric dotted versions are compared component by component. An older server
version does not enable Update or get labeled a new build. Equivalent versions
(including trailing zero components) count as up to date. Custom labels passed
with `-Version` remain installable when different, but are described as a
different build because their ordering is unknown.

---

## Publishing a Build (Developer)

### Quick (sync + publish + upload)

```powershell
# From Tools/qml-runtime-launcher/
.\scripts\publish-staging-upload.ps1
```

By default this:

1. **Builds** the current native updater in Release mode and replaces the local
   `NuclideLauncher.exe`. A normal PowerShell window is sufficient when the
   Visual C++ build tools and CMake are installed.
2. **Refreshes** `updater.7z` with the current executable and app source, checks
   the packaged hashes and configured manifest address, and uploads it. The
   existing archive supplies Qt dependencies, fonts, and bundled gameplay.
3. **Syncs** the nuclide repo into the sibling playtest drop folder
   (`../stiletto-proto` next to the nuclide root) using the allowlist in
   `sync-playtest-drop.ps1`.
4. **Scans** that drop plus launcher files (`NuclideLauncher.exe`,
   `app/main.qml`, `app/MainForm.ui.qml`, `app/config.json`) into
   `staging-drop/manifest.json`.
5. **Uploads** only files whose SHA256 changed since the previous manifest
   (if supplied) to the download server over SFTP. Moving to a new host or
   directory uploads a complete baseline even when the file hashes match.

### Publish only updater changes

```powershell
.\scripts\publish-staging-upload.ps1 -UpdaterOnly
```

This rebuilds and publishes the updater archive and all four launcher self-patch
files. It reads the live manifest through the saved SFTP connection, preserves
its gameplay entries and URLs, and
publishes a new version so installed clients offer Update. It does not sync local
game changes. The archive retains its bundled game's existing version, allowing
it to catch up through the live updater normally. `-Version` and `-Notes` can
describe the release explicitly; the version must differ from the live version.

An existing `updater.7z` is required for an updater refresh. For a new complete
distribution, run `package-playtest.ps1` first. That script now overlays the
current source executable and app onto the supplied Qt template, so a stale
`dist/` controller or server address cannot silently enter a new archive.
Its manifest hash checks still reject packages that disagree with staging.

`-LauncherRoot` can select a prepared updater for fixtures or other packaging
flows. When it selects the canonical source tree, publishing always rebuilds.
Custom roots use `-UpdaterArchive` to opt into installer refresh during staging
publishing. `-ArchiveBaseUrl` and `-ManifestUrl` on the archive publisher support
isolated destinations; the configured manifest address must match the target.

The publish step **throws** if WebCore is present and ICU data is missing —
omitting it AVs in `ftewebcore.dll` on HUD `@font-face` a few seconds after
map load.

### First publish after the allowlist change (full baseline)

Omit `-PreviousManifest` so every allowlisted file is included (including
`base/progs.dat`):

```powershell
.\scripts\publish-staging-upload.ps1
```

### Later publishes

The manifest always contains the complete selected gameplay inventory. Use
`-PreviousManifest` to upload only changed payloads while keeping clients able
to catch up after skipped releases. Preserve unchanged files on the server.

```powershell
.\scripts\publish-staging-upload.ps1 -PreviousManifest .\staging-drop\manifest.json
```

The publish script diffs each tracked file against the previous manifest's
SHA256. Files whose hash **didn't change** remain in the new manifest and are
not re-uploaded. The native client skips a file when the installed copy
already matches the manifest size (if present) and SHA-256.

### Custom version / notes

```powershell
.\scripts\publish-staging-upload.ps1 `
    -Version 2026.07.27.2 `
    -Notes "Fix lunge hitbox"
```

You can also call `publish-staging.ps1` directly (generate only, no upload)
with the same parameters.

### What it produces

```
staging-drop/
├── manifest.json              # version + file list with sha256 + url
├── version.txt                # same version string the client stores locally
├── fteqw64.exe                # engine (from playtest drop)
├── fteplug_*.dll              # plugins (only if changed)
├── resources/icudt67l.dat     # WebCore ICU; required when WebCore is present
├── base/progs.dat             # compiled game progs (baseline publish)
├── base/decls/...             # entity defs (only if changed)
├── base/data/web/...          # web UI assets (only if changed)
└── launcher/                  # updater self-patch files (only if changed)
    ├── NuclideLauncher.exe
    └── app/...
```

Gameplay models, sounds, textures, music, particles, shaders, UI and selected
playable maps are published by the updater and packaged into both archives.
`Get-PlaytestRuntimeFiles` in `sync-playtest-drop.ps1` defines that shared list.
Development maps are excluded; `PlaytestMapNames` explicitly selects gameplay
levels, the title backdrop and BSP pickup models. A listed level ships as
`.ftew` when that file exists, and its `.bsp` is omitted. The Qt `runtime/` bundle is
distributed through the full updater archive.

### Playtest drop allowlist

`sync-playtest-drop.ps1` copies nuclide → sibling `stiletto-proto` (or
`-DropRoot`). The publish script scans the same paths into the manifest.

**Engine / plugins (repo root):**

| Source | Manifest path |
|--------|--------------|
| `fteqw64.exe` | `fteqw64.exe` |
| `fteplug_cef_x64.dll` | `fteplug_cef_x64.dll` |
| `fteplug_webcore_x64.dll` | `fteplug_webcore_x64.dll` |
| `ftewebcore.dll` | `ftewebcore.dll` |
| WebCore dependency DLLs (`brotlicommon.dll`, `cairo-2.dll`, …) | same leaf name at repo root |
| `resources/icudt67l.dat` (`Resources/` or `resources/` under nuclide) | `resources/icudt67l.dat` |

WebCore ICU is mandatory when `fteplug_webcore_x64.dll` or `ftewebcore.dll`
is present. Manifest path is always lowercase `resources/icudt67l.dat` because
`ftewebcore.dll` calls `u_setDataDirectory(<exe>\resources)`.

The sync step also writes `stiletto.exe` (alias of `fteqw64.exe`) into the
drop folder; both engine names are published so neither becomes stale.

**Compiled game / configs (`base/`):**

| Source | Manifest path |
|--------|--------------|
| `progs.dat`, `csprogs.dat`, `menu.dat`, `hud.dat` | `base/<name>` |
| `autoexec.cfg`, `quake.rc`, `liblist.gam`, `motd.txt`, `mapcycle.txt` | `base/<name>` |
| `default.cfg`, `default_*.cfg` | `base/<name>` |
| `play-duel-vs-bot.cfg`, `play-arch-vs-bots.cfg` | `base/<name>` |

Bot match presets ship with their playable maps, including
`maps/duel_terraces_counter.ftew` for Duel and `maps/arch_alley.ftew` for
Archstiletto. In the game console, run `exec play-duel-vs-bot.cfg` or
`exec play-arch-vs-bots.cfg`, then open the arena menu, choose a hero, and ready up.

**Recursive directories:**

| Source | Manifest path |
|--------|--------------|
| `base/decls/` | `base/decls/<relpath>` |
| `base/data/web/` | `base/data/web/<relpath>` |
| `base/progs/` | `base/progs/<relpath>` |
| Gameplay asset directories (`models`, `sound`, `music`, `textures`, `particles`, `glsl`, and supporting media) | `base/<directory>/<relpath>` |

**Launcher self-patch (from `Tools/qml-runtime-launcher/`):**

| Source | Manifest path |
|--------|--------------|
| `NuclideLauncher.exe` | `launcher/NuclideLauncher.exe` |
| `app/main.qml` | `launcher/app/main.qml` |
| `app/MainForm.ui.qml` | `launcher/app/MainForm.ui.qml` |
| `app/config.json` | `launcher/app/config.json` |

**Excluded:** `identity.pfx`, `conhistory.txt`, `installed.lst`,
`lobby_snapshot.json`, `fte.cfg`, `config.cfg`, `q3config.cfg`, saved player
profiles/keys, source files, editor assets and development maps. See the shared
inventory for the complete exclusions. Saved controls on existing installations
remain; `exec default_controls.cfg` explicitly restores shipped defaults.

### Clean downloadable archives

Rebuild `Tools/stiletto/build_gamecode.ps1` from the repository root before
syncing; it compiles the client, framework and all eight shipped rule modules
together. Rebuild menu/HUD separately when their sources change.

After generating the manifest, run:

```powershell
.\scripts\package-playtest.ps1 -DropRoot <synced-drop> -ManifestPath <staging>/manifest.json -OutputDirectory <new-output-folder>
```

This uses the same inventory to create clean `stiletto-proto.7z` and
`updater.7z` archives, checks every manifest hash against the bundle, and tests
both archives with 7-Zip. Use a new output directory each time. Do not archive
an old playtest folder wholesale: it may retain stale development files or
personal settings. Sync does not prune existing folders.

Upload both archives at the playtest-builds root separately from `staging/`:

```powershell
.\scripts\publish-archives-upload.ps1 -ArchiveDirectory <packaged-output-folder>
```

This uses the saved SSH key to upload only `stiletto-proto.7z` and `updater.7z`
over SFTP. Python, `u2c.py`, and HTTP upload credentials are not required.

You can add repo-root extras with `-AdditionalFiles` (same exclusion rules).

### Install layout on the client

Manifest `path` values resolve relative to the updater install root:

| Manifest prefix | Installed to |
|-----------------|--------------|
| `launcher/...` | Next to `NuclideLauncher.exe` (install root), e.g. `launcher/app/main.qml` → `app/main.qml` |
| everything else | Under `game/`, e.g. `fteqw64.exe` → `game/fteqw64.exe` |

**Self-update:** `launcher/` files are downloaded and installed before anything
under `game/`. Replacing the running `NuclideLauncher.exe` renames it to
`NuclideLauncher.exe.old`, moves the downloaded `.partial` into place, then
starts that new exe with `--apply` (and `--skip-checksums` when verification
is off). The new process finishes the rest of the update. The old file cannot
be deleted while a process still has it mapped. On the **next normal UI launch**
(not apply mode), the launcher deletes `NuclideLauncher.exe.old` before starting
QML.

There is no background watcher or auto-poll — testers open the updater and
click **Update** when they want a new build.

### Upload to the download server

Downloads use `https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/`.
Both deploy scripts share `Tools/download-server/sftp.ps1`: the upload account
is `downloads@192.168.1.74`, with the existing SSH key
`%USERPROFILE%/.ssh/codex_downloads_192_168_1_74` and its `.known_hosts` record.
No password or extra environment setup is needed on this publishing PC. Optional
`DOWNLOAD_SERVER_HOST`, `DOWNLOAD_SERVER_USER`, `DOWNLOAD_SERVER_KEY`, and
`DOWNLOAD_SERVER_KNOWN_HOSTS` overrides select another SSH connection.

The public URL path maps directly under the SFTP account's `/files` directory.
Each file uploads to a hidden temporary name, then is atomically renamed into
place. Payloads and `version.txt` upload first; `manifest.json` uploads last.
The batch stops on the first failed transfer and leaves the live manifest
unchanged if a payload fails. Unchanged payloads are preserved for incremental
publishes; a changed host or directory forces the full baseline onto the new
location. Query-only URL changes can reuse the existing stored payloads.

Nginx serves the staging directory as `application/octet-stream`, including
HTML/JS/CSS, so Cloudflare does not rewrite game assets or break their hashes.
The binary MIME query remains in generated URLs for compatibility.

Run `scripts/publish-archives-upload.ps1` after packaging to upload both archives
with the same saved key. It rebuilds the native updater and refreshes and verifies
`updater.7z` before upload, even if the input archive or Qt template is stale.
Local export scripts alone do not update the server.
`scripts/test-updater-deployment.ps1` covers stale archive replacement (including
newer stale timestamps), updater-only gameplay preservation, manifest-last
publication, wrong-server rejection, and packaging from a stale Qt template.
`scripts/test-download-server-publish.ps1` verifies a real patcher apply, byte
integrity, incremental overwrites, failure protection, and both archive uploads
in an isolated temporary directory on the server.

### Manual upload to server

Upload the entire `staging-drop/` over SFTP to `/files/stilettoplaytestbuilds/staging/`.
Its public download address is:

```
https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging/
```

So these URLs resolve:

| File | URL |
|------|-----|
| manifest.json | `.../staging/manifest.json` |
| fteqw64.exe | `.../staging/fteqw64.exe` |
| fteplug_webcore_x64.dll | `.../staging/fteplug_webcore_x64.dll` |
| resources/icudt67l.dat | `.../staging/resources/icudt67l.dat` |
| base/data/web/hud/index.html | `.../staging/base/data/web/hud/index.html` |

### Client sees the update

`app/config.json` ships pointing at that manifest URL. Next time
the updater runs it fetches it, compares versions, and offers Update.

---

## Manifest Format (`manifest.json`)

```json
{
  "version": "2026.0727.0452",
  "notes": "Fix lunge hitbox",
  "files": [
    {
      "path": "fteqw64.exe",
      "url": "https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging/fteqw64.exe?mime=application/octet-stream",
      "sha256": "a1b2c3d4e5f6...",
      "size": 12345678
    },
    {
      "path": "fteplug_webcore_x64.dll",
      "url": "https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging/fteplug_webcore_x64.dll?mime=application/octet-stream",
      "sha256": "b2c3d4e5f6a7...",
      "size": 987654
    },
    {
      "path": "base/data/web/title-menu/index.html",
      "url": "https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging/base/data/web/title-menu/index.html?mime=application/octet-stream",
      "sha256": "...",
      "size": 1234
    }
  ]
}
```

| Field | Required | Description |
|-------|----------|-------------|
| `version` | yes | Opaque version string compared against local |
| `notes` | no | Human-readable release notes |
| `files[].path` | yes | Forward-slash path; `launcher/...` installs beside the exe, all other paths under `game/`; `\` and `..` rejected |
| `files[].url` | yes | Full URL to download |
| `files[].sha256` | no | Hex SHA-256; if present, verified after download |
| `files[].size` | no | File size in bytes (informational) |

The `path` field supports forward-slash subdirectories (e.g.
`base/data/web/hud/index.html`) which are converted to backslashes
for the Windows filesystem.  The C code creates parent directories
automatically.

---

## Config Format (`app/config.json`)

```json
{
  "manifestURL": "https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging/manifest.json",
  "localVersionFile": "game/version.txt",
  "windowTitle": "stiletto updater"
}
```

| Field | Description |
|-------|-------------|
| `manifestURL` | URL to fetch the remote manifest |
| `localVersionFile` | Path relative to launcher for local version |
| `windowTitle` | Window title override |

---

## Update Flow (step by step)

1. **Launcher starts** → sees no `--apply` flag → spawns `qml.exe app\main.qml`
2. **QML reads** `config.json` (local XMLHttpRequest to `app/config.json`)
3. **QML reads** local version from `game/version.txt`
4. **QML fetches** remote `manifest.json` from `manifestURL`
5. **Compares** `localVersion === remoteVersion`?
   - Yes → "Build is up to date", button shows "Check". Clicking Check fetches the update manifest and compares versions without scanning installed game files.
   - No → "New build available: X", button shows "Update"
6. **User clicks Update** →
   a. QML writes `"1"` (verify) or `"skip-checksums"` to `apply.request`
   b. QML launches same `NuclideLauncher.exe` again via `Qt.openUrlExternally`
7. **Second launcher instance** → sees `apply.request` file → enters `--apply` mode
8. **Apply downloads** manifest.json from server to temp file
9. **Phase 1 — Download + verify:**
   a. For each entry in `files[]`, up to 4 at a time on one session:
      - Resolves dest: `launcher/...` → install root, else `game/<path>`
      - Creates parent directories
      - Skips the download when the local file already matches size and SHA-256
      - Otherwise downloads to `<dest>.partial`
      - SHA256-checks while writing (if enabled and manifest includes sha256)
      - On failure: writes error status, exits (leaves .partial for debugging)
   b. `launcher/` entries are installed first. If that replaced `NuclideLauncher.exe`,
      apply starts the new exe and waits for it to finish the remaining files.
10. **Phase 2 — Atomic rename:**
    a. For each entry in `files[]`:
       - Replaces `<dest>` from `<dest>.partial` (self-exe → rename live exe to `.old` first)
       - On failure: writes error status, exits
11. **Apply writes** new version to `game/version.txt`
12. **Apply writes** `apply-status.json` with `phase: "done"` and exits
13. **First launcher's QML** polls `apply-status.json` → sees `"done"` → updates UI

If anything fails, status is written with `phase: "error"` and a
human-readable message.

---

## Configuring for a Different Server

Change `manifestURL` in `app/config.json`. The manifest must be at
that exact URL and must serve JSON with the format above.

---

## Security Notes

- **SHA256**: verified while downloading if Verify checksums is enabled and the
  manifest includes a sha256 field. The publish script always generates it.
  An installed file with the same size and hash is not downloaded again.
- **Path traversal**: the C code rejects any file path containing
  `..`, `\`, or leading `/` before writing. Forward slashes `/`
  are converted to backslashes for valid subdirectory paths.
- **Atomic replace**: each file is downloaded to `<path>.partial`
  then `MoveFileExW` renames atomically. Version.txt is written
  last so a partial update is never mistaken for complete.
- **HTTPS**: WinHTTP handles HTTPS URLs; the server should serve
  over TLS.
- **No elevation**: the updater runs at the same privilege level as
  the launcher. Files in `game/` must be writable by the user.

---

## Building the Launcher

```powershell
# From Tools/qml-runtime-launcher/

# Using MSVC (from VS Developer Command Prompt)
cl /nologo /O2 /MT /utf-8 /DUNICODE /D_UNICODE /DWIN32_LEAN_AND_MEAN `
    src\launcher.c src\apply.c src\apply_path.c `
    /Fe:NuclideLauncher.exe `
    /link user32.lib winhttp.lib bcrypt.lib /SUBSYSTEM:WINDOWS

# Using CMake (requires Windows SDK)
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
# Output: build/NuclideLauncher.exe (or build/Release/ with Visual Studio)
```

Run `scripts/package-runtime.ps1` to bundle the Qt runtime next to it
into `dist/` for distribution.

Copy the newly built executable to `NuclideLauncher.exe` in this directory
before publishing: the publish script uses that file, not the build directory.
For a Visual Studio build, pass `-BuildDirectory .\build\Release` to packaging.
