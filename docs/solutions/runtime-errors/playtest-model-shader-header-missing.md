---
title: "Published playtest omits runtime model shader headers"
date: 2026-10-06
type: fix
module: "Playtest distribution"
category: packaging
problem_type: runtime_error
status: resolved
tags: [updater, publishing, models, glsl]
---

The patcher installation contained all 4,830 published files. Player and
viewmodel model files, engine binaries, and gamecode matched the release.
However, the manifest omitted `base/glsl/challenger_grade.h`, which is included
by `defaultskin.glsl`, `killer7_skin.glsl`, and `joker_gradient.glsl`.

`Test-PlaytestRecursiveSkip` treated all `.h` files as development source.
Shader headers under `base/glsl/` are runtime assets, so they now ship with
the shader programs. Inventory generation also rejects missing shader includes,
except the engine's virtual `sys/` and `cvar/` includes. The distribution test
checks header inclusion, continued exclusion of game source headers, and refusal
to replace a good manifest when a required shader include is absent.

The QML updater compares version strings when checking for updates. Equal
versions report "Build is up to date" and offer **Check**, which only fetches
the manifest and compares versions. The user requested this lightweight behavior;
the temporary **Repair** action was removed. The native apply mode can still
restore missing or damaged manifest files when explicitly run. Existing user
settings and assets outside the manifest are retained.

Native rendering with the frozen published assets reproduced four invisible
player models. Adding only the omitted header restored Collier, Vagrant,
Archstiletto, and Juliet. Captures and pixel-count assertions are in
`Tools/qml-runtime-launcher/verification/model-shader/`.

Published release `2026.1006.1911` included the header and temporary Repair UI. An isolated
installation already on that version successfully restored a missing header and
a deliberately corrupted Joker model through the live updater. The affected
Desktop installation was also updated and its installed hashes verified.
