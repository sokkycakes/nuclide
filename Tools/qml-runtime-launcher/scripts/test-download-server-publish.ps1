# Integration check against the configured server, confined to a unique fixture.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
. (Join-Path $here '../../download-server/sftp.ps1')
$fixtureId = [Guid]::NewGuid().ToString('n')
$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) "download-publish-test-$fixtureId"
$remoteRoot = "/srv/downloads/files/stilettoplaytestbuilds/staging/publish-test-$fixtureId"
$baseUrl = "https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/staging/publish-test-$fixtureId"
$key = Join-Path $env:USERPROFILE '.ssh\codex_downloads_192_168_1_74'
$sshArgs = @('-i', $key, '-o', 'IdentitiesOnly=yes', '-o', 'BatchMode=yes',
    '-o', 'StrictHostKeyChecking=yes', '-o', "UserKnownHostsFile=${key}.known_hosts")
$drop = Join-Path $fixtureRoot 'drop'
$launcher = Join-Path $fixtureRoot 'launcher'
$output = Join-Path $fixtureRoot 'out'
$client = Join-Path $fixtureRoot 'client'
$archives = Join-Path $fixtureRoot 'archives'

function Write-FixtureFile([string]$Path, [string]$Content) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path, $Content, [Text.UTF8Encoding]::new($false))
}

function Get-PublishedManifest {
    $content = (Invoke-WebRequest -Uri "$baseUrl/manifest.json" -UseBasicParsing).Content
    if ($content -is [byte[]]) { $content = [Text.Encoding]::UTF8.GetString($content) }
    return $content | ConvertFrom-Json
}

try {
    Write-FixtureFile (Join-Path $drop 'fteqw64.exe') 'fixture-engine'
    Write-FixtureFile (Join-Path $drop 'base/progs.dat') 'first-progs'
    Write-FixtureFile (Join-Path $drop 'base/data/web/hud/a [b].html') '<html><body>Unmodified game HUD bytes</body></html>'
    Write-FixtureFile (Join-Path $launcher 'app/main.qml') 'fixture-qml'
    Write-FixtureFile (Join-Path $launcher 'app/MainForm.ui.qml') 'fixture-form'
    Write-FixtureFile (Join-Path $launcher 'app/config.json') (@{manifestURL="$baseUrl/manifest.json"} | ConvertTo-Json)
    Copy-Item -LiteralPath (Join-Path $here '../NuclideLauncher.exe') -Destination (Join-Path $launcher 'NuclideLauncher.exe')

    & (Join-Path $here 'publish-staging-upload.ps1') -DropRoot $drop -SkipSync -LauncherRoot $launcher -OutputDirectory $output -StagingBaseUrl $baseUrl -Version 'publish-test.1'
    $manifest = Get-PublishedManifest
    if ($manifest.version -ne 'publish-test.1') { throw 'First manifest was not published.' }
    foreach ($entry in $manifest.files) {
        $download = Join-Path $fixtureRoot 'downloaded.bin'
        $response = Invoke-WebRequest -Uri $entry.url -OutFile $download -PassThru -UseBasicParsing
        if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash -ne $entry.sha256) { throw "Published bytes differ: $($entry.path)" }
        if ($entry.path.EndsWith('.html') -and $response.Headers['Content-Type'] -notmatch '^application/octet-stream') { throw 'HUD HTML must be served as unmodified binary payload.' }
    }

    [void][IO.Directory]::CreateDirectory((Join-Path $client 'app'))
    Copy-Item -LiteralPath (Join-Path $launcher 'NuclideLauncher.exe') -Destination (Join-Path $client 'NuclideLauncher.exe')
    Copy-Item -LiteralPath (Join-Path $launcher 'app/config.json') -Destination (Join-Path $client 'app/config.json')
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = Join-Path $client 'NuclideLauncher.exe'
    $start.Arguments = '--apply'
    $start.WorkingDirectory = $client
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $process = [Diagnostics.Process]::Start($start)
    try {
        if (-not $process.WaitForExit(60000)) { $process.Kill(); throw 'Native patcher timed out against the public server.' }
        $status = Get-Content -LiteralPath (Join-Path $client 'apply-status.json') -Raw | ConvertFrom-Json
        if ($process.ExitCode -ne 0 -or $status.phase -ne 'done') { throw "Native patcher failed: $($status | ConvertTo-Json -Compress)" }
    } finally { $process.Dispose() }
    if ((Get-Content -LiteralPath (Join-Path $client 'game/version.txt') -Raw).Trim() -ne 'publish-test.1' -or
        (Get-FileHash -LiteralPath (Join-Path $client 'game/base/data/web/hud/a [b].html') -Algorithm SHA256).Hash -ne
        (Get-FileHash -LiteralPath (Join-Path $drop 'base/data/web/hud/a [b].html') -Algorithm SHA256).Hash) {
        throw 'Native patcher did not install the public payload correctly.'
    }

    Write-FixtureFile (Join-Path $drop 'base/progs.dat') 'second-progs'
    & (Join-Path $here 'publish-staging-upload.ps1') -DropRoot $drop -SkipSync -LauncherRoot $launcher -OutputDirectory $output -StagingBaseUrl $baseUrl -Version 'publish-test.2' -PreviousManifest (Join-Path $output 'manifest.json')
    $manifest = Get-PublishedManifest
    if ($manifest.version -ne 'publish-test.2') { throw 'Incremental publish did not replace the existing manifest.' }
    if (Test-Path -LiteralPath (Join-Path $output 'fteqw64.exe')) { throw 'Incremental publish unnecessarily recopied unchanged payloads.' }
    $engine = Invoke-WebRequest -Uri "$baseUrl/fteqw64.exe" -UseBasicParsing
    if ([Text.Encoding]::UTF8.GetString([byte[]]$engine.Content) -ne 'fixture-engine') { throw 'Incremental publish lost an unchanged payload.' }

    # A real server-side permission failure must stop before manifest commit.
    ssh @sshArgs root@192.168.1.74 "install -d -o root -g root -m 0555 '$remoteRoot/blocked'"
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the isolated upload failure fixture.' }
    $failedManifest = Join-Path $fixtureRoot 'failed-manifest.json'
    Write-FixtureFile $failedManifest '{"version":"must-not-publish","files":[]}'
    $threw = $false
    try {
        Send-DownloadServerFiles -BaseUrl $baseUrl -Files @(
            [PSCustomObject]@{Source=(Join-Path $drop 'fteqw64.exe');Path='blocked/payload.bin'},
            [PSCustomObject]@{Source=$failedManifest;Path='manifest.json'}
        )
    } catch {
        if ($_.Exception.Message -notmatch 'SFTP publish failed') { throw }
        $threw = $true
    }
    if (-not $threw -or (Get-PublishedManifest).version -ne 'publish-test.2') { throw 'Failed payload upload advanced the manifest.' }

    Write-FixtureFile (Join-Path $archives 'stiletto-proto.7z') 'game-archive-fixture'
    $archiveBundle = Join-Path $archives 'actual final dist'
    [void][IO.Directory]::CreateDirectory((Join-Path $archiveBundle 'runtime'))
    Copy-Item -LiteralPath (Join-Path $launcher 'NuclideLauncher.exe') -Destination $archiveBundle
    Copy-Item -LiteralPath (Join-Path $launcher 'app') -Destination $archiveBundle -Recurse
    Write-FixtureFile (Join-Path $archiveBundle 'runtime/qml.exe') 'runtime-fixture'
    & 'C:/Program Files/7-Zip/7z.exe' a -t7z (Join-Path $archives 'updater.7z') $archiveBundle *> $null
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the updater archive fixture.' }
    & (Join-Path $here 'publish-archives-upload.ps1') -ArchiveDirectory $archives -BaseUrl "$baseUrl/archives/" -LauncherRoot $launcher -ManifestUrl "$baseUrl/manifest.json"
    foreach ($name in @('stiletto-proto.7z','updater.7z')) {
        $download = Join-Path $fixtureRoot 'downloaded-archive.bin'
        Invoke-WebRequest -Uri "$baseUrl/archives/$name" -OutFile $download -UseBasicParsing
        if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath (Join-Path $archives $name) -Algorithm SHA256).Hash) { throw 'Archive upload changed bytes.' }
    }
    Write-Host 'PASS: public staging, native patcher, incremental overwrite, failed-upload manifest protection, and both archive uploads.'
} finally {
    if ($remoteRoot -notmatch '^/srv/downloads/files/stilettoplaytestbuilds/staging/publish-test-[a-f0-9]{32}$') { throw 'Unsafe remote fixture path.' }
    ssh @sshArgs root@192.168.1.74 "test ! -L '$remoteRoot' && rm -rf -- '$remoteRoot'"
    $resolved = [IO.Path]::GetFullPath($fixtureRoot)
    $tempPrefix = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/') + '\'
    if (-not $resolved.StartsWith($tempPrefix,[StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolved) -notmatch '^download-publish-test-[a-f0-9]{32}$') { throw 'Unsafe local fixture path.' }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
