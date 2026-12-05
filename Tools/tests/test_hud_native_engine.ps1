param([string]$Exe = 'fteqw64.exe')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$out = Join-Path $root 'worldsrc/build/hud-native'
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item -LiteralPath "$PSScriptRoot/fixtures/hud-native.cfg" -Destination "$root/base/hud-native-smoke.cfg"
$arguments = @('-basedir', ('"'+$root+'"'), '-manifest', ('"'+$root+'/base.fmf"'),
    '-nohome', '-nosound', '-nojoy', '-noupdates', '-debugstdout',
    '+set', 'cfg_save_auto', '0', '+set', 'vid_renderer', 'gl',
    '+set', 'vid_fullscreen', '0', '+set', 'vid_width', '1600', '+set', 'vid_height', '900',
    '+exec', 'hud-native-smoke.cfg')
$process = Start-Process -FilePath (Join-Path $root $Exe) -ArgumentList $arguments -WorkingDirectory $root -WindowStyle Hidden -RedirectStandardOutput "$out/engine-stdout.log" -RedirectStandardError "$out/engine-stderr.log" -PassThru
try {
    if (!$process.WaitForExit(55000)) { throw 'Native HUD smoke timed out.' }
    if ($process.ExitCode -ne 0) { throw "Engine exited with $($process.ExitCode)." }
    Copy-Item -LiteralPath "$root/base/hud-native-smoke.log" -Destination "$out/engine-console.log"
    foreach ($name in @('half-render','full-render','full-console')) {
        Copy-Item -LiteralPath "$root/base/hud-native-$name.png" -Destination $out
    }
    $log = Get-Content -LiteralPath "$out/engine-console.log" -Raw
    if ($log -notmatch 'WebCore surface fte://data/web/hud/[^\r\n]*: 1200x900') {
        throw 'HUD did not request a native 1200x900 texture inside the 1600x900 safe rect.'
    }
    if ($log -match 'WebCore surface fte://data/web/hud/[^\r\n]*: (600x450|960x720)') {
        throw 'HUD resolution followed console/render scaling.'
    }
    Write-Output "PASS native HUD engine smoke: $out"
} finally {
    if (!$process.HasExited) { Stop-Process -Id $process.Id }
    Remove-Item -LiteralPath "$root/base/hud-native-smoke.cfg" -ErrorAction SilentlyContinue
}
