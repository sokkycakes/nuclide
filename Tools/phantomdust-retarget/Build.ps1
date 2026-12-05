param(
    [string]$PhantomDust = 'C:\Users\sokky\Documents\code\ghidra projects\phantomdust',
    [string]$Blender = 'D:\Documents\Art\Blender\stable\blender-5.1.2-stable.ec6e62d40fa9\blender.exe',
    [string]$SourceIqm
)
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$output = Join-Path $root 'worldsrc/build/phantomdust-juliet'
New-Item -ItemType Directory -Force $output | Out-Null
$native = Join-Path $PhantomDust 'native'
$compiler = (Get-ChildItem -Path "$env:LOCALAPPDATA/Microsoft/WinGet/Packages/MartinStorsjo.LLVM-MinGW.UCRT_*/llvm-mingw-*/bin/i686-w64-mingw32-clang++.exe" | Select-Object -First 1).FullName
if (!$compiler) { throw 'The existing LLVM-MinGW x86 compiler was not found.' }
& $compiler -std=c++17 -static -I "$native/include" "$PSScriptRoot/export_motion.cpp" "$native/build-x86/libpd_recovered.a" "$native/build-x86/_deps/sdl3-build/libSDL3.a" -lm -lkernel32 -luser32 -lgdi32 -lwinmm -limm32 -lole32 -loleaut32 -lversion -luuid -ladvapi32 -lsetupapi -lshell32 -ldinput8 -lcomdlg32 -o "$output/export_motion.exe"
if ($LASTEXITCODE) { throw 'Exporter build failed.' }
& "$output/export_motion.exe" "$PhantomDust/disc" "$output/source.json"
if ($LASTEXITCODE) { throw 'Source extraction failed.' }
$extra = @()
if ($SourceIqm) { $extra = @('--','--source-iqm',$SourceIqm) }
& $Blender --background --factory-startup --python-exit-code 1 --python "$PSScriptRoot/retarget.py" @extra
if ($LASTEXITCODE) { throw 'Retarget failed.' }
& $Blender --background --factory-startup --python-exit-code 1 --python "$PSScriptRoot/validate_scene.py"
if ($LASTEXITCODE) { throw 'Editable scene validation failed.' }
Write-Host "Validated candidate and editable scene: $output"
