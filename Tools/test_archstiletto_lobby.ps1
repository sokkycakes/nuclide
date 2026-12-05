$ErrorActionPreference = 'Stop'
$gameRoot = Split-Path $PSScriptRoot -Parent
$runRoot = Join-Path $gameRoot ('worldsrc/build/archstiletto/lobby-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $runRoot | Out-Null
$configPath = Join-Path $gameRoot 'base/_archstiletto_lobby_probe.cfg'
@'
cfg_save_auto 0
log_name _arch_lobby_snapshot
log_enable 1
set webcore_menumap ""
set developer 1
set g_parallelPlay 0
set cl_webcore_arena_ui 1
set sv_progs maps/ftew_framework.dat
set sv_csqc_progname maps/ftew_client.dat
lobby_create offline
in 2 lobby_set ruleset ARCHSTILETTO
in 5 lobby_start
in 12 status
in 12 serverinfo
in 12 webcore_arena_snapshot
in 13 screenshot arch_lobby.png
in 15 quit
'@ | Set-Content -LiteralPath $configPath -Encoding ascii
$snapshotLog = Join-Path $gameRoot 'base/_arch_lobby_snapshot.log'
if (Test-Path -LiteralPath $snapshotLog) { Remove-Item -LiteralPath $snapshotLog }
$process = $null
$available = $false
$inGame = $false
try {
    $arguments = @('-basedir', ('"' + $gameRoot + '"'), '+game', 'base', '-window', '-width', '960', '-height', '720', '-nosound', '-nojoy', '-noupdates', '-debugstdout', '+set', 'cfg_save_auto', '0', '+exec', '_archstiletto_lobby_probe.cfg')
    $process = Start-Process -FilePath "$gameRoot/fteqw64.exe" -ArgumentList $arguments -WorkingDirectory $runRoot -WindowStyle Hidden -RedirectStandardOutput "$runRoot/stdout.txt" -RedirectStandardError "$runRoot/stderr.txt" -PassThru
    $deadline = (Get-Date).AddSeconds(35)
    while (!$process.HasExited -and (Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 150
        $process.Refresh()
        try { $state = Get-Content -LiteralPath "$runRoot/lobby_snapshot.json" -Raw | ConvertFrom-Json } catch { continue }
        if ($state.settings.ruleset -eq 'ARCHSTILETTO') {
            if ($state.canStart -and $state.availableMaps -contains 'arch_alley') { $available = $true }
            if ($state.phase -eq 'INGAME' -and $state.map -eq 'arch_alley') { $inGame = $true }
            $state | ConvertTo-Json -Depth 12 | Set-Content "$runRoot/verified.json"
        }
    }
    if (!$process.HasExited) { throw 'Archstiletto lobby probe timed out.' }
    $log = Get-Content -LiteralPath $snapshotLog -Raw
    Copy-Item -LiteralPath $snapshotLog -Destination "$runRoot/engine.log"
    if (!$available -or !$inGame -or $process.ExitCode -ne 0 -or $log -match 'QC Exception|Host_Error|NULL function') {
        throw "Archstiletto lobby handoff failed: available=$available inGame=$inGame exit=$($process.ExitCode). See $runRoot"
    }
    # Validate the real client payload, not merely the lobby/server handoff.
    $arenaLine = ($log -split "`n" | Where-Object { $_ -match '"webcore_arena_snapshot" is ' } | Select-Object -Last 1)
    if (!$arenaLine) { throw "Missing arena snapshot. See $runRoot" }
    try {
        # Console output quotes and escapes the cvar as a JSON string.
        $quoted = [regex]::Match($arenaLine.Trim(), ' is (".*")$').Groups[1].Value
        $arena = ($quoted | ConvertFrom-Json) | ConvertFrom-Json
    } catch { throw "Invalid arena JSON: $arenaLine" }
    if (!$arena.active -or $arena.mode -ne 'archstiletto' -or $arena.phase -ne 'WARMUP' -or
        $arena.heroes.Count -ne 4 -or $null -eq $arena.local -or $null -eq $arena.boss.timeRemaining) {
        throw "Incomplete arena state. See $runRoot"
    }
    $arena | ConvertTo-Json -Depth 12 | Set-Content "$runRoot/arena-verified.json"
    "PASS: Archstiletto lobby handoff and complete WebCore arena state with four hero choices. $runRoot"
} finally {
    if ($process -and !$process.HasExited) { Stop-Process -Id $process.Id }
    Remove-Item -LiteralPath $configPath
}
