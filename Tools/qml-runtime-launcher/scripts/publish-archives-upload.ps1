[CmdletBinding()]
param(
    [string]$ArchiveDirectory = (Join-Path $PSScriptRoot '..'),
    [string]$BaseUrl = 'https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/',
    [string]$LauncherRoot = (Join-Path $PSScriptRoot '..'),
    [string]$ManifestUrl,
    [string]$SevenZip = 'C:/Program Files/7-Zip/7z.exe'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../../download-server/sftp.ps1')
. (Join-Path $PSScriptRoot 'updater-package.ps1')
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ([IO.Path]::GetFullPath($LauncherRoot).TrimEnd('\', '/') -eq $projectRoot) {
    & (Join-Path $PSScriptRoot 'build-updater.ps1') | Out-Host
}
if (-not $ManifestUrl) { $ManifestUrl = $BaseUrl.TrimEnd('/') + '/staging/manifest.json' }
foreach ($name in @('stiletto-proto.7z', 'updater.7z')) {
    if (-not (Test-Path -LiteralPath (Join-Path $ArchiveDirectory $name) -PathType Leaf)) { throw "Missing archive: $name" }
}
Update-UpdaterArchive -ArchivePath (Join-Path $ArchiveDirectory 'updater.7z') -LauncherRoot $LauncherRoot -ManifestUrl $ManifestUrl -SevenZip $SevenZip
$archives = @('stiletto-proto.7z', 'updater.7z') | ForEach-Object {
    [PSCustomObject]@{
        Source = (Resolve-Path -LiteralPath (Join-Path $ArchiveDirectory $_)).Path
        Path = $_
    }
}
Send-DownloadServerFiles -Files @($archives) -BaseUrl $BaseUrl
