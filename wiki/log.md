# Wiki Log

## [2026-09-12] update | title-menu list treatment in lobby

Reused the active `title-menu-v2` list styling for Lobby options, Ruleset, Map,
Server type, and Start/Ready: standard 07_57 font, sliding light-gray focus bar,
dark selected text, engine navigation/confirm/back sounds, and mouse/keyboard/
wheel selection. Guest-only settings stay locked and inactive. Native WebCore
tests check focus movement, colors, actions, sounds, and guest restrictions.

## [2026-09-12] update | Figma lobby bgPanel

Added Figma `bgPanel` (`109:18`) behind the lobby's left-side content at design
coordinates `(39, 56)`, size `544 × 613`, with `rgba(61,61,61,.76)` fill. The
roster and outer canvas remain transparent. Rebuilt the WebCore bundle and
checked native rendering and the existing host/guest interactions.

## [2026-09-12] update | lobby guestLock

Implemented Figma `109:10` as a reusable `GuestLock` component over the four
settings rows for active non-host clients. Those buttons are disabled for mouse
and keyboard; Ready/Unready, chat, roster, and Leave remain usable. Losing host
authority closes an open settings dialog; becoming host restores access. Reused
the exact Figma SVG and shipped standard 07_57 font, adding private registration
of that font to the WebCore plugin. Updated native interaction checks cover the
guest lock and role transitions.

## [2026-09-12] implement | Figma lobby UI

Ported Figma frame `72:2` to `base/data/web/lobby-menu/` using reusable Preact
components, a centered 960 × 720 stage, shipped fonts, and a generated local
bundle. Added live chat and host ruleset/time/frag controls to the existing engine
session bridge. Chat uses bounded UTF-8 hex commands, sender validation, and host
relay. Fixed sender-specific reliable-message deduplication, borrowed map-string
lifetime, and same-machine IPv4 gameplay endpoint selection during integration.
The canonical engine and WebCore plugin were rebuilt and deployed locally.

Verified native WebCore rendering/input, guest permissions, dialog navigation,
connection recovery, assets, and 4:3/16:9 layout. Three actual local engine clients
exchanged chat/settings and entered `envtest` with TEAMDM, 12-minute and 25-frag
limits. See `docs/verification/2026-09-12-figma-lobby.md` and the lobby README.
Guest countdown/state replication was also fixed and verified through ready-up,
countdown, host cancellation, and a subsequent successful explicit Start.
Periodic synchronization includes countdown state for recovery after missed
transitions; the final three-client check also verifies no gameplay starts early.
Dedicated hosting remains unavailable; internet/NAT traversal was not exercised.

## [2026-07-24] document | player IQM animation

Added `Documentation/Models/IQM.md` (export, hero `act_*`, skeletal vs CSO,
CSQC `declclass`, torso `skel_build` guard, oneshot crouch/jump). Linked from
`Documentation/Models.md`. Seeded wiki concept [[player-iqm-animation]];
noted empty `""` entityDef hazard on [[entitydef]]. Updated `AGENTS.md`
Player IQM fact to match numeric acts + CSQC resolve.

## [2026-07-17] create | wiki

Initialized project LLM wiki at `wiki/` for Hermes + Cursor shared context.
Ingested `AGENTS.md` → `raw/articles/agents-md.md`.
Seeded entity/concept pages from standing preferences and workspace facts.

## [2026-07-22] investigate | arena viewmodel close transition

Prevented `arena_enter` from re-running free-play spawn after READY UP and
invalidated the client viewmodel model-index cache across transient active-weapon
replication gaps; the runtime issue persisted. Added opt-in transition-only
`cl_viewmodelDebug` tracing to identify the live draw suppressor. The trace
confirmed client `activeweapon` changed from the live weapon entnum to zero when
input resumed. `ProcessInput()` rejection tracing did not fire, ruling out that
path. Made WebCore `arena_action:close` side-effect free (no `cmd arena_enter`),
rebuilt/deployed `fteplug_webcore_x64.dll`, and added opt-in `g_weaponDebug`
logging at `MakeTempSpectator()` and authoritative `PLAYER_WEAPON` publication
to distinguish server teardown from a CSQC-only reset. Runtime logs showed the
server published `0 → 180` and never `180 → 0`, proving CSQC prediction locally
clobbered the numeric reference. `ReceivePlayerEntity()` now snapshots explicit
`PLAYER_WEAPON` updates into `activeweapon_net`; `PredictPreFrame()` restores an
unexpected local zero from that authoritative snapshot before save/rollback.
Plugin tests pass; server and client QC targets compile successfully.
OKF bundle initialized at `wiki/okf/` for hermes-okf memory provider.

## [2026-09-15] investigate | WebCore borderless flicker

Recorded intermittent menu/HUD disappearance in the packaged game and the
user's recovery after switching windowed → borderless. Matching binaries and
borderless framebuffer probes did not reproduce the failure (4,200+ simple
panel frames and 360 actual-title samples without missing pixels). Preserved
reproduction tools and limitations in `docs/deferred/webcore-borderless-flicker.md`.
Removed temporary engine instrumentation; no production renderer fix applied.

## [2026-09-15] implement | Source-style chat font

Changed the shared QC chat/kill-feed font to installed Tahoma with shipped Plex
Sans fallback, monochrome rasterization and a one-pixel black outline. Added
per-font mono options in both active FTE font-loader sources, rebuilt and
installed the local runtime. Verified in an isolated engine-rendered comparison
with colored text, accented Latin and a smooth-rendering control. Details and
engine-only patch: docs/verification/2026-09-15-source-style-chat-font.md.

## [2026-09-15] fix | Chat font scales with window resolution

Added per-font pixels=1 support to FTE rasterization and drawing and enabled it
for the shared chat font, keeping size 12 in physical screen pixels. Live resize
checks at four window sizes produced pixel-identical chat and fallback samples.
Built and installed the local engine with a backup. Details and engine patch:
docs/verification/2026-09-15-fixed-pixel-chat-font.md.

## [2026-09-15] clarify and implement | Size-8 chat enlarged 2x

User clarified the desired look: rasterize the font at size 8 and enlarge its
pixels while retaining the small glyph shapes. Added per-font raster=8 support
with integer pixel replication, set chat to fixed 16px display, and verified
exact 2x source-pixel matching plus stable window-resize rendering. Installed
the local build with backup. See docs/verification/2026-09-15-chat-font-integer-upscale.md.

## [2026-09-15] adjust | Chat source font size 12

Changed chat.font from raster=8/display=16 to raster=12/display=24, retaining
2x pixel enlargement and fixed physical sizing. Configuration-only change;
existing engine support is sufficient.

## [2026-09-15] restore defaults | Optional chat pixel font cvar

Restored the original IBM Plex Mono chat/kill-feed definition and resolution
scaling. Added cg_chatPixelFont (default 0) to select the experimental 12px
glyphs enlarged 2x for chat only; changes apply live without reloading fonts.
Production client compiled and deployed to all three local client entry points.
Verified default behavior and pixel-identical restoration after live toggles at
two resolutions. See docs/verification/2026-09-15-chat-font-cvar.md.

## 2026-09-15 — Arena entry Figma styling

- Ported Figma node 183:264 into the WebCore Arena selector with packed artwork, live match labels, and preserved arena actions. Verified shipped WebCore rendering/bridge calls plus browser letterboxing and keyboard navigation. Details: docs/verification/2026-09-15-arena-entry-figma.md.

## 2026-09-15 — Arena character selection

- Replaced the Arena hero picker with Figma Free MCP node 186:385: draft selection, explicit confirmation, shared placeholder artwork, and an animated native model overlay. Verified WebCore/browser interactions and real-game accept/reopen/spectate; installed the local engine, plugin, and three client entry points. Details: docs/verification/2026-09-15-arena-character-select-figma.md.


## 2026-09-16 — Freeze Tag

Implemented 2v2 Freeze Tag with zero-health freezing, teammate proximity/visibility rescue, automatic stranded-body recovery, team scoring and winner-pair rotation. Shared arena hero entry with Duel; added main-server sight API and replicated incapacitation. Built local gamecode and added lobby-ready ft_alley. Five-client native-world and Alley probes passed 35 checks each; lobby handoff, Duel queue regression and 52 guard assertions passed. Details: docs/solutions/gameplay/freezetag.md.

## 2026-09-16 — Freeze Tag Alley team spawns

Replaced shared match spawn selection with separate colored-side groups in
ft_alley: two blue starts and two red starts, with neutral starts retained for
warmup. Freeze Tag maps arena teams to the entityDefs by color; automatic thaw
and round/queue resets use the same groups. Rebuilt local rules and regenerated
the map without changing geometry or lighting. Five-client Alley verification
passed 45 assertions; native-world fallback passed 35. Details:
docs/solutions/gameplay/freezetag.md.

## 2026-09-16 — Freeze Tag rescue radius ring

Added an ice-white ring around frozen players using the guard's depth-tested
ring geometry. Its outer edge uses the server's actual thaw radius, including
live changes; thaw and non-live phases clear it. Cosmetic guard toggles do not
hide rescue information. Rebuilt local gamecode; the five-client Alley probe
passed 49 assertions, and teammate-view captures confirm appearance and removal
after rescue. Details: docs/solutions/gameplay/freezetag.md.

## 2026-09-16 — Missing rescue ring in normal launch

Found stale `base/csprogs.dat` without the rescue-ring code while both client
aliases contained it. Rebuilt current source and verified all deployed client
hashes match. Added `--default-client` to the Freeze Tag integration runner;
the normal client filename now passes 49 Alley assertions and renders the ring
in a teammate's captured view. The previous alias-only check missed this
deployment mismatch. Evidence: worldsrc/build/freezetag/alley-default-client/.

## 2026-09-16 — Hero round-start attack delay

Removed idle-loop-as-draw settings from Collier, Juliet and Archstiletto weapons.
Their inherited equip path used the idle animation length as a shared attack
lock (3.33 seconds for kingcobra, 8.33 for skullaxe). Explicit no-draw activity
removes that lock while retaining idle rendering and normal attack recovery;
Vagrant's existing 0.1-second draw is unchanged. An isolated native regression
passes 32 checks across fresh equip/re-equip for all four heroes. Details:
docs/solutions/gameplay/hero-spawn-attack-delay.md.

## 2026-09-16 — Playtest deployment 2026.0916.1544

Rebuilt and synchronized gamecode, added ft_alley to the shipped-map allowlist,
and excluded the Freeze Tag test rules module. Published 57 changed files with
a complete 4,226-entry manifest. Verified the remote manifest byte-for-byte and
downloaded matching checksums for csprogs.dat, ft_alley.bsp and Collier's corrected
weapon definition. Upload authentication requires username:password in the PW
header on this server; credentials were used only in the publishing process.
Log: worldsrc/build/playtest-deploy-final.log.

## 2026-09-16 — Duel Alley FTEW conversion

Converted base/maps/duel_alley.map to base/maps/duel_alley.ftew with the workshop sky, preserving deathmatch starts and separate ladder models. Added a repeatable converter and map-specific vertex-lit materials, including a PNG replacement for the unsupported JPEG checker. Native format validation and client/server collision checks passed; the rendered map shows the workshop grid sky. Original MAP/BSP unchanged. Details: worldsrc/maps/duel_alley-ftew.md.

## 2026-09-17 — Archstiletto animation transitions

Added client-only eased transitions for Archstiletto idle/run and primary/ALT
attack entry/recovery, using quaternion rotation interpolation to preserve weapon
shape. Traced Peace Walker character pose blending in the local PC decomp
(14041df40 / 140601250); our timing values are independently tuned. Native client
and combat tests cover 95 assertions, with a rendered pose sheet. Rebuilt local
gamecode aliases. Details: docs/solutions/gameplay/archstiletto-animation-blending.md.

## 2026-09-17 — Archstiletto exponential settling

Replaced the symmetric smoothstep transition with a normalized exponential:
fast initial movement, then slower settling, as requested. The remaining-error
pattern is present in Peace Walker camera helper 14040ce10; the five-half-life
curve is our tuning. Idle/run and attack entry/recovery share the curve with
their existing durations. All 74 native client assertions pass, including fast
start/decreasing increments, frame-rate independence and attack clock checks.
Inspected the updated pose sheet and rebuilt/synchronized local gamecode.

## 2026-09-17 — Longer, stronger Archstiletto settling

Lengthened idle/run from 160 to 260ms, attack entry from 80 to 140ms, and attack
recovery from 140 to 240ms. Increased normalized exponential decay from five to
six half-lives for more pronounced fast-start/slow-finish contrast. Native tests
and preview read configured durations; 75 client checks pass, including a check
against both weapons' actual hit-window starts. Inspected the pose sheet and
rebuilt/synchronized local gamecode aliases.

## 2026-09-18 — Arena map label on remote clients

Changed the arena snapshot to use the engine-initialized CSQC mapname instead of
the optional mapname serverinfo key, which left the UI at Connecting. Compiled
the full client and synchronized the standard, FTEW, and parallel client aliases
with matching hashes. Live remote visual verification remains outstanding.
Details: docs/solutions/runtime-errors/arena-map-name-connecting.md.

## 2026-09-18 — Live playtest publishing and version comparison

Published 2026.0918.0931 to the playtest server using permanent owner-requested
account defaults shared by the staging and archive upload scripts. Fixed the
launcher offering older versions as new, and binary download URLs now prevent
Cloudflare analytics injection from breaking HTML checksums. Version comparison
and publishing regressions pass. Verified all 4264 live manifest entries and
all 70 changed payload hashes. Details:
docs/solutions/runtime-errors/playtest-server-version-and-downloads.md.

## 2026-09-18 — Native-resolution retained WebCore HUD

Restored physical-pixel HUD textures independent of console and 3D render
scaling; exempted the HUD from the canonical plugin's 720p cap. Replaced
full-frame supersampled painting with retained widget canvases and unchanged
frame reuse. Real WebCore image/performance regressions pass through 4K; plugin
tests and HUD compilation pass. Installed the rebuilt local plugin and HUD.
An engine smoke confirmed native safe-area sizing across render/console scale
changes, with captures at the configured 144 FPS cap. No publishing performed.
Details: docs/solutions/performance/native-webcore-hud.md.

## 2026-09-18 — Frame-hitch profiling

Buffered frame timings and slow-call tracing reproduced local FTEW gameplay
stalls caused by QuakeC temporary-string allocation waiting for background GC.
Measured a 148.5 ms collector wait within a 162.6 ms Alley frame; a matching
Terraces control with pr_gc_threaded 0 stayed below 14.6 ms across 6,046 frames.
Runtime/config defaults remain unchanged. Engine source instrumentation was
restored; profiling tools and evidence are retained. Details:
docs/solutions/performance/temporary-string-gc-frame-hitches.md.


## 2026-09-23 - Hero health, guard and Juliet cooldown balance
Archstiletto roster health/max health is 6 with 3 Guard HP. Ordinary guard blocks a complete hit for one Guard HP (and one Drive pip where applicable), including fractional damage; perfect parry remains free. Juliet shot cooldown is 0.5s below 25% charge, 1s from 25% to below 55%, and 1.7s above. Rebuilt server/client progs; native guard/Juliet regression passed 77 assertions including charge-tier boundaries and empty guard.


## 2026-09-23 - Correct balance build deployment
Juliet cooldown follow-up: base/fte.cfg selects maps/ftew_framework.dat, which remained stale after rebuilding only base/progs.dat and csprogs.dat. Ran Tools/stiletto/build_gamecode.ps1 to rebuild/deploy all default, FTEW, and Parallel client/server aliases plus HUD/rules. Verified hashes match across each alias group. Use this full build script for gameplay changes.


## 2026-09-24 - Vagrant and Collier melee reach trails
Enabled `melee_forward_trail` on both ALT melee defs. `src/client/dirge_axe_trail.qc` draws a procedural virtual-blade ribbon from the predicted/networked melee holster timer, independent of animation sockets (Vagrant has no matching slash gesture). Range and lateral width come from the melee defs; the world-depth ribbon is offset below the eye to remain visible in first person. This is a visual reach cue, not a change to damage geometry/timing, backstabs, or projectile cuts. Collier starts its 240ms sweep 120ms before its delayed hit; Vagrant starts immediately. A 140ms tail fades after the sweep. Death, spectating, guard, and expired holster clear the effect. Native client compilation passed and identical outputs were deployed to base/csprogs.dat, base/maps/ftew_client.dat, and base/maps/parallel_client.dat. Visual playtest remains unverified.

## 2026-09-24 - FreeHL projectile trails
Copied FreeHL's white crossbow beam definition unchanged into base/particles/weapon_hltrail.cfg and assigned smoke_fly to Collier's bullet and Vagrant's primary throw. Vagrant's legacy ribbon yields to native particle trails. Shared knife properties now live in projectile_vagrant_knife_base so warpknife retains its previous appearance without an empty effect override. Full build_gamecode.ps1 passed; default, FTEW and Parallel client/server outputs match within each alias group. Particle definition verified against FreeHL source; in-game visual playtest remains unverified.


## 2026-09-24 - Triple primary projectile sizes
Tripled Collier modelscale (3 to 9) and collision bounds; tripled Vagrant primary throw modelscale (5 to 15) and bounds (plus/minus 4 to plus/minus 12), keeping warpknife properties unchanged. Shared HL1 beam scale is 6 from 2, with scaledelta 0.75 from 0.25 to preserve 3x width over its lifetime. Runtime definitions only; restart required, no progs rebuild needed. Checked edited values and diff whitespace; visual playtest remains unverified.


## 2026-09-24 - Reduce primary projectile enlargement to 1.6x
After reported premature collisions at 3x, reduced Collier and Vagrant primary projectile models, collision bounds, and HL1 beam widths to 1.6x their original sizes. Collier modelscale is 4.8; Vagrant primary is 8 with +/-6.4 bounds. Beam scale/scaledelta are 3.2/0.4. Runtime definitions only; restart required. Diff whitespace checked; collision behavior not yet playtested.


## 2026-09-24 - Restore projectile collision bounds and add debug display
Restored original Collier bounds (0 -1.143 -1.143 to 10.356 1.143 1.143) and Vagrant primary inherited +/-4 bounds. Kept 1.6x model visuals. Increased current beam width another 30% (scale 4.16, scaledelta 0.52). Added cg_projectileHitboxes: 0 off, 1 translucent entityDef collision boxes (Collier orange, Vagrant cyan), 2 boxes with bullet models hidden. Boxes remain world-axis aligned and unscaled to match these fixed server collision bounds. Full gamecode build passed and default/FTEW/Parallel aliases match. In-game visual validation remains outstanding.


## 2026-09-24 - Fix visual scale multiplying projectile collision
Root cause: ncEntity::SetSize and SetScale multiply bounds by modelscale. The prior overlay incorrectly showed raw entityDef bounds: Vagrant +/-4 at scale 8 was actually +/-32 (64-unit cube); Collier was also scaled. Added opt-in unscaled_collision on these two primary projectiles, applied at spawn/launch, retaining visual scales and trails. Other projectiles including warpknife retain existing behavior. Debug display now receives actual server mins/maxs (six floats on model-state updates), requiring matching rebuilt client/server. Vagrant still uses MOVETYPE_TOSS/gravity via PrimaryAttack; Collier uses MOVETYPE_FLYMISSILE. Tools/test_projectile_collision.py passed 9 native assertions including launch bounds, retained visuals, unchanged warpknife and native swept-box hit/miss boundaries. Full gamecode build passed; default/FTEW/Parallel aliases match. Visual overlay has not been playtested.


## 2026-09-24 - Match Vagrant projectile model and collision hull
Set Vagrant primary modelscale to Collier's 4.8. Read actual IDPO spike.mdl vertices: local bounds approximately (0,-1.142871,-1.142871) to (10.355545,1.142871,1.142871). Assigned those bounds to primary throw, replacing inherited cube and unscaled_collision opt-in with rotate_collision_bounds. Launch encloses all eight scaled local hull corners in world axes at launch angle (model +Y = -v_right). Visible dimensions are about 49.7066 by 10.9716 by 10.9716; no compounded scale. Collier collision and warpknife remain unchanged. Actual server bounds continue to drive debug visualization. Native regression passed 13 assertions including model/scale equality, swept collision boundaries, yaw/reverse/vertical and diagonal relaunch. Full gamecode build passed and deployment aliases match. This is an axis-aligned enclosure of the rotated model hull, not mesh-exact collision; visual playtest outstanding.


## 2026-09-24 - Match Collier collision style to Vagrant
Replaced Collier's unscaled_collision flag and thin fixed bounds with the same measured spike.mdl local bounds and rotate_collision_bounds used by Vagrant. Both primary models and scaled hulls now match at the same firing angle; visual size remains 4.8. Native collision regression passed 15 assertions, including matching hulls, hit/miss boundaries, diagonal and vertical Collier launches. Runtime entityDef change only; restart required, existing compiled game code already supports it. Visual playtest remains outstanding.


## 2026-09-24 - Port authored Godot bullet to Collier
Exported worldsrc/assets/bullet.tscn using native Godot primitive mesh arrays and scene transforms into base/models/projectiles/collier_bullet.iqm. Baked the procedural linear gradient, UV scaling, unlit capsule and double-sided additive flare into two FTE materials. User chose previous body length with collision fitted to capsule: length 49.706616, width/height 24.853308; modelscale 1, capsule-only bounds, flare visual-only. Updated Collier visual and hull while retaining trail/movement. Re-export command and workflow: docs/workflows/collier-godot-bullet.md. Verified exported IQM body vertices against source bounds; 15 native collision assertions passed. Isolated FTE render passed and screenshot visually inspected (base/collier_bullet_preview.png). Existing compiled progs support this asset/entityDef update; restart to reload.


## 2026-09-24 - Reverse and shrink only Collier bullet visual
Applied a 180-degree visual yaw correction during Godot export and reduced all bullet model geometry, including its authored flare, to 60% around the existing hull center. Solid visual body is now approximately 29.82397 long by 14.91198 wide/high. Gameplay entityDef hash verified unchanged; existing collision and separate trail retained. Exporter now preserves collision by default, with explicit --sync-collision available for intentional future changes. Verified exported IQM body bounds and rendered an isolated native FTE preview successfully.


## 2026-09-24 - Faster projectile trail decay
Reduced shared weapon_hltrail.trail lifetime from 2 seconds to 1 second for Collier and Vagrant, making trails fade twice as quickly. Width, initial opacity, models and collision unchanged. Particle definition only; restart to reload.


## 2026-09-24 - Juliet level-zero shot uses Collier visual
Assigned Collier's corrected/shrunken IQM model at scale 1 and shared HL1 trail to projectile_juliet_min (charge below 25%). Baked the previous effective collision bounds (old raw bounds times modelscale 3) into the min/max keys to preserve gameplay collision despite the visual scale change. Higher charge tiers, speed, damage and fuse unchanged. Native projectile regression passed 18 assertions including shared visual/trail and preserved Juliet collision. Runtime entityDef update; restart required.


## 2026-09-24 - Juliet Metroid Prime arm cannon
Imported the supplied Source Power Beam mesh, skeleton, animations and textures into an FTE IQM with PNG/shader materials. Juliet now selects the arm cannon and plays normal/charged recoil through the existing charge-fire path. Native FTE rendering and weapon transition checks passed; client/server rebuilt and installed. See docs/workflows/juliet-armcannon.md.


## 2026-09-24 - Juliet arm cannon preferred placement
Baked the requested X -11, Y 0, Z -2 offset into the arm cannon mesh and all animation root poses. Other viewmodels remain unchanged. Reimported IQM and passed native FTE preview/weapon checks. Global cg_gunX/Y/Z should be zero when using this new default.


## 2026-09-24 - Juliet charging orb in both views
Added a scene-local blue charge orb following the viewmodel muzzle and animated world cannon arm. Continuous growth uses independent cg_julietChargeViewSize (5) and cg_julietChargeWorldSize (20) maximum core half-widths. Active-charge gating removes it on fire/store/cancel/death; local first-person world duplicate is suppressed. Native FTE visual/state/scene-queue checks passed at 0/50/100 percent; client and server compiled and installed. See docs/workflows/juliet-armcannon.md.


## 2026-09-24 - Juliet projectile muzzle launch
Used FreeHL's eye-relative projectile offset approach with the measured arm-cannon IQM socket (22.567 forward, 4.32909 right, -8.81332 up). Juliet tiers opt into crosshair convergence and a projectile-hull sweep to keep spawning on the near side of cover. Cosmetic client gun offsets/bob remain client-only. Native projectile regression passed 27 checks and the visual test confirms the declared socket matches IQM. Rebuilt client/server binaries.


## 2026-09-24 - Juliet charge depth and remote growth fixes
Replaced first-person nodepthtest polygons with a scene IQM quad sharing the viewmodel's RF_DEPTHHACK/RF_FIRSTPERSON depth range; both view/world shaders now depth-test. Charge amount moved from owner-only PLAYER_STILETTO to replicated PLAYER_HERO_ACTIONS (read/evaluate/write together). Two-client native test passed remote 0/50/100 percent and release; live screenshots verified cannon occlusion. Preview now uses real render flags and matching viewport aspect. Rebuilt client/server; both sides must restart for the network layout change.


## 2026-09-24 - Juliet scaled muzzle alignment and first-person size
Found startup scale=1.5 and gun offsets=2,2,0 in default_video.cfg, while prior tests forced scale=1 and zero offsets. FTE center-pivot scaling additionally shifts the rendered gun, which gettaginfo omits. Charge socket now adds the same rotated model-bounds pivot correction, preserving the cannon position. First-person charge sizes receive a 1.3 multiplier at every level; world sizes unchanged. Native assertions cover 1.5 scaling, pitch/roll, cleared collision bounds, origin scaling and exact 30 percent increase. Two-client live captures use startup defaults and confirmed upward aim (-20 degrees), replicated 0/50/100 percent growth and release. Client rebuilt and installed; see docs/workflows/juliet-armcannon.md.


## 2026-09-24 - FTEW joining-client geometry rebuild

Fixed FTEW_Load marking every file-backed render triangle as a live terrain edit. The listen host previously cleared each remote client's loaded geometry and resent it after spawning. Reset brushesedited after each model loads, preserving the normal flagging of subsequent edits. A same-assets native comparison received 294 brush-edit messages from the old host and zero from the fixed host with the unchanged client; screenshots changed from an empty view to the textured world. The normal CSQC Alley test initialized on both join and rejoin with no brush-edit messages. Built and installed fteqw64.exe and fteqw-world.exe locally; previous standard executable retained, active user processes not stopped, public updater/archives not published. Restart the host to apply. Details: docs/solutions/runtime-errors/ftew-geometry-streams-after-joining.md.

## 2026-09-24 - Playtest BZ_Malloc crash diagnosed
Matched the exact 18446744073709543424-byte error to an existing September 20 crash dump and the public engine hash. Main-thread stack call sites in the matching executable identify argv -> temporary-string allocation -> table expansion -> BZ_Malloc. The unchecked 64-bit pointer-table byte count narrows to signed int -8192, then sign-extends to the reported size. Existing GC waits expand the table without rechecking reclaimed space. Diagnosis and required validation: docs/solutions/runtime-errors/bz-malloc-temp-string-table-overflow.md. No engine/runtime/config changes or publishing performed.


## 2026-09-24 — Toolstun crash and flight eligibility
- Toolstun cancels ability momentum, forces a 600-unit/s downward crash, and locks movement for one second after landing, with immediate full recovery. Ordinary Arch retains its armor threshold but now crashes when punished; boss immunity remains.
- Tool-assisted flight stays punishable until landing after grapple release, lunge, dodge/stall, or warpknife teleport. Landing/respawn clears the flight latch. Removed damage-context input from victim eligibility.
- Verified 22 native toolstun assertions and 46 existing Arch combat assertions. Rebuilt base/progs.dat and base/csprogs.dat; client compiled to staging and copied into place. No live visual playtest or publishing performed.


- 2026-09-25: Implemented single-charge EX regeneration (1–3 points/sec within 300 units), float replication and textured HUD fill; native gameplay and WebCore checks. See `docs/workflows/ex-gauge.md`.

- 2026-09-25: Fixed EX HUD integration: unsupported cvar queries always returned zero; now the canonical WebCore plugin carries gauge values through gethud and native push. Rebuilt and installed plugin; bridge and renderer tests pass. See `docs/workflows/ex-gauge.md`.

- 2026-09-25: Corrected EX regen eligibility for hero entityDef classnames, replacing literal player checks with player identity. Verified fractional regeneration/HUD cvars with two actual deathmatch clients and visible fill screenshot; rebuilt local base/progs.dat. See `docs/workflows/ex-gauge.md`.

- 2026-09-25: Added shared Shift+Z EX Double Lasers from Phantom Dust record 45: recovered curved flight, extracted original effect textures, one-meter cost and paired hits. Native and actual two-client tests; animation retargeting feasibility documented in `docs/workflows/ex-double-lasers.md`.
- 2026-09-25: Strengthened Double Lasers homing (97% target blend, 24/s steering) and increased launch stagger to 0.25 seconds. Updated native regression; build/runtime verification blocked by FTEQCC access violation.
- 2026-09-25: Fixed Double Lasers compiler crash by typing homing targets as ncPlayer. Native regression passed 26 assertions; two-client test verified 0.250-second launches, separate stationary/moving-target hits, and both clients receiving shots. Rebuilt and installed base/progs.dat and base/csprogs.dat. See docs/solutions/runtime-errors/fteqcc-untyped-homing-target.md.

- 2026-09-26: Fixed the recorder's player animation during client demo playback: animate all demo players from snapshots and bypass live prediction/rollback. Real QWD regression passed eight checks; rebuilt and installed the three local client aliases. Existing cached demo programs preserved. See docs/solutions/runtime-errors/demo-recorder-player-animation.md.
- 2026-09-26: Demo animation follow-up: synchronized stale alternate server programs with the tested base/progs.dat; MVD regression passed all 23 checks, including live spectators, tracking/free cameras and embedded client recovery.
- 2026-09-26: Reproduced the user screenshot in test01.qwd.gz: it loaded September 18 cached client c5ecd7c.dat, bypassing the source fix. Created test01-animations-fixed.qwd.gz with a hash-validated, protocol-preserving playback-only client patch; native before/after Collier and Juliet checks passed all 11 assertions. Original demo/cache unchanged. See docs/solutions/runtime-errors/demo-recorder-player-animation.md.
- 2026-09-26: Added local QWD free-camera addon (demo_freecam), preserving cached demo decoders. Installed base/csaddon.dat, integrated build_gamecode.ps1, and verified nine native input/rendering checks against the repaired test01 recording. See docs/solutions/runtime-errors/qwd-demo-free-camera.md.

- 2026-10-02: Captured the eight-bot Archstiletto dedicated-server native access violation before changing code: skel_create wrote slot 1391 of a 1024-slot pool. Validated the existing unbuilt allocator bound fix and moved deferred deletion cleanup inside each server physics step to handle catch-up steps. Original engine fails native regressions; rebuilt dedicated engine passes 8192-allocation churn and full-pool recovery tests plus a 602.81-second eight-bot soak with 120 successful rcon samples. Rebuilt all gamecode via build_gamecode.ps1 and verified alias hashes. Test server deliberately stopped cleanly; local runtime installed, no public publishing. Details: docs/solutions/runtime-errors/dedicated-server-skeleton-pool-access-violation.md.

- 2026-10-06: Added repeatable Stiletto web build/export via Tools/web/build.ps1 using a staged copy of the canonical WebCore engine and pinned Emscripten 3.1.64. Browser HTML bridge reuses the HUD/arena picker; opt-in HUD publisher follows the safe HUD rect. Full engine/gamecode build, 4,058 asset hashes, and Chromium live duel/console/pause/relaunch checks pass. Fixed browser audio exports, missing runtime metadata, and rapid-pause pointer capture. Native runtime remains in place; no public deployment. See Tools/web/README.md and docs/verification/2026-10-06-web-build.md.

- 2026-10-06: Mirrored Collier's King Cobra viewmodel to right-handed. Tools/stiletto/mirror_collier_viewmodel.py builds base/models/v_kingcobra_right.mdl from the original, reflecting geometry, normals, skeletal animation channels, bounds and attachments and reversing triangle winding. Only weapon_collier_sidearm's model_view points to the new asset. Native FTE preview loaded the actual definition and visually verified all six animation sequences side by side (base/collier_mirror_preview.png). Restart reloads the asset/definition; no gamecode rebuild required.

- 2026-10-06: Replaced Vagrant's placeholder axe viewmodel with CSO's standard single Nata Knife (dstrike/models/v_strong_knife.mdl), imported as base/models/v_nataknife.mdl. Tools/stiletto/import_vagrant_viewmodel.py embeds the external male/female hand BMP pixels and palettes for FTE. Held and auxiliary ALT definitions share the knife; melee uses slash 1/2 and equip skips draw to preserve immediate round-start attacks. All 32 native hero spawn/melee checks pass, and native FTE previews verify the textured idle, slash and stab poses (base/vagrant_nata_preview.png). Restart reloads the assets/defs; no production gamecode rebuild required.

- 2026-10-06: Added CSO HE-grenade throw motion to Vagrant's Nata Knife as sequence 8 (`throw`). Tools/stiletto/add_vagrant_throw.py retargets the two arm/hand poses, eases in from the authored grip and hides only the blade after release; all eight original clips are decoded and checked after re-encoding. Accepted primary launches retain immediate projectile timing and the two-second cooldown, start the server-replicated throw once and return to idle when rearmed; the client skips the generic melee prediction that could restart it. Native checks: 15 throw/cooldown/guard/ALT assertions, 32 hero equip/melee assertions and 31 warpknife assertions pass. Native FTE rendered windup/release/follow-through/end poses and verified held client input preserves the replicated animation. Rebuilt local gamecode via build_gamecode.ps1; framework/client alias hashes match. Restart loads the new model and programs.

- 2026-10-06: Corrected Vagrant's idle after the user identified repeated knife presentations: source sequence 0 is a nine-second inspection/flourish, and its initial/final pose exactly matches the final equip pose. add_vagrant_throw.py now appends looping idle_ready (sequence 9) from two identical settled frames; weapon_vagrant_knife's act_idle points to that clip. Original sequences 0-8 remain available and throw timing is unchanged. Native FTE snapshots at 4, 20 and 60 seconds hold the same pose (only negligible rasterization rounding); decoded ready frames are identical. All 15 native throw/rearm/guard/ALT checks pass with the new idle. Runtime model and definitions updated; restart reloads them, no gamecode rebuild needed.

- 2026-10-06: Lowered Vagrant's Nata Knife viewmodel four model units by translating both root bones in the generated asset. add_vagrant_throw.py records the placement with a default --lower 4 override. Verified all ten clips retain their timings and pose motion with the same downward translation, and checked the ready framing in native FTE (hands near the bottom, blade tip below the screen center). Updated the hero notes. Restart reloads the model; no gamecode rebuild required.

- 2026-10-06: Switched Vagrant to CSO Cold Steel (female default dstrike/models/v_knife_w.mdl), imported as base/models/v_coldsteel.mdl via build_vagrant_coldsteel.py. Embedded its hand texture, preserved the original framing and eight clips, and carried over the grenade throw (8) and steady idle (9). Regular melee uses full midslash1/2 (6/7), since slash1/2 are two-frame placeholders. Confirmed damaging backstabs select stab (4) after the base hit/animation path; front hits, blocked damage and misses retain their slash, with damage/cooldowns unchanged. Native FTE rendered ready/slash/stab/throw poses (base/vagrant_coldsteel_ready.png). All 83 native assertions pass: 20 throw/backstab, 32 hero equip/melee and 31 warpknife. Rebuilt local gamecode with build_gamecode.ps1 and verified server/client launch alias hashes. Restart loads the new asset/definitions/programs.

- 2026-10-06: Replaced arena countdown number centerprints with centered WebCore numbers sharing the Groove Gauge's 96px outlined Helvetica Neue Black Condensed Oblique style. Duel, Freeze Tag and Archstiletto publish each authoritative tick immediately through arena_countdown; the client snapshot follows the observed arena. The spectator HUD draws only the countdown over its existing chrome, and HUD pushes now carry the complete arena snapshot. Native WebCore verifies 5-to-1 updates, transparent spectator rendering, cancellation, resize, HUD restoration and retained/full parity. A real native Duel verifies all five ticks, no numeric centerprints and clearing at LIVE (base/countdown-runtime.png; worldsrc/build/countdown-hud/). Rebuilt local gamecode and verified framework/client alias hashes; restart loads the changes.

- 2026-10-06: Animated the centered countdown with the original Melee US 1.02 tdsce scale clips extracted from the user's ISO via Tools/stiletto/import_melee_countdown.py. The Groove Gauge font stays centered; each number uses the original five-frame pulse and increasing authored size. Added countdown-data.js and server countdownStep publishing to fit the same curves to normal and half-second inter-round ticks. All 1,200 extracted frame values match the original decompiled C interpreter; native WebCore verifies all 300 scale poses, pulse/settle, no snapshot restart, clipping/clearing, retained/full parity, idle caching, resize and HUD restoration. A real native Duel passes five normal and three mini ticks with correct bridge timing and no numeric centerprints. Evidence/animated preview: worldsrc/build/countdown-melee/; guide: docs/workflows/melee-countdown.md. Rebuilt local gamecode and synchronized launch aliases; restart loads the animation.

- 2026-10-06: Enabled Archstiletto boss's existing thin red outline by default (cg_archBossOutline 1), keeping its 0.6-unit depth-tested shell and boss-only visibility rules. Native FTE preview confirms the edge around the charcoal boss, and all 18 existing boss visual assertions pass. Compiled and installed the local client program plus FTEW/Parallel aliases; hashes match. Restart loads the updated client.

- 2026-10-06: Changed boss Archstiletto's cel shadow bands to red through a boss-only killer7_skin permutation and forced material. Authored ramp alpha/band placement, charcoal lit surfaces and the thin red outline are retained. Native boss-color preview passes for red/blue, blue/red and neutral player colors; regular Arch, stock materials and model cutout silhouette match baseline pixel-for-pixel. Evidence: worldsrc/build/arch-boss-red-shadows/before.png and after.png. Rebuilt and installed all three local client aliases with matching hashes; restart loads the change.

- 2026-10-06: Changed Archstiletto challengers' team color to #2F3FB7: Secondary/outer-clothing custom skins use 0x2f3fb7 and the ruleset publishes matching scoreboard RGB [47,63,183]. Native FTE verifies all four hero models against the explicit team-color reference under cel/stock/optional gradient shading, Primary player-color changes, server team metadata, boss exclusion and spectator role clearing. Rebuilt and installed the Archstiletto rules and all three client launch aliases; hashes match. Evidence: worldsrc/build/challenger-team-color/. Restart loads the updated programs.

- 2026-10-07: Added hero death voices: Juliet death03.ogg, Collier death02.ogg, Vagrant death05.ogg and Archstiletto death04.ogg (boss inherits it). ncPlayer precaches the current hero's snd_death on MakePlayer and reads the live definition in Death to avoid stale Actor caches, playing once on CHAN_VOICE alongside the lethal flesh impact. Isolated native spawn/death playback passes 36 checks across the roster, boss and hero switching; engine logs confirm the four requested samples. Rebuilt local gamecode via build_gamecode.ps1 and verified matching framework/client launch aliases. Evidence: worldsrc/build/hero-death-sounds/. Restart loads the updated definitions/programs.

- 2026-10-07: Increased all four hero death cries from attenuation static (~333-unit range) to explicit dist_max 1000, tripling the distance they carry. Boss Archstiletto inherits the same range. Existing native death playback check passes 36 assertions; all six death events log the new 1000-unit radius. Runtime sound-definition edit only; restart reloads it, no gamecode rebuild required.

- 2026-10-07: Matched Collier's grapple visuals to the user's MegaTF Complete reference: imported the unmodified hook and original Quake spike link into base/models/projectiles/collier_grapple/, and added three rotating links at quarter intervals with MegaTF's 100-unit final-approach hiding. Original projectile hull, flight/pull/range/charges and audio are retained. All 21 native lifecycle checks pass in dedicated and rendered FTE, including cleanup and Parallel Play isolation; actual networked link positions and rotation pass first-person/external preview checks. Rebuilt local gamecode and synchronized all framework/client aliases. Import/provenance notes live alongside the models; verification is Tools/test_collier_grapple.py; screenshots are base/collier_grapple_preview.png and base/collier_grapple_firstperson.png. Restart loads the update.

- 2026-10-07: Corrected Collier's grapple after the user clarified that the intended look is a continuous rope. Replaced the three MegaTF spike links with a client-rendered textured cable, using id Software's Quake II CTF cable and Valve's TF2 C_TFProjectile_GrapplingHook as primary references. Retained the MegaTF hook mesh and original gameplay hull; removed the unused link model. Rope width/slack follow TF2's reference values via a smoothed analytic curve, with camera-aware first-person attachment and persistent close-range connection. All 17 lifecycle checks pass in dedicated and rendered FTE; native previews verify replicated endpoints, first-person camera attachment, flying/latched slack and release cleanup. Screenshots: base/collier_grapple_preview.png, collier_grapple_firstperson.png, collier_grapple_flying.png. Rebuilt all local gamecode and synchronized framework/client aliases; restart loads the correction. Source links and implementation limits are recorded in base/models/projectiles/collier_grapple/README.txt.

- 2026-10-07: Removed the TF2-style sag from Collier's grapple at the user's request. The cable now follows Quake II CTF's straight connection in both flight and pull, with a 16-forward/16-right/eye-minus-8 attachment and hiding below 64 units. Removed the curve and all sag/tightening state; retained existing hook artwork, cable texture and gameplay. Native checks pass for all 17 lifecycle cases plus actual rendered ribbon endpoints in attached/flying/first-person views, close-range hiding with the hook retained, and release cleanup. Rebuilt local gamecode and verified matching framework/client aliases. Screenshots under base/collier_grapple_*.png now show the straight cable; restart loads the update.

- 2026-10-07: Ported Senko no Ronde SP's recovered blue/white blade arc and seven-sample Hermite afterimage to Collier and Vagrant ALT melee. Original COMMON group 2 texture 4, source geometry/UVs/colors/taper and 60-Hz history are retained; Nuclide adapts placement/strike timing. Collier uses its melee-holster timer, while Vagrant's visible knife uses replicated slash/backstab clips and weapon time so throws do not emit. Existing Dirge renderers/assets remain; cg_senkoWeaponTrail_style 0 restores the old forward sweep and cg_axeTrail remains the master switch. Native FTE passes 61 Senko checks with live attacks and all four first-person/world previews, plus 33 existing Arch trail checks. Rebuilt all local gamecode and synchronized client/framework launch aliases. Evidence/provenance: research/senko/weapon-trails/; validation: Tools/senko/test_weapon_trail.py and worldsrc/build/senko-trails/. Restart loads the updated client/definitions.

- 2026-10-07: Fixed stationary Collier/Vagrant Senko melee trails: added attack-driven arm roll and hand sweep separately from blade extension. Original adapter only animated extension, leaving full afterimages dependent on player/camera motion. Added base/middle motion regressions at 30/60/144 FPS. Native Senko 73 checks and Arch 33 checks passed; inspected world/first-person preview; rebuilt gamecode and verified runtime aliases.
