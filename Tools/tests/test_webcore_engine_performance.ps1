param([string]$Exe = 'fteqw64.exe', [switch]$FullUpload)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$out = Join-Path $root 'worldsrc/build/webcore-performance'
$cfg = Join-Path $root 'base/webcore-performance-smoke.cfg'
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item -LiteralPath "$root/Tools/tests/fixtures/webcore-arena.cfg" -Destination "$root/base/webcore-performance-state.cfg"
Remove-Item -LiteralPath "$root/base/webcore-performance-smoke.log" -ErrorAction SilentlyContinue
$commands = @(
 'wait','cfg_save_auto 0','log_enable 1','log_name webcore-performance-smoke',
 'developer 0','cl_maxfps 144','cl_idlefps 0','set webcore_profile 1',
 ('set webcore_full_upload ' + [int]$FullUpload.IsPresent),
 'set webcore_menumap ""','webcore_closemenu',
 'set webcore_arena_hero_ids "hero_collier hero_vagrant hero_archstiletto hero_juliet"',
 'exec webcore-performance-state.cfg',
 'set webcore_menu_url "fte://data/web/ql-menu/index.html?mode=arena"',
 'in 1 menu_webcore',
 'in 5 screenshot webcore-performance-preview.png',
 'in 7 screenshot webcore-performance-preview2.png',
 'in 9 vid_restart',
 'in 13 screenshot webcore-performance-reset.png',
 'in 15 webcore_closemenu',
 'in 17 menu_webcore',
 'in 21 screenshot webcore-performance-reopen.png',
 'in 23 quit'
)
$commands | Set-Content -LiteralPath $cfg -Encoding ascii
$arguments = @('-basedir',('"'+$root+'"'),'-manifest',('"'+$root+'/base.fmf"'),
 '-nohome','-nosound','-nojoy','-noupdates','-debugstdout',
 '+set','cfg_save_auto','0','+set','vid_renderer','gl',
 '+set','vid_fullscreen','0','+set','vid_width','1280','+set','vid_height','720',
 '+exec','webcore-performance-smoke.cfg')
$process = Start-Process -FilePath (Join-Path $root $Exe) -ArgumentList $arguments -WorkingDirectory $root -WindowStyle Hidden -RedirectStandardOutput "$out/engine-stdout.log" -RedirectStandardError "$out/engine-stderr.log" -PassThru
try {
    if (!$process.WaitForExit(55000)) { throw 'WebCore smoke timed out.' }
    foreach ($name in @('preview','preview2','reset','reopen')) {
        Copy-Item -LiteralPath "$root/base/webcore-performance-$name.png" -Destination $out
    }
    Copy-Item -LiteralPath "$root/base/webcore-performance-smoke.log" -Destination "$out/engine-console.log"
    if ($process.ExitCode -ne 0) { throw "Engine failed with exit code $($process.ExitCode)." }
    $stats = @(Get-Content "$out/engine-console.log" | ForEach-Object {
        if ($_ -match 'WebCore profile .*: (\{.*\}) uploads=(\d+)') {
            $v = $Matches[1] | ConvertFrom-Json
            $v | Add-Member uploads ([int]$Matches[2]) -PassThru
        }
    })
    $idle = $false
    for ($i=1; $i -lt $stats.Count; $i++) {
        $a=$stats[$i-1]; $b=$stats[$i]
        if ($a.updates -gt 0 -and $b.updates -gt $a.updates -and
            $a.paints -eq $b.paints -and $a.uploads -eq $b.uploads) { $idle=$true }
    }
    if (!$idle) { throw 'Idle arena continued repainting or uploading.' }
    Write-Output "Engine exit=$($process.ExitCode); screenshots and profiling log: $out"
} finally {
    if (!$process.HasExited) { Stop-Process -Id $process.Id }
    Remove-Item -LiteralPath $cfg,"$root/base/webcore-performance-state.cfg" -ErrorAction SilentlyContinue
}
