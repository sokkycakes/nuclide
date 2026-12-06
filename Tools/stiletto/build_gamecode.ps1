$ErrorActionPreference = 'Stop'
$taskRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$compiler = Join-Path $taskRoot 'fteqcc.exe'
$stagedClient = Join-Path $taskRoot 'worldsrc/build/gamecode/csprogs.dat'
$stagedServer = Join-Path $taskRoot 'worldsrc/build/gamecode/progs.dat'
$stagedHud = Join-Path $taskRoot 'worldsrc/build/gamecode/hud.dat'
$stagedDemoCamera = Join-Path $taskRoot 'worldsrc/build/gamecode/csaddon.dat'
$stagedRules = @()
& (Join-Path $PSScriptRoot 'compile_map.ps1') -Compiler $compiler -Source (Join-Path $taskRoot 'base/src/client/progs.src') -Output $stagedClient
& (Join-Path $PSScriptRoot 'compile_map.ps1') -Compiler $compiler -Source (Join-Path $taskRoot 'base/src/server/progs.src') -Output $stagedServer
& (Join-Path $PSScriptRoot 'compile_map.ps1') -Compiler $compiler -Source (Join-Path $taskRoot 'base/src/hud/progs.src') -Output $stagedHud
& (Join-Path $PSScriptRoot 'compile_map.ps1') -Compiler $compiler -Source (Join-Path $taskRoot 'src/client/demo_camera.src') -Output $stagedDemoCamera
foreach ($ruleSource in Get-ChildItem -LiteralPath (Join-Path $taskRoot 'base/src/rules') -Filter '*.src' -File) {
    $ruleOutput = Join-Path $taskRoot ('worldsrc/build/gamecode/' + $ruleSource.BaseName + '.dat')
    & (Join-Path $PSScriptRoot 'compile_map.ps1') -Compiler $compiler -Source $ruleSource.FullName -Output $ruleOutput
    $stagedRules += [pscustomobject]@{ Source = $ruleOutput; Destination = ('base/progs/' + $ruleSource.BaseName + '.dat') }
}
function Publish-GameCode([string]$source, [string]$relativeDestination) {
    $destination = Join-Path $taskRoot $relativeDestination
    $temporary = $destination + '.tmp'
    Copy-Item -LiteralPath $source -Destination $temporary -Force
    Move-Item -LiteralPath $temporary -Destination $destination -Force
}
# The saved engine configuration can pair maps/ftew_framework.dat with the
# default csprogs.dat. Publish the framework, client and every shipped rules
# module only after all compiles pass, including the Parallel Play launch aliases.
Publish-GameCode $stagedClient 'base/maps/ftew_client.dat'
Publish-GameCode $stagedServer 'base/maps/ftew_framework.dat'
Publish-GameCode $stagedClient 'base/csprogs.dat'
Publish-GameCode $stagedServer 'base/progs.dat'
Publish-GameCode $stagedHud 'base/hud.dat'
Publish-GameCode $stagedDemoCamera 'base/csaddon.dat'
Publish-GameCode $stagedClient 'base/maps/parallel_client.dat'
Publish-GameCode $stagedServer 'base/maps/parallel_framework.dat'
foreach ($rule in $stagedRules) { Publish-GameCode $rule.Source $rule.Destination }
& (Join-Path $PSScriptRoot 'compile_map.ps1') -Compiler $compiler -Source (Join-Path $taskRoot 'worldsrc/maps/editor_lab.qc') -Output (Join-Path $taskRoot 'base/maps/editor_lab.dat')
