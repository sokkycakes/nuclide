---
title: "Updater appears stuck at fetching manifest or verifying checksum"
date: 2026-09-16
type: fix
severity: medium
module: "QML runtime launcher"
category: runtime-errors
problem_type: runtime_error
status: resolved
tags: [updater, qml, json, progress]
related:
  - Tools/qml-runtime-launcher/src/apply.c
  - Tools/qml-runtime-launcher/app/main.qml
---

The updater continued downloading while the UI stayed at 100% and
"Fetching manifest..." (or the last "Verifying checksum..." message).
The live `apply-status.json` kept changing to new game filenames.

`updater_validate_file_path()` converts manifest paths to Windows backslashes.
`status_write()` previously inserted those paths directly into JSON strings.
Messages containing paths such as `base\gfx\icon16\xhtml.png` were invalid JSON;
the QML poller's parse failure silently retained the last readable status.
The old percentage also described only the current download, so fetching the
manifest reached 100% before any game files downloaded.

The fix escapes all JSON string fields, announces the next file before waiting
on its HTTP response, and includes file counts in download/checksum labels.
Download progress allocates 95% equally across files, with byte progress inside
each file; completion alone reports 100%.

Verification: `scripts/test-checksum-option.py` covers nested-path success and
checksum errors. `scripts/test-update-progress.py` pauses a local HTTP server
before each of two file responses and checks readable status, current filename,
overall percentage, and successful installation with checksums on and off.
Both scripts take the compiled `NuclideLauncher.exe` path as their argument.
