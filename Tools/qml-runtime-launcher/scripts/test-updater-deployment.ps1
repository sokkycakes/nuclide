$ErrorActionPreference = 'Stop'
$sevenZip = 'C:/Program Files/7-Zip/7z.exe'
$testRoot = Join-Path ([IO.Path]::GetTempPath()) ('updater-deploy-' + [guid]::NewGuid().ToString('n'))
$current = Join-Path $testRoot 'current'
$archives = Join-Path $testRoot 'archives'
$server = Join-Path $testRoot 'server'
$scripts = Join-Path $testRoot 'Tools/qml-runtime-launcher/scripts'
$baseUrl = 'https://downloads.heartheartheart.xyz/stilettoplaytestbuilds'
$manifestUrl = "$baseUrl/staging/manifest.json"
function Write-Fixture([string]$Path, [string]$Content) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path, $Content, [Text.UTF8Encoding]::new($false))
}
function Assert-SameFile([string]$First, [string]$Second) {
    if ((Get-FileHash -LiteralPath $First).Hash -ne (Get-FileHash -LiteralPath $Second).Hash) { throw "Files differ: $First" }
}
try {
    [void][IO.Directory]::CreateDirectory($scripts)
    foreach ($name in @('updater-package.ps1', 'publish-staging-upload.ps1', 'publish-archives-upload.ps1',
        'publish-staging.ps1', 'package-playtest.ps1', 'sync-playtest-drop.ps1')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $scripts
    }
    # The transport records the actual uploader's ordering and published bytes.
    Write-Fixture (Join-Path $testRoot 'Tools/download-server/sftp.ps1') @'
function Send-DownloadServerFiles {
    param([object[]]$Files, [string]$BaseUrl)
    $serverRoot = Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'server'
    $relative = ([Uri]$BaseUrl).AbsolutePath.Trim('/').Substring('stilettoplaytestbuilds'.Length).Trim('/')
    foreach ($entry in $Files) {
        $destination = Join-Path (Join-Path $serverRoot $relative) $entry.Path
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
        Copy-Item -LiteralPath $entry.Source -Destination $destination -Force
        Add-Content -LiteralPath (Join-Path $serverRoot 'uploads.txt') -Value ($relative + '/' + $entry.Path)
    }
}
function Get-DownloadServerManifest {
    param([string]$BaseUrl)
    $serverRoot = Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'server'
    Get-Content -LiteralPath (Join-Path $serverRoot 'staging/manifest.json') -Raw | ConvertFrom-Json
}
'@
    foreach ($path in @('NuclideLauncher.exe', 'app/main.qml', 'app/MainForm.ui.qml')) { Write-Fixture (Join-Path $current $path) "current-$path" }
    Write-Fixture (Join-Path $current 'app/config.json') (@{manifestURL=$manifestUrl} | ConvertTo-Json)
    $template = Join-Path $testRoot 'template'
    foreach ($path in @('NuclideLauncher.exe', 'app/main.qml', 'app/MainForm.ui.qml', 'runtime/qml.exe')) { Write-Fixture (Join-Path $template $path) "old-$path" }
    Write-Fixture (Join-Path $template 'app/config.json') '{"manifestURL":"https://old.invalid/manifest.json"}'
    $bundle = Join-Path $archives 'actual final dist'
    [void][IO.Directory]::CreateDirectory($archives)
    Copy-Item -LiteralPath $template -Destination $bundle -Recurse
    Write-Fixture (Join-Path $bundle 'game/base/progs.dat') 'published-game'
    Write-Fixture (Join-Path $bundle 'game/version.txt') 'test.1'
    & $sevenZip a -t7z (Join-Path $archives 'updater.7z') $bundle *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the stale updater fixture.' }
    Write-Fixture (Join-Path $archives 'stiletto-proto.7z') 'unchanged-game-archive'
    $drop = Join-Path $testRoot 'drop'
    Write-Fixture (Join-Path $drop 'fteqw64.exe') 'engine'
    Write-Fixture (Join-Path $drop 'base/progs.dat') 'published-game'
    . (Join-Path $PSScriptRoot 'updater-package.ps1')
    $gameEntry = [ordered]@{path='base/progs.dat';url="$baseUrl/staging/base/progs.dat";sha256=(Get-FileHash (Join-Path $drop 'base/progs.dat')).Hash.ToLowerInvariant();size=14}
    $initial = @{version='test.1';notes='initial';files=@($gameEntry)}
    Write-Fixture (Join-Path $server 'staging/manifest.json') ($initial | ConvertTo-Json -Depth 5)
    $stage = Join-Path $testRoot 'stage'
    Write-Fixture (Join-Path $stage 'stale-game.bin') 'must-not-upload'
    & (Join-Path $scripts 'publish-staging-upload.ps1') -UpdaterOnly -LauncherRoot $current -UpdaterArchive (Join-Path $archives 'updater.7z') -OutputDirectory $stage -Version 'test.2' -StagingBaseUrl "$baseUrl/staging"
    $published = Get-Content -LiteralPath (Join-Path $server 'staging/manifest.json') -Raw | ConvertFrom-Json
    if ($published.version -ne 'test.2' -or $published.files.Count -ne 5 -or
        ($published.files | Where-Object path -eq 'base/progs.dat').sha256 -ne $gameEntry.sha256) { throw 'Updater-only release changed or lost gameplay.' }
    if (Test-Path -LiteralPath (Join-Path $server 'staging/stale-game.bin')) { throw 'Updater-only release uploaded stale staging payloads.' }
    if ((Get-Content -LiteralPath (Join-Path $server 'uploads.txt') -Tail 1) -ne 'staging/manifest.json') { throw 'Manifest was not committed last.' }
    $extract = Join-Path $testRoot 'extract'
    & $sevenZip x -y ('-o' + $extract) (Join-Path $server 'updater.7z') *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the published archive.' }
    foreach ($entry in Get-UpdaterPayloadFiles -LauncherRoot $current -ManifestUrl $manifestUrl) {
        Assert-SameFile $entry.source (Join-Path (Join-Path $extract 'actual final dist') $entry.path.Substring(9))
        Assert-SameFile $entry.source (Join-Path (Join-Path $server 'staging') $entry.path)
    }
    if ([IO.File]::ReadAllText((Join-Path $extract 'actual final dist/game/base/progs.dat')) -ne 'published-game' -or
        [IO.File]::ReadAllText((Join-Path $extract 'actual final dist/game/version.txt')) -ne 'test.1') { throw 'Archive refresh changed bundled gameplay.' }
    & (Join-Path $scripts 'publish-archives-upload.ps1') -ArchiveDirectory $archives -LauncherRoot $current -BaseUrl "$baseUrl/archives" -ManifestUrl $manifestUrl
    Assert-SameFile (Join-Path $archives 'stiletto-proto.7z') (Join-Path $server 'archives/stiletto-proto.7z')
    Assert-SameFile (Join-Path $archives 'updater.7z') (Join-Path $server 'archives/updater.7z')
    $wrongServerRejected = $false
    try { & (Join-Path $scripts 'publish-archives-upload.ps1') -ArchiveDirectory $archives -LauncherRoot $current -BaseUrl "$baseUrl/wrong-server" } catch {
        if ($_ -notmatch 'Updater config points') { throw }
        $wrongServerRejected = $true
    }
    if (-not $wrongServerRejected -or (Test-Path -LiteralPath (Join-Path $server 'wrong-server'))) { throw 'Wrong-server updater was published.' }
    $fullManifest = Join-Path $testRoot 'full-manifest.json'
    & (Join-Path $scripts 'publish-staging.ps1') -SkipSync -DropRoot $drop -LauncherRoot $current -OutputDirectory (Join-Path $testRoot 'full-stage') -Version 'test.3' | Out-Null
    Copy-Item -LiteralPath (Join-Path $testRoot 'full-stage/manifest.json') -Destination $fullManifest
    & (Join-Path $scripts 'package-playtest.ps1') -DropRoot $drop -ManifestPath $fullManifest -OutputDirectory (Join-Path $testRoot 'full-package') -LauncherPackage $template -LauncherRoot $current | Out-Null
    Assert-SameFile (Join-Path $current 'NuclideLauncher.exe') (Join-Path $testRoot 'full-package/actual final dist/NuclideLauncher.exe')
    Assert-SameFile (Join-Path $current 'app/config.json') (Join-Path $testRoot 'full-package/actual final dist/app/config.json')
    Write-Host 'PASS: stale archive refresh, current self-patch, manifest-last upload, gameplay preservation, wrong-server rejection, and stale-template full packaging.'
} finally {
    $resolved = [IO.Path]::GetFullPath($testRoot)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolved) -notmatch '^updater-deploy-[a-f0-9]{32}$') { throw 'Unsafe test cleanup path.' }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
