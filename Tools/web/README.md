# Stiletto browser build

Builds the customized FTE engine as WebAssembly, compiles the game and every rules
module, and exports a static browser runtime to `dist/web/`. The desktop engine,
DLLs, and installed `base/*.dat` files are not replaced.

## Build and run on this machine

From the Nuclide root:

```powershell
./Tools/web/build.ps1
./Tools/web/serve.ps1 -Port 8087
```

Open `http://localhost:8087/`. Choose an arena, select **Play against a bot**, join
the queue, pick a hero, and use **M** to ready up. Click the game to capture the
mouse. **E** provides melee without the browser's Alt shortcut; the other game
bindings remain available. **Escape** releases capture; the pause menu provides
Return to game, Arena / choose hero, and Leave game. Backtick opens the console.

`build-web.cmd` is a second entry point for the same build. On a fresh setup, run
`./Tools/web/build.ps1 -InstallSdk` once. This downloads Emscripten **3.1.64** into
`build/web/emsdk-3.1.64`, without changing the system PATH permanently. Python 3.8+
and MSYS2's `bash` and GNU `make` are required; MSYS2 defaults to `C:/msys64`.
The first compilation downloads Emscripten's zlib port.

To open the preview from a phone or another computer on the same local network,
stop the existing preview and run `./Tools/web/serve.ps1 -Port 8087 -Lan`.
Open `http://<desktop-LAN-IP>:8087/` on that device. The default preview listens
only on localhost; `-Lan` enables network access. Windows Firewall must allow
inbound connections to this preview port. Keep the phone on the same Wi-Fi/LAN;
guest Wi-Fi isolation can prevent access. This serves the webpage and assets;
joining a multiplayer game uses a separate game-server connection. Touch controls
are not included in the current build.

The default engine source is the canonical
`../workspace/fteqw/_worktrees/webcore-cpu-renderer` worktree. Its current local
changes are deliberately included because Stiletto requires its FTEW loader,
gameplay fixes, and UI integration. A stock upstream web binary is insufficient.
Use `-EngineSource`, `-SdkRoot`, `-Bash`, or `-Python` to override paths.

## Useful options

```powershell
# Recompile gamecode and repack assets, reusing the built engine.
./Tools/web/build.ps1 -SkipEngine

# Repack after asset / browser-page edits only.
./Tools/web/build.ps1 -SkipEngine -SkipGamecode

# Include the music library (larger download).
./Tools/web/build.ps1 -SkipEngine -IncludeMusic

# Choose exported maps explicitly; these must already exist under base/maps.
./Tools/web/build.ps1 -SkipEngine -Maps duel_alley.ftew,arch_alley.ftew
```

The default export includes `duel_terraces_counter.ftew`, `duel_alley.ftew`, and
`arch_alley.ftew`. The initial game package is about 98 MiB without music. Sounds,
models, animation metadata, materials, sound definitions, and rules are included.
Personal configs, saved games, publishing credentials, and native DLLs are excluded.

Logs and intermediate products live in `build/web/`; both that directory and
`dist/web/` are ignored by Git. `build.json` records the map list, compiler version,
asset sizes, and content hashes. `engine-source.zip` contains the exact patched
engine sources, its license, and the build script alongside the executable output.

## Browser UI and engine changes

`prepare_engine.py` copies the canonical engine into `build/web/fte` and applies
checked adaptations there. It does not edit the engine worktree. These changes:

- Disable linking desktop Slint and the desktop-only BGRA texture upload path.
- Avoid native filesystem / UDP references in lobby diagnostics and endpoints.
- Replace the desktop WebCore menu host with a browser menu adapter.
- Export command, cvar, connection, and console access for same-origin HTML UI.
- Retain FTEW worlds, the game VM, bots, and the browser OpenAL audio backend.

`webcore_hud 2` runs the existing HUD state publisher without opening a WebCore
decoder. The page positions the HTML HUD using the game's `screen.HUDMins()` and
`screen.HUDSize()` rectangle. The existing HTML HUD and arena picker are reused
with a synchronous `fte_query` adapter; arena actions still go through server
validation. Desktop modes 0 and 1 keep their existing paths.

The browser has a compact launch/pause page. Native title/lobby settings pages and
the native 3D hero preview are not ported by this build. Hero selection and spawning
work through the four-character arena picker. This target is intended for desktop
browsers with keyboard/mouse and WebGL; a touch-control layout is not included.

## Install as an app / hide the address bar

The export includes a web app manifest, 192/512-pixel icons (including a maskable
Android icon), and an **Install app** button when the browser offers installation.
The installed app uses `standalone` display mode: launch its home-screen/app icon
to open a window without browser tabs or an address bar. In Android Chrome, the
browser menu may offer **Add to Home screen > Install** instead. A plain shortcut
is not the same as an installed app. Installation is always a user choice.

Normal PWA installation requires a trusted **HTTPS** origin, or localhost on the
device running the browser. The phone's `http://192.168.x.x:8087` LAN preview does
not qualify; no site permission can change that. Serve `dist/web/` from an HTTPS
host for phone installation. Merely switching the current URL to HTTPS will not
work because the preview server serves HTTP. No hosting is published automatically.

For the HTTP LAN preview, tap **Fullscreen** near the top of the launch/pause
panel to hide the browser chrome for the current session; tap **Exit fullscreen**
or use the browser/system exit gesture to leave it. This is independent of app
installation. The fullscreen control is hidden when unsupported.

The installed app still needs its host to download the game. There is no service
worker or offline cache; ordinary browser caching applies, so installation does
not pin an old game build. Touch controls are still a separate feature.

## Multiplayer and hosting

Serve the entire `dist/web/` directory over HTTP for local testing or HTTPS for a
public host. Do not open `index.html` using `file://`. Serve `.wasm` as
`application/wasm`. This build is single-threaded and requires no COOP/COEP headers.
All game dependencies are same-origin files; no desktop updater is used.

For a native FTE dedicated server, enable its WebSocket listener with
`sv_port_tcp 27500`, then enter `ws://hostname:27500` on a local HTTP page. Public
HTTPS hosting requires `wss://` with correctly configured TLS / proxying. The
server and browser should use matching gamecode and content. Direct UDP and LAN
broadcast discovery are unavailable in browsers. Automatic public RTC registration
is disabled in the web defaults. Internet multiplayer/TLS deployment is a separate
integration step; no server or website is published by the build script.

## Verification

Build validation includes compilation of the custom engine, client/server/HUD,
and all rules modules. Browser smoke testing on Chromium has exercised FTEW map
loading, the live arena selector, hero spawning, keyboard movement, HUD values,
bot participation, a live duel round, console access, pause/resume, leaving a game,
and starting Archstiletto without reloading the page. Browser captures and the machine-readable
test report are under `build/web/browser-*`. Other browser engines and Internet
multiplayer need their own testing.
