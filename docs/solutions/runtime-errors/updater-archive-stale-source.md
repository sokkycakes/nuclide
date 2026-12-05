---
title: Deploying current updater source still left updater.7z stale
date: 2026-10-07
type: fix
module: QML runtime launcher
category: runtime-errors
status: resolved
tags: [updater, publishing, packaging, downloads]
---

The archive publisher uploaded existing archives without rebuilding the updater.
Full packaging copied the independent `dist/` template, which could have an old
executable, QML controller, or server configuration. The October 6 public release
also used a launcher binary built before the current source changes.

Both publishing entry points now build the current native updater through
`Tools/qml-runtime-launcher/scripts/build-updater.ps1`. The shared
`updater-package.ps1` refreshes the archive's executable and app source, rejects a
configuration pointing to a different manifest, tests archive integrity, and
extracts the four self-patch files to compare SHA-256 hashes before upload.
Use 7-Zip **add**, not its timestamp-based **update** operation: a stale archive
can have newer timestamps than the authoritative source and otherwise retain
the wrong bytes. Qt dependencies, fonts, and bundled gameplay are preserved.
Full packaging similarly overlays current source onto its Qt template.

`publish-staging-upload.ps1 -UpdaterOnly` reads the live manifest through the
saved SFTP connection, preserves gameplay entries, uploads the refreshed public
archive and launcher payloads, and commits a new version last. A new version is
necessary for installed clients to offer Update. Normal staging publishing also
refreshes the public updater archive, including when gameplay has no changes.

Published updater release **2026.1007.1318** using the saved download-server key.
All **4,830** gameplay manifest entries were preserved. The uploaded archive was
downloaded again over SFTP and passed its complete SHA-256 and 7-Zip integrity
checks; all four packaged updater files matched the live manifest. The four
public HTTPS launcher payloads also matched their manifest hashes.

Regression coverage: `scripts/test-updater-deployment.ps1` exercises stale
archives with newer timestamps, current self-patch publication, manifest-last
ordering, gameplay preservation, wrong-server rejection, and full packaging
from a stale Qt template. The rebuilt native executable passed download recovery,
self-update restart, checksum options, progress, and path checks; QML version
comparison and the existing distribution/allowlist checks passed.
