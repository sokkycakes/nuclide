$ErrorActionPreference = 'Stop'
$taskRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$buildRoot = Join-Path $taskRoot 'worldsrc/build/parallel'
$backupRoot = Join-Path $buildRoot ('before-publish-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$files = @(
    @('progs.dat', 'base/progs.dat'),
    @('csprogs.dat', 'base/csprogs.dat'),
    @('progs.dat', 'base/maps/ftew_framework.dat'),
    @('csprogs.dat', 'base/maps/ftew_client.dat'),
    @('duel.dat', 'base/progs/duel.dat'),
    @('plugin/fteplug_webcore_x64.dll', 'fteplug_webcore_x64.dll'),
    @((Join-Path $taskRoot 'fteqw-world.exe'), 'fteqw64.exe')
)
$published = @()
try {
    foreach ($pair in $files) {
        $source = if ([IO.Path]::IsPathRooted($pair[0])) { $pair[0] } else { Join-Path $buildRoot $pair[0] }
        if (!(Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing build artifact: $source" }
        $destination = Join-Path $taskRoot $pair[1]
        $backup = Join-Path $backupRoot $pair[1]
        New-Item -ItemType Directory -Force -Path (Split-Path $backup) | Out-Null
        if (Test-Path -LiteralPath $destination) { Copy-Item -LiteralPath $destination -Destination $backup }
        Copy-Item -LiteralPath $source -Destination ($destination + '.parallel-new') -Force
    }
    foreach ($pair in $files) {
        $destination = Join-Path $taskRoot $pair[1]
        Move-Item -LiteralPath ($destination + '.parallel-new') -Destination $destination -Force
        $published += $pair[1]
    }
} catch {
    foreach ($relative in $published) {
        $backup = Join-Path $backupRoot $relative
        if (Test-Path -LiteralPath $backup) { Copy-Item -LiteralPath $backup -Destination (Join-Path $taskRoot $relative) -Force }
    }
    throw
} finally {
    foreach ($pair in $files) {
        $temporary = (Join-Path $taskRoot $pair[1]) + '.parallel-new'
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
    }
}
Write-Output "Published Parallel Play. Previous files: $backupRoot"
