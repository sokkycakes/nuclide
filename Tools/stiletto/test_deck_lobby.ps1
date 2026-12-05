param([string]$Exe = 'fteqw-world.exe', [int]$TimeoutSeconds = 180)
$ErrorActionPreference = 'Stop'
$taskRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$probeRoot = Join-Path $taskRoot ('worldsrc/build/lobby-network/deck-online-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $probeRoot | Out-Null
$probeName = 'deck_online_' + (Get-Date -Format 'HHmmss')
Set-Content -LiteralPath (Join-Path $taskRoot 'worldsrc/build/lobby-network/current-deck-probe.txt') -Value $probeRoot
$arguments = @('-basedir', ('"'+$taskRoot+'"'), '-nohome','-noupdates','-window','-width','320','-height','240','-nosound','-nojoy','-debugstdout','-condebug','+set','log_name',$probeName,'+set','developer','1','+set','net_ice_debug','1','+set','cfg_save_auto','0','+name','Deck_Network_Test','+lobby_create','online')
$process = Start-Process -FilePath (Join-Path $taskRoot $Exe) -ArgumentList $arguments -WorkingDirectory $probeRoot -WindowStyle Hidden -RedirectStandardOutput (Join-Path $probeRoot 'stdout.log') -RedirectStandardError (Join-Path $probeRoot 'stderr.log') -PassThru
$consoleLog = Join-Path $taskRoot ('base/'+$probeName+'.log')
Set-Content -LiteralPath (Join-Path $probeRoot 'console-log-path.txt') -Value $consoleLog
try {
    $deadline = (Get-Date).AddSeconds(45)
    do {
        Start-Sleep -Milliseconds 250
        $state = $null
        if (Test-Path -LiteralPath (Join-Path $probeRoot 'lobby_snapshot.json')) {
            try { $state = Get-Content -LiteralPath (Join-Path $probeRoot 'lobby_snapshot.json') -Raw | ConvertFrom-Json } catch {}
        }
    } until (($state -and $state.phase -eq 'WAITING') -or (Get-Date) -gt $deadline -or $process.HasExited)
    if (-not $state -or $state.phase -ne 'WAITING') { throw 'Diagnostic host failed to register' }
    Write-Output "DECK DIAGNOSTIC ROOM: $($state.roomCode); process $($process.Id); logs $probeRoot"
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    do {
        Start-Sleep -Milliseconds 500
        try { $state = Get-Content -LiteralPath (Join-Path $probeRoot 'lobby_snapshot.json') -Raw | ConvertFrom-Json } catch {}
    } until (@($state.players).Count -gt 1 -or (Get-Date) -gt $deadline -or $process.HasExited)
    Write-Output "Diagnostic end: players=$(@($state.players).Count), phase=$($state.phase)"
    if (@($state.players).Count -gt 1) { Start-Sleep -Seconds 12 }
} finally {
    if (-not $process.HasExited) { Stop-Process -Id $process.Id }
    if (Test-Path -LiteralPath $consoleLog) { Copy-Item -LiteralPath $consoleLog -Destination (Join-Path $probeRoot 'console.log') }
}
