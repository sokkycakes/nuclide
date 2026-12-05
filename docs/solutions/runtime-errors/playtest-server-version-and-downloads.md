---
title: Playtest server stayed old and launcher offered a downgrade
date: 2026-09-18
tags: [launcher, publishing, webcore]
---

Local sync, staging generation, and archive packaging do not upload anything.
Use `Tools/qml-runtime-launcher/scripts/publish-staging-upload.ps1` for the live
updater, and `publish-archives-upload.ps1` for both public archives. Both use the
owner-requested saved defaults in `copyparty-auth.ps1`, with optional environment
overrides. This host accepts the native `PW` header with username:password;
HTTP Basic authentication was rejected. Never log credentials.

The QML launcher previously interpreted any version inequality as a newer build.
It now compares numeric dotted components and disables Update when the server is
older. Different custom labels are described as different, without claiming an
ordering. Regression coverage is in `scripts/test-version-comparison.js`.

Public verification also found Cloudflare injecting an analytics script into
HTML downloads. Uploaded bytes and sizes were correct, but downloaded hashes
were wrong. Generated payload URLs now include `?mime=application/octet-stream`,
which returns the original bytes on this host. The generator also republishes
URL-only manifest changes without recopying unchanged payloads. This behavior
is covered by `scripts/test-publish-staging-allowlist.ps1`.

The original local-only release was 2026.0918.0918; the server was still on
2026.0916.1544. Release 2026.0918.0931 includes the arena map fix and launcher
comparison fix. Public verification compared all 4,264 manifest entries and
downloaded all 70 changed payloads for SHA-256 comparison.
