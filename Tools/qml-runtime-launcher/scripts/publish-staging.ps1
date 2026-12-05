<#
.SYNOPSIS
  Build a download-server staging drop for the stiletto playtest updater.

.DESCRIPTION
  Writes Tools/qml-runtime-launcher/staging-drop/ containing:
    - manifest.json  (version + file list with sha256 + urls)
    - fteqw64.exe    (the engine binary)
    - fteplug_*.dll  (plugin DLLs, only if changed)
    - resources/icudt67l.dat (WebCore ICU data; required when WebCore is present)
    - base/data/web/ (web UI assets, only if changed)
    - version.txt    (same version string the client stores locally)

  The manifest always lists the complete gameplay inventory. With
  -PreviousManifest, only changed payloads are copied for upload; unchanged
  entries remain in the manifest so clients can catch up after skipped releases.

  Upload the contents of staging-drop/ into:
    https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging/

.EXAMPLE
  .\scripts\publish-staging.ps1

.EXAMPLE
  .\scripts\publish-staging.ps1 -PreviousManifest ..\staging-drop\manifest.json

.EXAMPLE
  .\scripts\publish-staging.ps1 -EngineExe ..\..\fteqw64.exe -Version 2026.07.27.1 -AdditionalFiles path\to\extra.dll
#>
[CmdletBinding()]
param(
    [string]$EngineExe,

    [string]$Version,

    [string]$StagingBaseUrl = "https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging",

    [string]$Notes = "",

    [string]$OutputDirectory,

    # Path to previous manifest.json — files whose sha256 match are skipped.
    [string]$PreviousManifest,

    # Extra files to include (resolved relative to repo root).
    [string[]]$AdditionalFiles,

    [string]$DropRoot,

    [switch]$SkipSync,

    [string]$LauncherRoot
)

$ErrorActionPreference = "Stop"

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
$resolvedRepoRoot = $repoRoot

if ([string]::IsNullOrWhiteSpace($DropRoot)) {
    $resolvedDropRoot = Join-Path (Split-Path $repoRoot -Parent) "stiletto-proto"
} else {
    $resolvedDropRoot = [System.IO.Path]::GetFullPath($DropRoot)
}

if ([string]::IsNullOrWhiteSpace($LauncherRoot)) {
    $resolvedLauncherRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
} else {
    $resolvedLauncherRoot = [System.IO.Path]::GetFullPath($LauncherRoot)
}

. (Join-Path $PSScriptRoot "sync-playtest-drop.ps1")

$repoRoot = $resolvedRepoRoot
$DropRoot = $resolvedDropRoot
$LauncherRoot = $resolvedLauncherRoot

if (-not $SkipSync) {
    & (Join-Path $PSScriptRoot "sync-playtest-drop.ps1") -RepoRoot $repoRoot -DropRoot $DropRoot
}

if (-not (Test-Path (Join-Path $DropRoot "fteqw64.exe") -PathType Leaf)) {
    throw "missing fteqw64.exe in playtest drop at $DropRoot"
}
if (-not (Test-Path (Join-Path $DropRoot "base\progs.dat") -PathType Leaf)) {
    throw "missing base/progs.dat in playtest drop at $DropRoot"
}
if ((Test-Path (Join-Path $DropRoot "vorbisfile.dll") -PathType Leaf) -or
    (Test-Path (Join-Path $DropRoot "base\music\menu_boot.ogg") -PathType Leaf)) {
    foreach ($dependency in @("vorbisfile.dll", "libogg-0.dll", "libvorbis-0.dll")) {
        if (-not (Test-Path (Join-Path $DropRoot $dependency) -PathType Leaf)) {
            throw "Ogg audio requires $dependency in the playtest drop at $DropRoot"
        }
    }
}

function ConvertTo-EncodedRelativePath([string]$Path) {
    return (($Path -split '[\\/]') | ForEach-Object { [Uri]::EscapeDataString($_) }) -join "/"
}

if ([string]::IsNullOrWhiteSpace($EngineExe)) {
    $EngineExe = Join-Path $DropRoot "fteqw64.exe"
} else {
    $EngineExe = (Resolve-Path $EngineExe).Path
}

if ([string]::IsNullOrWhiteSpace($Version)) {
    $Version = (Get-Date).ToString("yyyy.MMdd.HHmm")
}

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
    $OutputDirectory = Join-Path $projectRoot "staging-drop"
}

$StagingBaseUrl = $StagingBaseUrl.TrimEnd("/")
$StagingBaseUrl = $StagingBaseUrl -replace '/$', ''
$out = [System.IO.Path]::GetFullPath($OutputDirectory)

# Load previous manifest for diffing.
$previousHashes = @{}
$previousUrls = @{}
if ($PreviousManifest -and (Test-Path $PreviousManifest -PathType Leaf)) {
    try {
        $prev = Get-Content -Raw -Path $PreviousManifest | ConvertFrom-Json
        foreach ($f in $prev.files) {
            $previousHashes[$f.path] = $f.sha256
            $previousUrls[$f.path] = $f.url
        }
        Write-Host "Loaded $($previousHashes.Count) previous entries from $PreviousManifest"
    } catch {
        Write-Warning "Could not read previous manifest: $_"
    }
}

# Build list of [@{source; path}] candidates from the playtest drop allowlist.
$candidates = @()

$candidates = @(Get-PlaytestRuntimeFiles -Root $DropRoot | Where-Object { $_.path -notin @('fteqw64.exe', 'stiletto.exe') })
foreach ($engineName in @('fteqw64.exe', 'stiletto.exe')) {
    $candidates += [pscustomobject]@{ source = $EngineExe; path = $engineName }
}
$webcorePresent = (Test-Path (Join-Path $DropRoot 'fteplug_webcore_x64.dll')) -or
    (Test-Path (Join-Path $DropRoot 'ftewebcore.dll'))
if ($webcorePresent -and -not (Test-Path (Join-Path $DropRoot 'resources/icudt67l.dat'))) {
    throw 'WebCore is present but resources/icudt67l.dat is missing from the playtest drop.'
}

$launcherExe = Join-Path $LauncherRoot "NuclideLauncher.exe"
if (-not (Test-Path $launcherExe -PathType Leaf)) {
    $launcherExe = Join-Path $LauncherRoot "actual final dist\NuclideLauncher.exe"
}
if (-not (Test-Path $launcherExe -PathType Leaf)) {
    throw "NuclideLauncher.exe not found under $LauncherRoot (also checked actual final dist\NuclideLauncher.exe)."
}

$mainQml = Join-Path $LauncherRoot "app\main.qml"
if (-not (Test-Path $mainQml -PathType Leaf)) {
    throw "app/main.qml not found under $LauncherRoot\app."
}

$candidates += [PSCustomObject]@{
    source = $launcherExe
    path   = "launcher/NuclideLauncher.exe"
}
foreach ($rel in @("app/main.qml", "app/MainForm.ui.qml", "app/config.json")) {
    $candidates += [PSCustomObject]@{
        source = Join-Path $LauncherRoot ($rel -replace "/", "\")
        path   = "launcher/$rel"
    }
}

$mediaSegmentPattern = '(^|[\\/])(runtime)([\\/]|$)'

foreach ($f in $AdditionalFiles) {
    if ([string]::IsNullOrWhiteSpace($f)) {
        continue
    }
    $resolved = if ([System.IO.Path]::IsPathRooted($f)) { $f } else { Join-Path $repoRoot $f }
    $resolved = (Resolve-Path $resolved -ErrorAction Stop).Path
    $leaf = [System.IO.Path]::GetFileName($resolved)

    if (Test-PlaytestExcludedLeaf -LeafName $leaf) {
        Write-Host "  skipping additional file (excluded): $leaf"
        continue
    }
    if ($leaf.EndsWith('.qc', [StringComparison]::OrdinalIgnoreCase)) {
        Write-Host "  skipping additional file (.qc): $leaf"
        continue
    }
    $underRepoRoot = (
        $resolved -eq $repoRoot -or
        $resolved.StartsWith($repoRoot + '\', [StringComparison]::OrdinalIgnoreCase) -or
        $resolved.StartsWith($repoRoot + '/', [StringComparison]::OrdinalIgnoreCase)
    )
    if (-not $underRepoRoot) {
        Write-Host "  skipping additional file (outside repo root): $f"
        continue
    }
    $rel = $resolved.Substring($repoRoot.Length).TrimStart("/", "\")
    if (Test-PlaytestRecursiveSkip -RelativePath $rel -LeafName $leaf) {
        Write-Host "  skipping additional file (recursive skip): $rel"
        continue
    }
    if ($rel -match $mediaSegmentPattern -or $resolved -match $mediaSegmentPattern) {
        Write-Host "  skipping additional file (media path): $rel"
        continue
    }
    $candidates += [PSCustomObject]@{
        source = $resolved
        path   = ($rel -replace '\\', '/')
    }
}

# Retain every manifest entry; mark only changed payloads for upload.
$files = @()
$changedCount = 0
$skippedCount = 0
$manifestUrlsChanged = $false
foreach ($c in $candidates) {
    if (-not (Test-Path -LiteralPath $c.source -PathType Leaf)) {
        Write-Host "  skipping $($c.path) (source not found)"
        continue
    }
    $sha = (Get-FileHash -LiteralPath $c.source -Algorithm SHA256).Hash.ToLowerInvariant()
    $size = (Get-Item -LiteralPath $c.source).Length

    $url = $StagingBaseUrl.TrimEnd("/") + "/" + (ConvertTo-EncodedRelativePath $c.path) + '?mime=application/octet-stream'
    # A new host/directory needs a complete baseline, even when bytes match.
    # Query-only changes can reuse payloads already stored at the same path.
    $locationChanged = $previousUrls.ContainsKey($c.path) -and
        ([string]$previousUrls[$c.path]).Split('?')[0] -ne $url.Split('?')[0]
    $changed = $locationChanged -or -not ($previousHashes.ContainsKey($c.path) -and $previousHashes[$c.path] -eq $sha)
    if ($changed) { $changedCount++ } else { $skippedCount++ }

    # Keep CDN HTML rewriting (such as analytics injection) out of game files.
    if ($previousUrls[$c.path] -ne $url) { $manifestUrlsChanged = $true }
    $files += [PSCustomObject]@{
        source = $c.source
        path   = $c.path
        url    = $url
        sha256 = $sha
        size   = $size
        changed = $changed
    }
}
if ($changedCount -eq 0 -and $previousHashes.Count -eq $files.Count -and -not $manifestUrlsChanged) {
    Write-Host ""
    Write-Host "Nothing changed — no files to publish."
    return
}

# Never clear a source directory or a parent of one when refreshing staging.
foreach ($sourceRoot in @($repoRoot, $DropRoot, $LauncherRoot)) {
    $sourceRoot = [IO.Path]::GetFullPath($sourceRoot).TrimEnd('\', '/')
    if ($sourceRoot -eq $out.TrimEnd('\', '/') -or
        $sourceRoot.StartsWith($out.TrimEnd('\', '/') + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'OutputDirectory must not contain the source or playtest folders.'
    }
}
foreach ($candidate in $candidates) {
    if ([IO.Path]::GetFullPath($candidate.source).StartsWith($out.TrimEnd('\', '/') + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'OutputDirectory contains a release source file.'
    }
}
if (Test-Path -LiteralPath $out) { Remove-Item -LiteralPath $out -Recurse -Force }
New-Item -ItemType Directory -Path $out | Out-Null

if ([string]::IsNullOrWhiteSpace($Notes)) {
    $Notes = "Nightly engine build $Version"
}

$manifest = [ordered]@{
    version = $Version
    notes   = $Notes
    files   = @($files | ForEach-Object {
        [ordered]@{
            path   = $_.path
            url    = $_.url
            sha256 = $_.sha256
            size   = $_.size
        }
    })
}

$manifestPath = Join-Path $out "manifest.json"
$manifest | ConvertTo-Json -Depth 5 | Set-Content -Encoding utf8 -Path $manifestPath

# Copy files to staging drop, preserving directory structure.
foreach ($f in $files | Where-Object { $_.changed }) {
    $dest = Join-Path $out $f.path
    $destDir = Split-Path -Parent $dest
    if (-not (Test-Path $destDir -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    }
    Copy-Item -LiteralPath $f.source -Destination $dest -Force
}

Set-Content -Encoding ascii -Path (Join-Path $out "version.txt") -Value $Version

Write-Host ""
Write-Host "Staging drop ready: $out"
Write-Host "  version:   $Version"
Write-Host "  files:     $changedCount changed, $skippedCount unchanged (skipped)"
Write-Host ""
Write-Host "Upload ALL files in that folder to:"
Write-Host "  $StagingBaseUrl/"
Write-Host ""
Write-Host "Client config already points at:"
Write-Host "  $StagingBaseUrl/manifest.json"
