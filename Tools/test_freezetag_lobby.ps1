$ErrorActionPreference = 'Stop'
$gameRoot = Split-Path $PSScriptRoot -Parent
$runRoot = Join-Path $gameRoot ('worldsrc/build/freezetag/lobby-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force $runRoot | Out-Null
$configPath = Join-Path $gameRoot 'base/_freezetag_lobby_probe.cfg'
@'
cfg_save_auto 0
set webcore_menumap ""
set developer 1
set g_parallelPlay 0
set cl_webcore_arena_ui 1
set sv_progs maps/ftew_framework.dat
set sv_csqc_progname maps/ftew_client.dat
lobby_create offline
in 2 lobby_set ruleset FREEZETAG
in 5 lobby_start
in 12 status
in 12 serverinfo
in 13 screenshot ft_lobby.png
in 15 quit
'@ | Set-Content -LiteralPath $configPath -Encoding ascii
$process = $null
$available = $false
$inGame = $false
try {
    $arguments = @('-basedir', ('"' + $gameRoot + '"'), '+game', 'base', '-window', '-width', '960', '-height', '720', '-nosound', '-nojoy', '-noupdates', '-debugstdout', '+set', 'cfg_save_auto', '0', '+exec', '_freezetag_lobby_probe.cfg')
    $process = Start-Process -FilePath "$gameRoot/fteqw64.exe" -ArgumentList $arguments -WorkingDirectory $runRoot -WindowStyle Hidden -RedirectStandardOutput "$runRoot/stdout.txt" -RedirectStandardError "$runRoot/stderr.txt" -PassThru
    $deadline = (Get-Date).AddSeconds(35)
    while (!$process.HasExited -and (Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 150
        $process.Refresh()
        try { $state = Get-Content -LiteralPath "$runRoot/lobby_snapshot.json" -Raw | ConvertFrom-Json } catch { continue }
        if ($state.settings.ruleset -eq 'FREEZETAG') {
            if ($state.canStart -and $state.availableMaps -contains 'ft_alley') { $available = $true }
            if ($state.phase -eq 'INGAME' -and $state.map -eq 'ft_alley') { $inGame = $true }
            $state | ConvertTo-Json -Depth 12 | Set-Content "$runRoot/verified.json"
        }
    }
    if (!$process.HasExited) { throw 'Freeze Tag lobby probe timed out.' }
    $log = Get-Content "$runRoot/stdout.txt" -Raw
    if (!$available -or !$inGame -or $process.ExitCode -ne 0 -or $log -match 'QC Exception|Host_Error|NULL function') {
        throw "Freeze Tag lobby handoff failed: available=$available inGame=$inGame exit=$($process.ExitCode). See $runRoot"
    }
    "PASS: Freeze Tag is available in the lobby and starts ft_alley. $runRoot"
} finally {
    if ($process -and !$process.HasExited) { Stop-Process -Id $process.Id }
    Remove-Item -LiteralPath $configPath
}
