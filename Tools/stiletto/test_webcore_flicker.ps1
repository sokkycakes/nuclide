param([string]$Renderer = 'gl', [string]$Label = 'before', [string]$Exe = 'fteqw64.exe', [switch]$Backdrop, [switch]$Title, [switch]$Probe, [switch]$PackagedSettings)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$env:PATH = 'C:/msys64/mingw64/bin;' + $env:PATH
$run = "webcore-flicker-$Label-$Renderer"
$out = Join-Path $root "worldsrc/build/webcore-flicker/$run"
New-Item -ItemType Directory -Force -Path $out | Out-Null
$fixture = Join-Path $root 'base/data/web/webcore-test/flicker-probe.html'
@'
<!doctype html><html><head><style>
html,body { margin:0; width:100%; height:100%; background:transparent; }
#marker { position:absolute; left:20%; top:20%; width:60%; height:60%; background:#ff00ff; }
</style></head><body><div id="marker"></div><script>
var n=0; setInterval(function(){document.getElementById('marker').style.background=(++n%2)?'#ff00ff':'#00ffff';},50);
</script></body></html>
'@ | Set-Content -LiteralPath $fixture -Encoding ascii
$cfg = Join-Path $root "base/$run.cfg"
$commands = @('set cfg_save_auto 0','log_enable 1',"log_name $run",'set webcore_menumap ""','set webcore_menu_url "fte://data/web/webcore-test/flicker-probe.html"','set developer 0','set cl_maxfps 144','in 1 menu_webcore')
if ($Backdrop) { $commands += 'set webcore_menumap background02' }
if ($Title) { $commands += 'set webcore_menu_url "fte://data/web/title-menu-v2/index.html"' }
if ($Probe) {
    $probeMode = if ($Title) { 2 } else { 1 }
    $commands += @('cl_idlefps 0','cl_maxfps 1000',"in 13 gl_webcore_frame_probe $probeMode")
}
for ($i=0; !$Probe -and $i -lt 48; $i++) {
    $seconds = (15 + $i * .1).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)
    $commands += "in $seconds screenshot $run-$i.png"
}
$commands += 'in 23 quit'
$commands | Set-Content -LiteralPath $cfg -Encoding ascii
$arguments = @('-basedir', ('"'+$root+'"'), '-manifest', ('"'+$root+'/base.fmf"'),'-nohome','-nosound','-nojoy','-noupdates','-debugstdout','+set','cfg_save_auto','0','+set','vid_renderer',$Renderer,'+set','vid_fullscreen','2','+set','vid_width','1920','+set','vid_height','1080','+exec',"$run.cfg")
if ($PackagedSettings) { $arguments += @('+set','vid_srgb','0','+set','vid_hardwaregamma','1','+set','gl_texturemode2d','GL_LINEAR') }
$process = Start-Process -FilePath (Join-Path $root $Exe) -ArgumentList $arguments -WorkingDirectory $root -WindowStyle Hidden -RedirectStandardOutput "$out/stdout.txt" -RedirectStandardError "$out/stderr.txt" -PassThru
try {
    if (!$process.WaitForExit(45000)) { throw 'Probe timed out.' }
    Get-ChildItem -LiteralPath "$root/base" -Filter "$run-*.png" | Move-Item -Destination $out
    if (Test-Path -LiteralPath "$root/base/$run.log") { Copy-Item -LiteralPath "$root/base/$run.log" -Destination "$out/console.log" }
    Write-Output "Probe exit=$($process.ExitCode) captures=$(@(Get-ChildItem $out -Filter '*.png').Count) output=$out"
} finally {
    if (!$process.HasExited) { Stop-Process -Id $process.Id }
    Remove-Item -LiteralPath $cfg
    Remove-Item -LiteralPath $fixture
}


