param([switch]$RawMap)
$ErrorActionPreference = 'Stop'
$gameRoot = Split-Path $PSScriptRoot -Parent
$runRoot = Join-Path $gameRoot ('worldsrc/build/lobby-catalog/probe-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $runRoot | Out-Null
$configName = '_lobby_catalog_probe.cfg'
$configPath = Join-Path $gameRoot "base/$configName"
$logName = '_lobby_catalog_' + (Get-Date -Format 'yyyyMMdd-HHmmss')
$logPath = Join-Path $gameRoot "base/$logName.log"
@'
set cfg_save_auto 0
set webcore_menumap ""
set developer 1
set lobby_defaultmap envtest
lobby_create offline
in 2 lobby_set ruleset ARCHSTILETTO
in 4 lobby_set map arch_testbed
in 5 lobby_set map envtest
in 6 lobby_start
in 7 lobby_set ruleset FREEZETAG
in 9 lobby_set map duel_alley

in 12 lobby_set ruleset DUEL
in 13 lobby_ready 1
in 14 lobby_set map arch_nucleus
in 15 lobby_set ruleset DEATHMATCH
in 17 lobby_start
in 25 status
in 27 quit
'@ | Set-Content -LiteralPath $configPath -Encoding ascii
if ($RawMap) { Add-Content -LiteralPath $configPath -Value 'in 12.5 lobby_set map duel_alley.map' }
$seen = @{}
$process = $null
try {
    $arguments = @('-basedir',('"'+$gameRoot+'"'),'+game','base','-window','-width','640','-height','480','-nosound','-nojoy','-noupdates','-debugstdout','+set','cfg_save_auto','0','+set','log_name',$logName,'+set','log_enable','1','+exec',$configName)
    $process = Start-Process -FilePath "$gameRoot/fteqw-world.exe" -ArgumentList $arguments -WorkingDirectory $runRoot -WindowStyle Hidden -RedirectStandardOutput "$runRoot/stdout.txt" -RedirectStandardError "$runRoot/stderr.txt" -PassThru
    $deadline = (Get-Date).AddSeconds(40)
    while (!$process.HasExited -and (Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 100
        $process.Refresh()
        try { $state = Get-Content -LiteralPath "$runRoot/lobby_snapshot.json" -Raw | ConvertFrom-Json } catch { continue }
        if (!$state.active) { continue }
        $rule = $state.settings.ruleset
        $seen[$rule] = $state
        if ($rule -eq 'ARCHSTILETTO') {
            if ($state.map -ne 'arch_nucleus' -or $state.canStart -or $state.availableMaps -contains 'arch_testbed') { throw 'Archstiletto eligibility or missing-rules guard failed.' }
        } elseif ($rule -eq 'FREEZETAG') {
            if ($state.map -ne 'ft_alley' -or !$state.canStart -or $state.availableMaps -notcontains 'ft_alley') { throw 'Freeze Tag catalog or gameplay availability failed.' }
        } elseif ($rule -eq 'DUEL') {
            if ($state.map -notin @('duel_alley','duel_alley.map') -or $state.availableMaps -notcontains 'duel_alley' -or $state.availableMaps -notcontains 'duel_alley.map') { throw 'Duel catalog or cross-mode rejection failed.' }
        } else { throw "Unsupported ruleset accepted: $rule" }
    }
    foreach ($rule in @('DUEL','ARCHSTILETTO','FREEZETAG')) { if (!$seen.ContainsKey($rule)) { throw "Did not observe $rule" } }
    if ($seen['DUEL'].phase -ne 'INGAME') { throw 'Duel did not complete the gameplay handoff.' }
    if ($RawMap -and $seen['DUEL'].map -ne 'duel_alley.map') { throw 'Raw map selection was lost during handoff.' }
    $expectedMap = if ($RawMap) { 'duel_alley.map' } else { 'duel_alley.ftew' }
    $runtimeOutput = Get-Content -LiteralPath $logPath -Raw
    if ([string]::IsNullOrWhiteSpace($runtimeOutput) -or $runtimeOutput -notmatch ('current map\s*:\s*' + [regex]::Escape($expectedMap) + '(?:\s|$)')) { throw "Gameplay did not load $expectedMap." }
    $seen | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath "$runRoot/verified.json"
    "PASS: installed map discovery, dev-map exclusion, incompatible-map rejection, all three rulesets, missing Archstiletto rules block starts; Freeze Tag content is available, Duel handoff. $runRoot"
} finally {
    if ($process -and !$process.HasExited) { Stop-Process -Id $process.Id }
    if (Test-Path -LiteralPath $logPath) { Move-Item -LiteralPath $logPath -Destination "$runRoot/engine.log" }
    Remove-Item -LiteralPath $configPath
}
