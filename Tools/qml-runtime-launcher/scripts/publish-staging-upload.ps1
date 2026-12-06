<#
.SYNOPSIS
  Generate and upload the Nuclide updater staging drop to the download server.
#>
[CmdletBinding()]
param(
    [string]$EngineExe,
    [string]$Version,
    [string]$Notes = "",
    [string]$OutputDirectory,
    [string]$PreviousManifest,
    [string[]]$AdditionalFiles,
    [string]$StagingBaseUrl = "https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging",
    [string]$DropRoot,
    [switch]$SkipSync,
    [string]$LauncherRoot,
    [switch]$UpdaterOnly,
    [string]$UpdaterArchive,
    [string]$ArchiveBaseUrl,
    [string]$SevenZip = 'C:/Program Files/7-Zip/7z.exe'
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot '../../download-server/sftp.ps1')
. (Join-Path $PSScriptRoot 'updater-package.ps1')
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (-not $LauncherRoot) { $LauncherRoot = $projectRoot }
if ([IO.Path]::GetFullPath($LauncherRoot).TrimEnd('\', '/') -eq $projectRoot) {
    & (Join-Path $PSScriptRoot 'build-updater.ps1') | Out-Host
    if (-not $UpdaterArchive) { $UpdaterArchive = Join-Path $projectRoot 'updater.7z' }
}
$manifestUrl = $StagingBaseUrl.TrimEnd('/') + '/manifest.json'
$updaterFiles = @(Get-UpdaterPayloadFiles -LauncherRoot $LauncherRoot -ManifestUrl $manifestUrl)
if ($UpdaterArchive) {
    if (-not $ArchiveBaseUrl) { $ArchiveBaseUrl = $StagingBaseUrl.TrimEnd('/') -replace '/staging$', '' }
    Update-UpdaterArchive -ArchivePath $UpdaterArchive -LauncherRoot $LauncherRoot -ManifestUrl $manifestUrl -SevenZip $SevenZip
}

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) {
    $OutputDirectory = Join-Path (Resolve-Path (Join-Path $PSScriptRoot "..")).Path "staging-drop"
}

$publishArgs = @{
    OutputDirectory = $OutputDirectory
    StagingBaseUrl  = $StagingBaseUrl
}
foreach ($name in @("EngineExe", "Version", "Notes", "PreviousManifest", "AdditionalFiles", "DropRoot", "SkipSync", "LauncherRoot")) {
    $value = Get-Variable -Name $name -ValueOnly
    if ($null -ne $value -and -not ($value -is [string] -and [string]::IsNullOrWhiteSpace($value))) {
        $publishArgs[$name] = $value
    }
}

$out = [IO.Path]::GetFullPath($OutputDirectory)
$manifestPath = Join-Path $out "manifest.json"
$manifestExisted = $false
$manifestWriteTimeUtc = $null
if (Test-Path $manifestPath -PathType Leaf) {
    $manifestExisted = $true
    $manifestWriteTimeUtc = (Get-Item $manifestPath).LastWriteTimeUtc
}

if ($UpdaterOnly) {
    # An updater release must retain the public gameplay inventory and payloads.
    $manifest = Get-DownloadServerManifest -BaseUrl $StagingBaseUrl
    if (-not $manifest.version -or -not $manifest.files.Count) { throw 'The public manifest is incomplete.' }
    if (-not $Version) { $Version = (Get-Date).ToString('yyyy.MMdd.HHmm') }
    if ($Version -eq $manifest.version) { throw 'An updater release needs a new version so existing installs offer Update.' }
    $manifest.version = $Version
    $manifest.notes = if ($Notes) { $Notes } else { 'Updater fixes; gameplay files unchanged.' }
    $manifest.files = @($manifest.files | Where-Object { $_.path -notin $updaterFiles.path }) + @(
        $updaterFiles | ForEach-Object {
            [ordered]@{
                path = $_.path
                url = $StagingBaseUrl.TrimEnd('/') + '/' + $_.path + '?mime=application/octet-stream'
                sha256 = (Get-FileHash -LiteralPath $_.source -Algorithm SHA256).Hash.ToLowerInvariant()
                size = (Get-Item -LiteralPath $_.source).Length
            }
        }
    )
    [void][IO.Directory]::CreateDirectory($out)
    foreach ($entry in $updaterFiles) {
        $destination = Join-Path $out $entry.path
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
        if ([IO.Path]::GetFullPath($entry.source) -eq [IO.Path]::GetFullPath($destination)) { throw 'OutputDirectory overlaps the updater source.' }
        Copy-Item -LiteralPath $entry.source -Destination $destination -Force
    }
    $manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding utf8
    Set-Content -LiteralPath (Join-Path $out 'version.txt') -Value $Version -Encoding ascii
} else {
    & (Join-Path $PSScriptRoot "publish-staging.ps1") @publishArgs
}

# Refresh the public installer even when the gameplay manifest has no changes.
if ($UpdaterArchive) {
    Send-DownloadServerFiles -Files @([pscustomobject]@{Source=$UpdaterArchive;Path='updater.7z'}) -BaseUrl $ArchiveBaseUrl
}

if (-not (Test-Path $manifestPath -PathType Leaf)) {
    Write-Host "Nothing changed — generate returned without writing a drop."
    return
}
if ($manifestExisted) {
    $newWriteTimeUtc = (Get-Item $manifestPath).LastWriteTimeUtc
    if ($newWriteTimeUtc -eq $manifestWriteTimeUtc) {
        Write-Host "Nothing changed — skipping upload."
        return
    }
}

$payloadFiles = if ($UpdaterOnly) {
    @($updaterFiles | ForEach-Object { Get-Item -LiteralPath (Join-Path $out $_.path) }) +
        @(Get-Item -LiteralPath (Join-Path $out 'version.txt'))
} else {
    Get-ChildItem -LiteralPath $out -File -Recurse |
        Where-Object { $_.FullName -ne $manifestPath } | Sort-Object FullName
}
$uploads = @($payloadFiles | ForEach-Object {
    [PSCustomObject]@{
        Source = $_.FullName
        Path = $_.FullName.Substring($out.Length).TrimStart('\', '/').Replace('\', '/')
    }
})
# Publish the manifest only once all payloads have transferred and been renamed.
$uploads += [PSCustomObject]@{ Source = $manifestPath; Path = 'manifest.json' }
Send-DownloadServerFiles -Files $uploads -BaseUrl $StagingBaseUrl

Write-Host ""
Write-Host "Published staging version to:"
Write-Host "  $($StagingBaseUrl.TrimEnd('/') + '/manifest.json')"
