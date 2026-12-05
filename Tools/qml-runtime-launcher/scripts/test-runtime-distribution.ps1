$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'sync-playtest-drop.ps1')
$testRoot = [IO.Path]::GetFullPath((Join-Path $env:TEMP ('stiletto-runtime-' + [guid]::NewGuid().ToString('n'))))
$sourceRoot = Join-Path $testRoot 'source'
$testDrop = Join-Path $testRoot 'drop'
$launcher = Join-Path $testRoot 'launcher'
$stage = Join-Path $testRoot 'stage'
function Write-Fixture([string]$Root, [string]$Path, [string]$Contents = 'fixture') {
    $destination = Join-Path $Root $Path
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
    [IO.File]::WriteAllText($destination, $Contents)
}
$required = @('fteqw64.exe', 'base.fmf', 'libjpeg.dll', 'libgcc_s_seh-1.dll',
    'libwinpthread-1.dll', 'base/progs.dat', 'base/default.cfg', 'base/default_video.cfg',
    'base/default_controls.cfg', 'base/music/mgpo_warmuploop.ogg',
    'base/play-duel-vs-bot.cfg', 'base/play-arch-vs-bots.cfg',
    'base/models/player/damus.iqm', 'base/models/vfx/paige_plot_armor.iqm',
    'base/particles/weapon_juliet.cfg', 'base/textures/vfx_zoo/glow.png',
    'base/sound/weapons/julietcharge_fire.ogg', 'base/glsl/rtlight.glsl',
    'base/glsl/defaultskin.glsl', 'base/glsl/challenger_grade.h',
    'base/progs/g_nail.mdl', 'base/progs/duel.dat', 'base/maps/duel_alley.ftew',
    'base/maps/arch_alley.ftew', 'base/maps/ft_alley.ftew', 'base/maps/lqdm1.bsp',
    'base/maps/duel_terraces_counter.ftew',
    'base/maps/lqdm1.dat',
    'base/maps/b_explob.bsp')
$excluded = @('identity.pfx', 'base/config.cfg', 'base/fte.cfg', 'base/data/players/Default/key',
    'base/maps/ai.bsp', 'base/maps/dev.bsp', 'base/maps/duel_alley.bsp', 'base/maps/ft_alley.bsp',
    'base/maps/duel_alley.map', 'base/maps/duel_alley.lno', 'base/maps/editor_lab.dat',
    'base/maps/editor_lab.ftew', 'base/progs/parallel_probe.dat',
    'base/particles/_stiletto_preview.cfg', 'base/textures/source.xcf',
    'base/models/source.blend', 'base/data/web/logs/debug.txt', 'base/decls/source.qc',
    'base/decls/source.h')
try {
    foreach ($path in $required + $excluded) { Write-Fixture $sourceRoot $path }
    Write-Fixture $sourceRoot 'base/glsl/defaultskin.glsl' ('#include "sys/defs.h"' + "`n" + '#include "glsl/challenger_grade.h"')
    foreach ($path in @('NuclideLauncher.exe', 'app/main.qml', 'app/MainForm.ui.qml', 'app/config.json')) {
        Write-Fixture $launcher $path
    }
    Copy-PlaytestAllowlist -RepoRoot $sourceRoot -DropRoot $testDrop
    foreach ($path in $required + @('stiletto.exe')) {
        if (-not (Test-Path -LiteralPath (Join-Path $testDrop $path))) { throw "Missing runtime dependency: $path" }
    }
    foreach ($path in $excluded) {
        if (Test-Path -LiteralPath (Join-Path $testDrop $path)) { throw "Unexpected development/private file: $path" }
    }
    & (Join-Path $PSScriptRoot 'publish-staging.ps1') -SkipSync -DropRoot $testDrop -LauncherRoot $launcher -OutputDirectory $stage -Version 'test.1' | Out-Null
    $baseline = Join-Path $testRoot 'baseline.json'
    Copy-Item -LiteralPath (Join-Path $stage 'manifest.json') -Destination $baseline
    Write-Fixture $testDrop 'base/particles/weapon_juliet.cfg' 'changed particle'
    & (Join-Path $PSScriptRoot 'publish-staging.ps1') -SkipSync -DropRoot $testDrop -LauncherRoot $launcher -OutputDirectory $stage -Version 'test.2' -PreviousManifest $baseline | Out-Null
    $manifest = Get-Content -LiteralPath (Join-Path $stage 'manifest.json') -Raw | ConvertFrom-Json
    foreach ($path in $required + @('stiletto.exe', 'launcher/NuclideLauncher.exe')) {
        if ($path -notin $manifest.files.path) { throw "Incremental manifest lost catch-up file: $path" }
    }
    if (Test-Path -LiteralPath (Join-Path $stage 'base/music/mgpo_warmuploop.ogg')) { throw 'Unchanged payload should not be re-uploaded' }
    if (-not (Test-Path -LiteralPath (Join-Path $stage 'base/particles/weapon_juliet.cfg'))) { throw 'Changed particle was not staged' }
    # A third publish based on the previous incremental manifest still knows all hashes.
    $second = Join-Path $testRoot 'second.json'
    Copy-Item -LiteralPath (Join-Path $stage 'manifest.json') -Destination $second
    Write-Fixture $testDrop 'base/sound/weapons/julietcharge_fire.ogg' 'changed sound'
    & (Join-Path $PSScriptRoot 'publish-staging.ps1') -SkipSync -DropRoot $testDrop -LauncherRoot $launcher -OutputDirectory $stage -Version 'test.3' -PreviousManifest $second | Out-Null
    $third = Get-Content -LiteralPath (Join-Path $stage 'manifest.json') -Raw | ConvertFrom-Json
    if ($third.files.Count -ne $manifest.files.Count) { throw 'Third manifest is incomplete' }
    if (Test-Path -LiteralPath (Join-Path $stage 'base/particles/weapon_juliet.cfg')) { throw 'Previous incremental hashes were lost' }
    $thirdPath = Join-Path $testRoot 'third.json'
    Copy-Item -LiteralPath (Join-Path $stage 'manifest.json') -Destination $thirdPath
    Remove-Item -LiteralPath (Join-Path $testDrop 'base/maps/lqdm1.bsp')
    & (Join-Path $PSScriptRoot 'publish-staging.ps1') -SkipSync -DropRoot $testDrop -LauncherRoot $launcher -OutputDirectory $stage -Version 'test.4' -PreviousManifest $thirdPath | Out-Null
    $fourth = Get-Content -LiteralPath (Join-Path $stage 'manifest.json') -Raw | ConvertFrom-Json
    if ($fourth.version -ne 'test.4' -or 'base/maps/lqdm1.bsp' -in $fourth.files.path) { throw 'Removal-only inventory update was ignored' }
    Remove-Item -LiteralPath (Join-Path $testDrop 'base/glsl/challenger_grade.h')
    $missingIncludeRejected = $false
    try {
        & (Join-Path $PSScriptRoot 'publish-staging.ps1') -SkipSync -DropRoot $testDrop -LauncherRoot $launcher -OutputDirectory $stage -Version 'test.broken' | Out-Null
    } catch {
        if ($_ -notmatch 'Missing runtime shader include') { throw }
        $missingIncludeRejected = $true
    }
    if (-not $missingIncludeRejected) { throw 'A broken model shader was allowed to publish' }
    $afterRejected = Get-Content -LiteralPath (Join-Path $stage 'manifest.json') -Raw | ConvertFrom-Json
    if ($afterRejected.version -ne 'test.4') { throw 'Rejected publish replaced the valid manifest' }
    Write-Host 'PASS: gameplay coverage, shader headers and missing-include rejection, curated maps, exclusions, and skipped-release catch-up manifests.'
} finally {
    $temporaryRoot = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')
    $resolvedTestRoot = [IO.Path]::GetFullPath($testRoot)
    if (-not $resolvedTestRoot.StartsWith($temporaryRoot + '\stiletto-runtime-', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unexpected test cleanup path'
    }
    if (Test-Path -LiteralPath $resolvedTestRoot) { Remove-Item -LiteralPath $resolvedTestRoot -Recurse -Force }
}
