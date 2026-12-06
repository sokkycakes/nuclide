# Latency stutter investigation — September 16, 2026

The report was a lobby playtester experiencing stutters at approximately 60 ms ping. The available evidence identifies concrete weaknesses in the current source, but does not establish which one caused that session's symptoms. No session recording, packet capture, frame-time capture, or remote machine logs were available. No runtime code or settings were changed during this investigation.

## Findings

### 1. Remote player movement is not buffered or interpolated

`src/shared/game/Player.qc:923` (`ncPlayer::predraw`) starts from the latest authoritative origin and computes `origin + velocity * clframetime`. A collision trace bounds the temporary render offset. After rendering, it restores the authoritative origin. `src/client/predict.qc:62` also correctly prevents the engine from integrating remote player physics between snapshots.

At a constant rendering frame time, every frame between two network updates therefore draws essentially the same position. There is no elapsed-since-snapshot accumulation, and no timestamped history sampled between two snapshots. Variable frame times also vary the visual offset even when no new snapshot arrives. The next origin update becomes a visible step. Packet jitter or choke makes those steps less regular.

`ReceivePlayerEntity` also sets `oldorigin = origin` on every origin update (`Player.qc:1485`). This was part of a real initialization bug fix, but is not a snapshot interpolation implementation. The FTE CSQC `addentity` path copies the supplied origin directly (`engine/client/pr_csqc.c`, `CopyCSQCEdictToEntity` and `PF_R_AddEntity`); the normal engine QuakeWorld player interpolation path does not supply the missing history for this custom renderer.

An algebraic check of the current formula used constant 320 units/s motion, 120 rendered frames/s, 20 snapshots/s, and a constant 30 ms one-way delay. Across 120 frame transitions, 100 had zero displacement and 20 jumped 16 units. Buffered linear interpolation of that same motion produced approximately 2.667 units each frame. These are illustrative inputs, not measured settings or a runtime benchmark of the playtest build.

**Solution:** store a bounded history of remote snapshots, with a consistent time basis, and draw at a modest delay between snapshots. Handle initial spawn, respawn, hero replacement, teleport, arena/dimension changes, and reappearance explicitly. Keep authoritative collision state separate from rendered transforms. Apply the same sampled transform to the body, weapon attachments, shield, and associated effects. Use a defined buffer-underrun policy; do not restore unbounded remote physics integration.

This is the strongest code-level explanation if the stutter was in the other player's movement.

### 2. Local prediction exists, but general correction smoothing is missing from the inspected camera path

`ncPlayer::PreFrame` (`Player.qc:291`) saves state and replays unacknowledged input through shared `Physics_Run`. `Predict_EntityUpdate` advances the old state to the acknowledged command before receiving the new authoritative fields. `PredictPostFrame` restores the network baseline after rendering. This is already a client prediction/replay architecture.

`src/client/View.qc:318` takes the predicted origin; `SetCameraOrigin` directly assigns its input. `ncPlayer::UpdateAliveCam` uses the predicted eye position. `ncView::StairSmooth` smooths upward stair motion, but is not a general three-axis prediction-error smoother. I found no equivalent in this path to Source's acknowledged-command error comparison and decaying camera correction offset.

If client and server disagree, rebuilding the predicted position from the new baseline can appear as an immediate camera correction. The lack of smoothing exposes errors; it does not prove that ordinary walking currently produces large errors.

**Solution:** first measure authoritative-versus-predicted state at the same acknowledged command. Correct movement/state mismatches. Then decay small residual errors through a visual-only camera offset while applying authoritative physics corrections immediately. Clear the offset on discontinuities. Do not interpolate the entire local movement path with a network delay.

### 3. Some movement-affecting ability transitions still wait for the server

`src/shared/physics/player_pmove.qc:657` places grapple release/hop/clear logic inside `SERVER`. Grapple creation and action-held state are also server-side in `src/shared/game/HeroActions.qc:310`. Client movement can use the last received hook anchor until the authoritative update arrives. This is a plausible source of a release/hop correction at latency, requiring a targeted reproduction.

Several other movement abilities already execute shared prediction code, so this is not a blanket claim that abilities are unpredicted. Grapple hit confirmation needs a deliberate server-authoritative design; locally predictable release and movement impulses should be reconciled by input command, with their relevant state saved/restored and side effects deduplicated.

### 4. Bandwidth and host frame pacing remain unmeasured alternatives

The current engine source defaults to client `rate 30000` and server `sv_maxrate 50000` bytes/s. The local saved config also records `rate 30000`; these are not readings from the playtester's machine. Player snapshots include broad groups of movement/ability/animation fields, so actual packet sizes and choke should be measured before adjusting limits.

The lobby host is also a rendering client in listen-server play. A host frame stall can disrupt packet timing. There is no evidence yet that rendering, WebCore, bandwidth, packet loss, or the lobby transport caused this report. Average ping alone does not distinguish those cases.

## Source comparison

| Mechanism | Source implementation | Current game path |
| --- | --- | --- |
| Immediate local movement | Shared simulation and replay of unacknowledged commands | Present |
| Remote motion smoothing | Timestamped interpolation history and delayed presentation | Missing in the inspected custom player renderer |
| Small reconciliation corrections | `CPrediction::CheckError`, `C_BasePlayer::NotePredictionError`, `GetPredictionErrorSmoothingVector` | No equivalent found in the inspected camera path |
| Hit compensation | Server rewinds targets using command timing and client interpolation delay | FTE support exists and hitscan requests it; melee does not request it by default |

Source's `cl_smoothtime` defaults to 0.1 seconds in the inspected SDK. This smooths correction error, rather than delaying every local input by 100 ms. Source's lag compensation includes `m_fLerpTime`, so remote interpolation and hit testing must be designed together.

`src/shared/game/Projectile.qc:1034` already requests `MOVE_LAGGED | MOVE_HITMODEL` for hitscan. `WeaponBaseMelee.qc:232` and `:246` use `MOVE_NORMAL` for line and hull traces. FTE's default anti-lag mode is mod-controlled; a forced server mode can alter this, so effective settings matter. Lag compensation primarily addresses hit registration, not visual stutter. Preserve the melee bounding-box forgiveness while auditing compensation; do not replace it with mesh hitboxes or indiscriminately enable forced lag compensation.

Primary references: [Source prediction](https://raw.githubusercontent.com/ValveSoftware/source-sdk-2013/master/src/game/client/prediction.cpp), [Source camera correction smoothing](https://raw.githubusercontent.com/ValveSoftware/source-sdk-2013/master/src/game/client/c_baseplayer.cpp), [Source lag compensation](https://raw.githubusercontent.com/ValveSoftware/source-sdk-2013/master/src/game/server/player_lagcompensation.cpp). Matching implementations were also inspected in the local Source SDK reference tree.

## What s&box provides in the nearby checkout

Inspected `C:/Users/sokky/Documents/Godot/bulwark_proto_funny/workspace/sbox-public`:

- `engine/Sandbox.System/Math/Interpolation/InterpolationBuffer.cs`: timestamped history, interpolation between bounding samples, out-of-order rejection, duplicate-time replacement, and history pruning. It holds an endpoint when queried outside the available range.
- `engine/Sandbox.Engine/Scene/GameObject/GameTransform/GameTransform.Interpolation.cs`: separate target/rendered transforms, network history queries at `Time.NowDouble - Networking.InterpolationTime`, fixed-update interpolation, and explicit interpolation resets.
- `engine/Sandbox.Engine/Systems/Networking/Networking.cs:135`: `net_interp_time` defaults to 0.1 seconds in this checkout; fake lag and packet-loss controls are also present.
- `engine/Sandbox.Engine/Scene/Networking/InterpolatedSyncVar.cs`: buffered interpolation for synchronized properties.
- `engine/Sandbox.Engine/Scene/GameObjectSystems/InterpolationSystem.cs`: rendering-stage updates and debug visualization of target versus interpolated positions.

These are useful implementation references for remote movement and diagnostics. The default GameObject model is ownership-based: an owning connection simulates its objects and other clients see proxies. The player controller skips its movement step on proxies. This should not be described as a ready-made transplant of Source's server-authoritative prediction/reconciliation stack. The public C# delta-snapshot code also uses the word prediction for expected delivery/ACK state; that is not movement rollback.

Official descriptions: [networked object interpolation](https://sbox.game/dev/doc/networking/networked-objects), [ownership](https://sbox.game/dev/doc/networking/ownership), [interpolated sync properties](https://sbox.game/dev/doc/networking/sync-properties).

## Recommended validation and implementation order

1. Identify the exact host/client build and classify the symptom: local camera correction, remote movement steps, or whole-frame hitch. Capture client and host frame times, packet interarrival intervals/loss/choke, and acknowledged-command prediction error. Existing engine diagnostics include `show_fps 2`, `r_netgraph`, and server `sv_showpredloss`; visibility in the custom UI should be verified.
2. Add the remote snapshot buffer and visual transform handling. Choose the delay from update spacing and jitter measurements; roughly two snapshot intervals is a starting experiment, not a universal setting. s&box's 100 ms default is a reference, not an automatically appropriate competitive-game target.
3. Measure and fix local prediction mismatches, including grapple release/hop, then add bounded visual correction smoothing.
4. Validate hit compensation against the selected interpolation timeline, especially melee and fast target movement.
5. Run two-client tests at measured 0/60/100/150 ms RTT, then add variable delay and loss. Cover plain movement, collisions, walls/stairs, abilities, respawn, teleport, spectator target changes, and Parallel Play arena changes. Include a listen-host frame-time capture. FTE offers `cl_delay_packets` and `net_fakeloss`, but their injection direction and actual resulting RTT must be verified instead of treating their settings as measured ping.

## Build limitation

The packaged local playtest folder reports version `2026.0915.0835`. Its `csprogs.dat` and `progs.dat` hashes differ from the current development files. That does not establish a host/client mismatch in the reported session; it means the static findings cannot automatically be attributed to the exact executable/gamecode the tester ran.

Previously fixed movement-settings visibility in Parallel Play should also be checked against the running build: `docs/solutions/runtime-errors/parallel-play-client-movement-settings.md`. Preserve the remote-origin and virtual-decoder fixes described in the related solution notes when implementing interpolation.
