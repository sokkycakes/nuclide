[CmdletBinding()]
param([string]$BuildDirectory = (Join-Path $PSScriptRoot '../build-release'))
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$buildPath = [IO.Path]::GetFullPath($BuildDirectory)

# Publishing works from a normal PowerShell window as well as a developer shell.
if (-not (Get-Command cl -ErrorAction SilentlyContinue)) {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { throw 'Visual C++ build tools are required to publish the updater.' }
    $vsInstall = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $vsInstall) { throw 'The x64 Visual C++ build tools were not found.' }
    Import-Module (Join-Path $vsInstall 'Common7/Tools/Microsoft.VisualStudio.DevShell.dll')
    Enter-VsDevShell -VsInstallPath $vsInstall -SkipAutomaticLocation -DevCmdArguments '-arch=x64 -host_arch=x64' | Out-Null
}
$configureArgs = @('-S', $projectRoot, '-B', $buildPath, '-DCMAKE_BUILD_TYPE=Release')
if (-not (Test-Path -LiteralPath (Join-Path $buildPath 'CMakeCache.txt')) -and
    (Get-Command ninja -ErrorAction SilentlyContinue)) { $configureArgs += @('-G', 'Ninja') }
& cmake @configureArgs
if ($LASTEXITCODE -ne 0) { throw 'Updater release configuration failed.' }
& cmake --build $buildPath --config Release --target NuclideLauncher
if ($LASTEXITCODE -ne 0) { throw 'Updater release build failed.' }
$binary = Join-Path $buildPath 'Release/NuclideLauncher.exe'
if (-not (Test-Path -LiteralPath $binary)) { $binary = Join-Path $buildPath 'NuclideLauncher.exe' }
if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) { throw 'The updater build did not produce NuclideLauncher.exe.' }
Copy-Item -LiteralPath $binary -Destination (Join-Path $projectRoot 'NuclideLauncher.exe') -Force
Write-Host 'Built the current updater from source.'
