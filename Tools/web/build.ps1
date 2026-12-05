<#
.SYNOPSIS
Build Stiletto's custom FTE engine and gamecode, then export a browser runtime.
.EXAMPLE
./Tools/web/build.ps1 -InstallSdk
.EXAMPLE
./Tools/web/build.ps1 -SkipEngine -IncludeMusic
#>
[CmdletBinding()]
param(
    [string]$EngineSource,
    [string]$SdkRoot,
    [string]$Bash = 'C:\msys64\usr\bin\bash.exe',
    [string]$Python = 'python',
    [string]$OutputDirectory,
    [string[]]$Maps = @('duel_terraces_counter.ftew', 'duel_alley.ftew', 'arch_alley.ftew'),
    [int]$Jobs = 8,
    [switch]$InstallSdk,
    [switch]$SkipEngine,
    [switch]$SkipGamecode,
    [switch]$IncludeMusic
)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$version = '3.1.64'
if (!$EngineSource) { $EngineSource = Join-Path (Split-Path $root) 'workspace/fteqw/_worktrees/webcore-cpu-renderer' }
if (!$SdkRoot) { $SdkRoot = Join-Path $root "build/web/emsdk-$version" }
if (!$OutputDirectory) { $OutputDirectory = Join-Path $root 'dist/web' }
Push-Location $root
try {
    New-Item -ItemType Directory -Force build/web | Out-Null
    if (!$SkipEngine) {
        if (!(Test-Path "$SdkRoot/upstream/emscripten/emcc.py")) {
            if (!$InstallSdk) { throw 'Emscripten is missing. Run with -InstallSdk once, or provide -SdkRoot.' }
            if (!(Test-Path "$SdkRoot/emsdk.bat")) {
                $archive = Join-Path $root 'build/web/emsdk.zip'
                Invoke-WebRequest "https://github.com/emscripten-core/emsdk/archive/refs/tags/$version.zip" -OutFile $archive
                Expand-Archive -LiteralPath $archive -DestinationPath (Split-Path $SdkRoot) -Force
                if (!(Test-Path "$SdkRoot/emsdk.bat")) { throw "Extracted SDK is emsdk-$version; use that name for SdkRoot." }
            }
            & "$SdkRoot/emsdk.bat" install $version *> build/web/sdk-install.log
            if ($LASTEXITCODE) { throw 'SDK installation failed. See build/web/sdk-install.log.' }
        }
        if (!(Test-Path $Bash)) { throw 'MSYS2 bash/make are required. Provide -Bash with the installed bash.exe path.' }
        & "$SdkRoot/emsdk.bat" activate $version *> build/web/sdk-activate.log
        if ($LASTEXITCODE) { throw 'SDK activation failed. See build/web/sdk-activate.log.' }
        & $Python "$PSScriptRoot/prepare_engine.py" --source $EngineSource
        if ($LASTEXITCODE) { throw 'Could not stage the custom FTE source.' }
        $savedSdk, $savedJobs = $env:EMSDK, $env:WEB_JOBS
        try {
            $env:EMSDK = [IO.Path]::GetFullPath($SdkRoot)
            $env:WEB_JOBS = [string][Math]::Max(1, $Jobs)
            Write-Host 'Building FTE WebAssembly (log: build/web/engine-build.log)…'
            & $Bash -c 'export PATH=/usr/bin:$PATH; cd build/web/fte/engine && /usr/bin/bash ../../../../Tools/web/build-engine.sh' *> build/web/engine-build.log
            if ($LASTEXITCODE) {
                Get-Content build/web/engine-build.log -Tail 30
                throw 'FTE browser build failed.'
            }
        } finally { $env:EMSDK = $savedSdk; $env:WEB_JOBS = $savedJobs }
    }
    if (!$SkipGamecode) {
        $compiler = Join-Path $root 'fteqcc.exe'
        foreach ($module in @('client', 'server', 'hud')) {
            $name = @{client='csprogs'; server='progs'; hud='hud'}[$module]
            & "$PSScriptRoot/../stiletto/compile_map.ps1" -Compiler $compiler -Source "base/src/$module/progs.src" -Output "build/web/gamecode/$name.dat" *> "build/web/$module-build.log"
        }
        foreach ($source in Get-ChildItem base/src/rules -Filter '*.src') {
            & "$PSScriptRoot/../stiletto/compile_map.ps1" -Compiler $compiler -Source $source.FullName -Output "build/web/gamecode/progs/$($source.BaseName).dat" *> "build/web/$($source.BaseName)-build.log"
        }
    }
    $packageArgs = @("$PSScriptRoot/package.py", '--output', $OutputDirectory, '--maps') + $Maps
    if ($IncludeMusic) { $packageArgs += '--music' }
    & $Python @packageArgs
    if ($LASTEXITCODE) { throw 'Browser packaging failed.' }
    Write-Host "Ready: $OutputDirectory"
    Write-Host 'Preview: ./Tools/web/serve.ps1'
} finally { Pop-Location }
