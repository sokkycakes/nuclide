$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

function New-PublishFixture {
    $drop = Join-Path $env:TEMP ("publish-drop-" + [guid]::NewGuid().ToString("n"))
    $launcherFake = Join-Path $env:TEMP ("publish-launcher-" + [guid]::NewGuid().ToString("n"))
    $out = Join-Path $env:TEMP ("publish-out-" + [guid]::NewGuid().ToString("n"))

    New-Item -ItemType Directory -Path (Join-Path $drop "base\data\web\hud") | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $drop "resources") | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $launcherFake "app") | Out-Null

    [IO.File]::WriteAllText((Join-Path $drop "fteqw64.exe"), "engine-bytes")
    [IO.File]::WriteAllText((Join-Path $drop "fteplug_webcore_x64.dll"), "plug")
    [IO.File]::WriteAllText((Join-Path $drop "resources\icudt67l.dat"), "icu")
    [IO.File]::WriteAllText((Join-Path $drop "base\progs.dat"), "progs-bytes")
    [IO.File]::WriteAllText((Join-Path $drop "base\data\web\hud\index.html"), "hud")
    [IO.File]::WriteAllText((Join-Path $drop "identity.pfx"), "secret")

    [IO.File]::WriteAllText((Join-Path $launcherFake "NuclideLauncher.exe"), "launcher")
    [IO.File]::WriteAllText((Join-Path $launcherFake "app\main.qml"), "main")
    [IO.File]::WriteAllText((Join-Path $launcherFake "app\MainForm.ui.qml"), "form")
    [IO.File]::WriteAllText((Join-Path $launcherFake "app\config.json"), "{}")

    return [PSCustomObject]@{
        Drop = $drop
        LauncherFake = $launcherFake
        Out = $out
    }
}

function Remove-PublishDirectory([string]$Path) {
    $resolved = [IO.Path]::GetFullPath($Path)
    $tempRoot = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\') + '\'
    if (-not $resolved.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolved) -notmatch '^(publish-(drop|launcher|out)|playtest-maps)-[a-f0-9]{32}$') { throw 'Unsafe fixture path' }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}

function Remove-PublishFixture {
    param($Fixture)
    foreach ($path in @($Fixture.Drop, $Fixture.LauncherFake, $Fixture.Out)) {
        if ($path -and (Test-Path $path)) {
            Remove-PublishDirectory $path
        }
    }
}

# --- SkipSync happy-path allowlist ---
$fx = New-PublishFixture
try {
    & (Join-Path $here "publish-staging.ps1") `
        -DropRoot $fx.Drop `
        -SkipSync `
        -LauncherRoot $fx.LauncherFake `
        -EngineExe (Join-Path $fx.Drop "fteqw64.exe") `
        -OutputDirectory $fx.Out `
        -Version "test.1"

    $manifestPath = Join-Path $fx.Out "manifest.json"
    if (-not (Test-Path $manifestPath)) { throw "missing manifest.json" }
    $manifest = Get-Content -Raw -Path $manifestPath | ConvertFrom-Json
    $paths = @($manifest.files | ForEach-Object { $_.path })

    $required = @(
        "fteqw64.exe",
        "base/progs.dat",
        "resources/icudt67l.dat",
        "launcher/NuclideLauncher.exe",
        "launcher/app/main.qml"
    )
    foreach ($req in $required) {
        if ($paths -notcontains $req) { throw "manifest missing path: $req" }
    }

    if ($paths -contains "identity.pfx") { throw "identity.pfx must not be in manifest" }

    foreach ($file in $manifest.files) {
        if (-not $file.url.EndsWith('?mime=application/octet-stream')) {
            throw "Manifest must request unmodified binary downloads: $($file.path)"
        }
    }

    $launcherDest = Join-Path $fx.Out "launcher\NuclideLauncher.exe"
    if (-not (Test-Path $launcherDest)) { throw "missing staged launcher/NuclideLauncher.exe" }

    $identityUnderOut = Get-ChildItem -Path $fx.Out -Recurse -Filter "identity.pfx" -ErrorAction SilentlyContinue
    if ($identityUnderOut) { throw "identity.pfx must not be under output" }
} finally {
    Remove-PublishFixture $fx
}

# --- URL-only migrations still publish a new manifest, without payload copies ---
$fx = New-PublishFixture
try {
    & (Join-Path $here 'publish-staging.ps1') -DropRoot $fx.Drop -SkipSync -LauncherRoot $fx.LauncherFake -OutputDirectory $fx.Out -Version 'test.url'
    $manifestPath = Join-Path $fx.Out 'manifest.json'
    $oldManifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    foreach ($file in $oldManifest.files) { $file.url = $file.url.Split('?')[0] }
    $oldManifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding utf8
    & (Join-Path $here 'publish-staging.ps1') -DropRoot $fx.Drop -SkipSync -LauncherRoot $fx.LauncherFake -OutputDirectory $fx.Out -Version 'test.url' -PreviousManifest $manifestPath
    $updated = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    foreach ($file in $updated.files) {
        if (-not $file.url.EndsWith('?mime=application/octet-stream')) { throw 'URL-only manifest migration was skipped' }
    }
    if (Test-Path (Join-Path $fx.Out 'fteqw64.exe')) { throw 'URL-only migration should not recopy unchanged payloads' }
} finally {
    Remove-PublishFixture $fx
}

# --- Moving to a new host publishes unchanged payloads as a complete baseline ---
$fx = New-PublishFixture
try {
    & (Join-Path $here 'publish-staging.ps1') -DropRoot $fx.Drop -SkipSync -LauncherRoot $fx.LauncherFake -OutputDirectory $fx.Out -Version 'test.old-host' -StagingBaseUrl 'https://yhost.heartheartheart.xyz/copyparty/stilettoplaytestbuilds/staging'
    $previous = Join-Path $fx.Out 'manifest.json'
    & (Join-Path $here 'publish-staging.ps1') -DropRoot $fx.Drop -SkipSync -LauncherRoot $fx.LauncherFake -OutputDirectory $fx.Out -Version 'test.new-host' -PreviousManifest $previous
    $manifest = Get-Content -LiteralPath (Join-Path $fx.Out 'manifest.json') -Raw | ConvertFrom-Json
    foreach ($file in $manifest.files) {
        if (([uri]$file.url).Host -ne 'downloads.heartheartheart.xyz') { throw 'Migration manifest retained the previous host' }
        $payload = Join-Path $fx.Out $file.path
        if (-not (Test-Path -LiteralPath $payload -PathType Leaf)) { throw "Migration did not stage unchanged payload: $($file.path)" }
        if ((Get-FileHash -LiteralPath $payload -Algorithm SHA256).Hash -ne $file.sha256) { throw 'Migration payload hash mismatch' }
    }
} finally { Remove-PublishFixture $fx }

# --- -EngineExe override uses override bytes, not drop copy ---
$fx = New-PublishFixture
$engineOverride = Join-Path $env:TEMP ("publish-engine-" + [guid]::NewGuid().ToString("n") + ".exe")
try {
    [IO.File]::WriteAllText($engineOverride, "override-engine-bytes")

    & (Join-Path $here "publish-staging.ps1") `
        -DropRoot $fx.Drop `
        -SkipSync `
        -LauncherRoot $fx.LauncherFake `
        -EngineExe $engineOverride `
        -OutputDirectory $fx.Out `
        -Version "test.engine"

    $stagedEngine = Join-Path $fx.Out "fteqw64.exe"
    if (-not (Test-Path $stagedEngine)) { throw "missing staged fteqw64.exe" }
    $stagedHash = (Get-FileHash -Algorithm SHA256 $stagedEngine).Hash
    $overrideHash = (Get-FileHash -Algorithm SHA256 $engineOverride).Hash
    $dropHash = (Get-FileHash -Algorithm SHA256 (Join-Path $fx.Drop "fteqw64.exe")).Hash
    if ($stagedHash -ne $overrideHash) { throw "staged fteqw64.exe does not match -EngineExe override" }
    if ($stagedHash -eq $dropHash) { throw "staged fteqw64.exe incorrectly matches drop copy" }
} finally {
    Remove-PublishFixture $fx
    if (Test-Path $engineOverride) { Remove-Item -Force $engineOverride }
}

# --- -AdditionalFiles must not ship excluded identity.pfx ---
$fx = New-PublishFixture
try {
    & (Join-Path $here "publish-staging.ps1") `
        -DropRoot $fx.Drop `
        -SkipSync `
        -LauncherRoot $fx.LauncherFake `
        -EngineExe (Join-Path $fx.Drop "fteqw64.exe") `
        -OutputDirectory $fx.Out `
        -Version "test.pfx" `
        -AdditionalFiles (Join-Path $fx.Drop "identity.pfx")

    $manifestPath = Join-Path $fx.Out "manifest.json"
    $manifest = Get-Content -Raw -Path $manifestPath | ConvertFrom-Json
    $paths = @($manifest.files | ForEach-Object { $_.path })
    if ($paths -contains "identity.pfx") { throw "identity.pfx must not be in manifest via AdditionalFiles" }
    $identityUnderOut = Get-ChildItem -Path $fx.Out -Recurse -Filter "identity.pfx" -ErrorAction SilentlyContinue
    if ($identityUnderOut) { throw "identity.pfx must not be under output via AdditionalFiles" }
} finally {
    Remove-PublishFixture $fx
}

# --- -AdditionalFiles outside repo root (containment) ---
$fx = New-PublishFixture
$outsideExtra = Join-Path $env:TEMP ("maps-extra-" + [guid]::NewGuid().ToString("n") + ".dat")
try {
    [IO.File]::WriteAllText($outsideExtra, "outside")

    & (Join-Path $here "publish-staging.ps1") `
        -DropRoot $fx.Drop `
        -SkipSync `
        -LauncherRoot $fx.LauncherFake `
        -EngineExe (Join-Path $fx.Drop "fteqw64.exe") `
        -OutputDirectory $fx.Out `
        -Version "test.outside" `
        -AdditionalFiles $outsideExtra

    $manifestPath = Join-Path $fx.Out "manifest.json"
    $manifest = Get-Content -Raw -Path $manifestPath | ConvertFrom-Json
    $paths = @($manifest.files | ForEach-Object { $_.path })
    if ($paths -contains "maps-extra.dat") { throw "outside-repo AdditionalFiles must not be in manifest" }
    $stagedOutside = Get-ChildItem -Path $fx.Out -Recurse -Filter "maps-extra.dat" -ErrorAction SilentlyContinue
    if ($stagedOutside) { throw "outside-repo AdditionalFiles must not be staged" }
} finally {
    Remove-PublishFixture $fx
    if (Test-Path $outsideExtra) { Remove-Item -Force $outsideExtra }
}

# --- -AdditionalFiles media path segment (maps in resolved path) ---
$fx = New-PublishFixture
$mapsSegmentRoot = Join-Path $env:TEMP ("playtest-maps-" + [guid]::NewGuid().ToString("n"))
$mapsSegmentFile = Join-Path $mapsSegmentRoot "maps\bar.dat"
try {
    New-Item -ItemType Directory -Path (Split-Path $mapsSegmentFile) -Force | Out-Null
    [IO.File]::WriteAllText($mapsSegmentFile, "maps-segment")

    & (Join-Path $here "publish-staging.ps1") `
        -DropRoot $fx.Drop `
        -SkipSync `
        -LauncherRoot $fx.LauncherFake `
        -EngineExe (Join-Path $fx.Drop "fteqw64.exe") `
        -OutputDirectory $fx.Out `
        -Version "test.maps" `
        -AdditionalFiles $mapsSegmentFile

    $manifestPath = Join-Path $fx.Out "manifest.json"
    $manifest = Get-Content -Raw -Path $manifestPath | ConvertFrom-Json
    $paths = @($manifest.files | ForEach-Object { $_.path })
    foreach ($p in $paths) {
        if ($p -match '(^|/)maps(/|$)' -or $p -like '*bar.dat') {
            throw "media-path AdditionalFiles must not be in manifest: $p"
        }
    }
    $stagedMaps = Get-ChildItem -Path $fx.Out -Recurse -Filter "bar.dat" -ErrorAction SilentlyContinue
    if ($stagedMaps) { throw "media-path AdditionalFiles must not be staged" }
} finally {
    Remove-PublishFixture $fx
    if (Test-Path $mapsSegmentRoot) { Remove-PublishDirectory $mapsSegmentRoot }
}

# --- -AdditionalFiles under repo root (repoRoot restore) ---
$repoExtra = Join-Path $here "..\README.txt"
if (Test-Path $repoExtra -PathType Leaf) {
    $fx = New-PublishFixture
    try {
        & (Join-Path $here "publish-staging.ps1") `
            -DropRoot $fx.Drop `
            -SkipSync `
            -LauncherRoot $fx.LauncherFake `
            -EngineExe (Join-Path $fx.Drop "fteqw64.exe") `
            -OutputDirectory $fx.Out `
            -Version "test.extra" `
            -AdditionalFiles $repoExtra

        $manifestPath = Join-Path $fx.Out "manifest.json"
        $manifest = Get-Content -Raw -Path $manifestPath | ConvertFrom-Json
        $paths = @($manifest.files | ForEach-Object { $_.path })
        if ($paths -notcontains "Tools/qml-runtime-launcher/README.txt") {
            throw "AdditionalFiles repo-root extra missing from manifest"
        }
        $stagedExtra = Join-Path $fx.Out "Tools\qml-runtime-launcher\README.txt"
        if (-not (Test-Path $stagedExtra)) { throw "AdditionalFiles repo-root extra not staged" }
    } finally {
        Remove-PublishFixture $fx
    }
}

# --- SkipSync requires playable drop (missing engine) ---
$fx = New-PublishFixture
try {
    Remove-Item -Force (Join-Path $fx.Drop "fteqw64.exe")
    $threw = $false
    try {
        & (Join-Path $here "publish-staging.ps1") `
            -DropRoot $fx.Drop `
            -SkipSync `
            -LauncherRoot $fx.LauncherFake `
            -OutputDirectory $fx.Out `
            -Version "test.nodrop"
    } catch {
        if ($_.Exception.Message -notmatch "missing fteqw64.exe") { throw }
        $threw = $true
    }
    if (-not $threw) { throw "expected throw for SkipSync without fteqw64.exe" }
} finally {
    Remove-PublishFixture $fx
}

# --- SkipSync requires playable drop (missing progs.dat) ---
$fx = New-PublishFixture
try {
    Remove-Item -Force (Join-Path $fx.Drop "base\progs.dat")
    $threw = $false
    try {
        & (Join-Path $here "publish-staging.ps1") `
            -DropRoot $fx.Drop `
            -SkipSync `
            -LauncherRoot $fx.LauncherFake `
            -EngineExe (Join-Path $fx.Drop "fteqw64.exe") `
            -OutputDirectory $fx.Out `
            -Version "test.noprogs"
    } catch {
        if ($_.Exception.Message -notmatch "missing base/progs.dat") { throw }
        $threw = $true
    }
    if (-not $threw) { throw "expected throw for SkipSync without base/progs.dat" }
} finally {
    Remove-PublishFixture $fx
}

Write-Host "test-publish-staging-allowlist ok"
