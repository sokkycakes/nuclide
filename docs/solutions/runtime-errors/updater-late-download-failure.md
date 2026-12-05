---
title: Updater aborts near completion and downloads successful files again
date: 2026-09-24
type: fix
module: QML runtime launcher
category: runtime-errors
status: resolved
tags: [updater, downloads, retries, recovery]
---

A tester reported "Download failed" past 80%, possibly on a TGA file. The
filename and underlying network or disk error were not retained, so the exact
original failure is unconfirmed.

`Tools/qml-runtime-launcher/src/apply.c` previously aborted the worker pool on
the first download failure. Successfully downloaded `.partial` files were not
reused on the next run, and other in-flight downloads were discarded when a
different worker failed. The generic message hid HTTP and Windows errors.

Payload downloads now make up to three attempts with bounded backoff. A failed
file no longer stops other payloads from downloading. Completed files remain
staged until all files in that launcher/game phase succeed. A subsequent run
validates staged files against the current manifest's SHA-256 and size before
reusing them, including when fresh-download checksums are disabled. Files with
no manifest hash cannot reuse a cached download. Failed or incomplete downloads
are discarded, and manifest sizes are checked even with checksums disabled.

Errors include the file, HTTP status or Windows operation/error, attempt count,
and retry guidance. Request resolve/connect/send/receive timeouts are finite.
Missing required files still prevent a successful install; they are not silently
skipped. A permanently missing server file must be restored on the server.

Verification uses the compiled Windows launcher with a local HTTP fixture in
`Tools/qml-runtime-launcher/scripts/test-download-recovery.py`. It covers HTTP
503 recovery, interrupted responses, transient bad checksums, a missing last
texture after 23 successful downloads, retry without redownloading completed
files, corrupt-cache rejection, missing manifest hashes, size checks with
checksums off, and diagnostic Windows file-write errors. Existing checksum,
parallel progress, path handling, and self-update restart tests also pass.

The fix is built locally; public updater and archive publishing are separate.

Public verification on 2026-09-24 checked all 305 TGA payloads in manifest
`2026.0923.0827` (21,038,953 bytes) using Windows HTTP requests with the updater
user agent. 301 passed immediately; four requests encountered TLS connection
errors and all four passed size/SHA-256 checks on retry. No persistently missing
TGA was found. This supports retrying transient failures but does not establish
the original tester's cause. A Python-client attempt was rejected with HTTP 403
and was not used to assess public file availability. Audit results are retained
under the ignored `Tools/qml-runtime-launcher/build-release/download-recovery/`
directory (`texture-audit-native.json` and `texture-audit-retry.json`).
