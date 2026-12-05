param([int]$Port = 8080, [string]$Directory, [switch]$Lan)
$ErrorActionPreference = 'Stop'
if (!$Directory) { $Directory = Join-Path $PSScriptRoot '../../dist/web' }
if (!(Test-Path (Join-Path $Directory 'index.html'))) { throw 'Run Tools/web/build.ps1 first.' }
Write-Host "Stiletto Web: http://localhost:$Port/ (Ctrl+C to stop)"
$bindAddress = '127.0.0.1'
if ($Lan) {
    $bindAddress = '0.0.0.0'
    Write-Host "LAN access enabled: open http://<this-PC's-LAN-IP>:$Port/ on a device on the same network."
}
python -m http.server $Port --bind $bindAddress --directory $Directory
