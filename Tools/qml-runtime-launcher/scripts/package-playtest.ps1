[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$DropRoot,
    [Parameter(Mandatory = $true)][string]$ManifestPath,
    [Parameter(Mandatory = $true)][string]$OutputDirectory,
    [string]$LauncherPackage,
    [string]$LauncherRoot = (Join-Path $PSScriptRoot '..'),
    [string]$SevenZip = 'C:\Program Files\7-Zip\7z.exe'
)
$ErrorActionPreference = 'Stop'
# Dot-sourcing the shared library has RepoRoot/DropRoot parameters; retain inputs.
$packageDrop = [IO.Path]::GetFullPath($DropRoot)
. (Join-Path $PSScriptRoot 'sync-playtest-drop.ps1')
$packageOutput = [IO.Path]::GetFullPath($OutputDirectory)
if (Test-Path -LiteralPath $packageOutput) { throw 'Use a new OutputDirectory for a clean distribution.' }
if (-not $LauncherPackage) { $LauncherPackage = Join-Path $PSScriptRoot '../dist' }
. (Join-Path $PSScriptRoot 'updater-package.ps1')
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ([IO.Path]::GetFullPath($LauncherRoot).TrimEnd('\', '/') -eq $projectRoot) {
    & (Join-Path $PSScriptRoot 'build-updater.ps1') | Out-Host
}
$manifest = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
$gameOutput = Join-Path $packageOutput 'stiletto-proto'
$bundleOutput = Join-Path $packageOutput 'actual final dist'
$bundleGame = Join-Path $bundleOutput 'game'
[void][IO.Directory]::CreateDirectory($packageOutput)
Copy-Item -LiteralPath $LauncherPackage -Destination $bundleOutput -Recurse
# The template supplies Qt dependencies; source supplies the current updater.
Copy-Item -LiteralPath (Join-Path $LauncherRoot 'NuclideLauncher.exe') -Destination $bundleOutput -Force
Copy-CurrentUpdaterApp -LauncherRoot $LauncherRoot -Destination (Join-Path $bundleOutput 'app')
$inventory = @(Get-PlaytestRuntimeFiles -Root $packageDrop)
foreach ($entry in $inventory) {
    foreach ($destinationRoot in @($gameOutput, $bundleGame)) {
        $destination = Join-Path $destinationRoot $entry.path
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
        [IO.File]::Copy($entry.source, $destination, $true)
    }
}
foreach ($destinationRoot in @($gameOutput, $bundleGame)) {
    Set-Content -LiteralPath (Join-Path $destinationRoot 'version.txt') -Value $manifest.version -Encoding ascii
}
foreach ($entry in $manifest.files) {
    $destination = if ($entry.path.StartsWith('launcher/')) {
        Join-Path $bundleOutput $entry.path.Substring(9)
    } else { Join-Path $bundleGame $entry.path }
    if (-not (Test-Path -LiteralPath $destination) -or
        (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ne $entry.sha256) {
        throw "Archive content does not match update manifest: $($entry.path)"
    }
}
@"
Stiletto playtest $($manifest.version)

Play: NuclideLauncher.exe, then press Play (or run game\stiletto.exe directly).
Update: NuclideLauncher.exe (close the game first).
Keep the updater, app/ and runtime/ above the game/ folder.

Default controls: WASD move; Space jump; Ctrl crouch; Mouse1 attack;
Mouse2 tool; Mouse4/Alt melee; Q guard; Shift groove; Z/X/C actions;
R weapon mode; B choose hero; M arena/team selector; T chat; Tab scores.
Bot matches (game console): exec play-duel-vs-bot.cfg or exec play-arch-vs-bots.cfg.
Open the arena menu, choose a hero, and ready up.
Personal settings are not included. Existing installs keep their saved controls;
use "exec default_controls.cfg" in the console to explicitly reset them.
"@ | Set-Content -LiteralPath (Join-Path $bundleOutput 'README.txt') -Encoding utf8
Push-Location -LiteralPath $packageOutput
try {
    foreach ($package in @(@('stiletto-proto.7z', 'stiletto-proto'), @('updater.7z', 'actual final dist'))) {
        & $SevenZip a -t7z '-mx=3' '-mmt=4' $package[0] $package[1] *> ($package[0] + '.build.log')
        if ($LASTEXITCODE -ne 0) { throw "Archive creation failed: $($package[0])" }
        & $SevenZip t $package[0] *> ($package[0] + '.test.log')
        if ($LASTEXITCODE -ne 0) { throw "Archive validation failed: $($package[0])" }
    }
} finally { Pop-Location }
Write-Host "Packaged $($manifest.version): $($inventory.Count) gameplay files; both archives verified."
