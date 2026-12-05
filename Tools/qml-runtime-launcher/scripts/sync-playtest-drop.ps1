param(
    [string]$RepoRoot,
    [string]$DropRoot
)

$ErrorActionPreference = "Stop"

$script:PlaytestExcludeLeafs = @(
    "identity.pfx",
    "conhistory.txt",
    "installed.lst",
    "lobby_snapshot.json",
    "fte.cfg",
    "config.cfg",
    "q3config.cfg",
    "parallel_probe.dat",
    "freezetag_probe.dat",
    "parallel_stagger.dat"
)

$script:PlaytestRootFiles = @(
    "fteqw64.exe",
    "base.fmf",
    "fteplug_webcore_x64.dll",
    "ftewebcore.dll",
    "fteplug_cef_x64.dll",
    "brotlicommon.dll",
    "brotlidec.dll",
    "bz2.dll",
    "cairo-2.dll",
    "d3dcompiler_47.dll",
    "dxcompiler.dll",
    "dxil.dll",
    "fontconfig-1.dll",
    "freetype.dll",
    "libexpat.dll",
    "libjpeg.dll",
    "libgcc_s_seh-1.dll",
    "libwinpthread-1.dll",
    "libogg-0.dll",
    "libpng16.dll",
    "libvorbis-0.dll",
    "pixman-1-0.dll",
    "vk_swiftshader.dll",
    "vorbisfile.dll",
    "vulkan-1.dll",
    "z.dll"
)

$script:PlaytestBaseFiles = @(
    "progs.dat",
    "default.cfg",
    "csprogs.dat",
    "menu.dat",
    "hud.dat",
    "autoexec.cfg",
    "play-duel-vs-bot.cfg",
    "play-arch-vs-bots.cfg",
    "quake.rc",
    "liblist.gam",
    "motd.txt",
    "mapcycle.txt",
    "icon.tga",
    "readme.txt"
)

# base\logos is deliberately absent: it holds players' own spray images, so the
# updater and archives leave that folder alone.
$script:PlaytestRecursiveDirs = @(
    "base\decls",
    "base\data\web",
    "base\cfg",
    "base\env",
    "base\fonts",
    "base\gfx",
    "base\glsl",
    "base\id1",
    "base\lights",
    "base\models",
    "base\music",
    "base\overviews",
    "base\particles",
    "base\progs",
    "base\resource",
    "base\scripts",
    "base\sound",
    "base\sprites",
    "base\textures",
    "base\ui",
    "base\video",
    "base\web"
)

# Gameplay levels, title backdrop, and BSP pickup models. Development/test
# maps are intentionally absent. Add a shipped level here with its sidecars.
# A listed name ships as .ftew when that file exists; its .bsp is then omitted.
$script:PlaytestMapNames = @(
    "aerowalk", "arch_alley", "arch_nucleus", "background02", "duel_alley", "duel_terraces_counter", "ft_alley", "lean",
    "mge_training_v8_beta4b", "the_climb", "start",
    "e0m1", "e0m2", "e0m3", "e0m4", "e0m5", "e0m6", "e0m7", "e0m8",
    "lqdm1", "lqdm3", "lqdm4", "lqdm6", "lqdm7", "lqdm8", "lqdm9", "lqdm10",
    "b_batt0", "b_batt1", "b_bh10", "b_bh100", "b_bh25", "b_exbox2", "b_explob",
    "b_nail0", "b_nail1", "b_rock0", "b_rock1", "b_shell0", "b_shell1"
)

function Test-PlaytestExcludedLeaf {
    param([string]$LeafName)
    return $script:PlaytestExcludeLeafs -contains $LeafName
}

function Test-PlaytestRecursiveSkip {
    param(
        [string]$RelativePath,
        [string]$LeafName
    )
    $extension = [IO.Path]::GetExtension($LeafName).ToLowerInvariant()
    # Shader headers are loaded by the renderer at runtime, unlike QC headers.
    if ($extension -eq '.h' -and $RelativePath -notmatch '^base[\\/]glsl[\\/]') { return $true }
    if ($extension -in @('.qc', '.src', '.lno', '.map', '.bak', '.tmp', '.partial',
        '.old', '.log', '.ztmp', '.xcf', '.psd', '.blend', '.smd', '.import', '.tres',
        '.ts', '.md', '.ps1', '.py', '.bat', '.cmd', '.7z', '.zip', '.pfx')) {
        return $true
    }
    if ($LeafName.EndsWith('~') -or $LeafName -like '_stiletto_preview*') { return $true }
    if ($RelativePath -match '^base[\\/]data[\\/]players([\\/]|$)') { return $true }
    return $RelativePath -match '(^|[\\/])(logs|autosave|autosaves|mapsrc|modelsrc|src|saves|csprogsvers|node_modules|\.git|stiletto_particle_preview)([\\/]|$)'
}

function Get-PlaytestRuntimeFiles {
    param([Parameter(Mandatory = $true)][string]$Root)
    $contentRoot = [IO.Path]::GetFullPath($Root).TrimEnd('\', '/')
    $paths = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $script:PlaytestRootFiles) { [void]$paths.Add($name) }
    foreach ($name in $script:PlaytestBaseFiles) { [void]$paths.Add("base/$name") }
    [void]$paths.Add('resources/icudt67l.dat')
    Get-ChildItem -Path (Join-Path $contentRoot 'base/default_*.cfg') -File -ErrorAction SilentlyContinue |
        ForEach-Object { [void]$paths.Add('base/' + $_.Name) }
    foreach ($directory in $script:PlaytestRecursiveDirs) {
        $sourceDirectory = Join-Path $contentRoot $directory
        if (-not (Test-Path -LiteralPath $sourceDirectory -PathType Container)) { continue }
        foreach ($file in Get-ChildItem -LiteralPath $sourceDirectory -File -Recurse) {
            $relative = $file.FullName.Substring($contentRoot.Length).TrimStart('\', '/') -replace '\\', '/'
            if (Test-PlaytestExcludedLeaf $file.Name) { continue }
            if (Test-PlaytestRecursiveSkip $relative $file.Name) { continue }
            [void]$paths.Add($relative)
        }
    }
    $mapRoot = Join-Path $contentRoot 'base/maps'
    if (Test-Path -LiteralPath $mapRoot -PathType Container) {
        $mapFiles = @(Get-ChildItem -LiteralPath $mapRoot -File)
        $ftewNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($file in $mapFiles) {
            if ($file.Extension -ne '.ftew') { continue }
            $mapName = $file.Name.Split('.')[0]
            if ($mapName -in $script:PlaytestMapNames) { [void]$ftewNames.Add($mapName) }
        }
        foreach ($file in $mapFiles) {
            $mapName = $file.Name.Split('.')[0]
            if ($mapName -notin $script:PlaytestMapNames) { continue }
            $extension = $file.Extension.ToLowerInvariant()
            if ($ftewNames.Contains($mapName) -and $extension -in @('.bsp', '.lit', '.lux')) { continue }
            if ($extension -notin @('.bsp', '.ftew', '.dat', '.lit', '.lux', '.ent', '.add', '.way', '.nav', '.cfg', '.txt')) { continue }
            [void]$paths.Add('base/maps/' + $file.Name)
        }
    }
    # Engine-provided sys/ and cvar/ includes are virtual files. Every other
    # shader include must exist in the shipped inventory, including headers.
    foreach ($relative in $paths) {
        if ($relative -notmatch '^base/glsl/' -or [IO.Path]::GetExtension($relative) -notin @('.glsl', '.h')) { continue }
        $shaderSource = Join-Path $contentRoot $relative
        if (-not (Test-Path -LiteralPath $shaderSource -PathType Leaf)) { continue }
        $includes = [regex]::Matches([IO.File]::ReadAllText($shaderSource), '(?m)^\s*#include\s+"([^"]+)"')
        foreach ($include in $includes) {
            $includePath = $include.Groups[1].Value.Replace('\', '/')
            if ($includePath -match '^(sys|cvar)/') { continue }
            $dependency = 'base/' + $includePath
            if (-not $paths.Contains($dependency) -or -not (Test-Path -LiteralPath (Join-Path $contentRoot $dependency) -PathType Leaf)) {
                throw "Missing runtime shader include: $relative requires $dependency"
            }
        }
    }
    foreach ($relative in $paths | Sort-Object) {
        $source = Join-Path $contentRoot $relative
        if (Test-Path -LiteralPath $source -PathType Leaf) {
            [pscustomobject]@{ source = $source; path = $relative }
        }
    }
    # Both launch names must receive engine updates, including through the updater.
    $engine = Join-Path $contentRoot 'fteqw64.exe'
    if (Test-Path -LiteralPath $engine -PathType Leaf) {
        [pscustomobject]@{ source = $engine; path = 'stiletto.exe' }
    }
}

function Copy-PlaytestAllowlistFile {
    param(
        [string]$SourcePath,
        [string]$DestPath
    )
    $leaf = [System.IO.Path]::GetFileName($SourcePath)
    if (Test-PlaytestExcludedLeaf -LeafName $leaf) {
        return
    }
    $destDir = Split-Path -Parent $DestPath
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    }
    Copy-Item -Force -LiteralPath $SourcePath -Destination $DestPath
}

function Copy-PlaytestAllowlist {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepoRoot,

        [Parameter(Mandatory = $true)]
        [string]$DropRoot
    )

    $RepoRoot = [System.IO.Path]::GetFullPath($RepoRoot)
    $DropRoot = [System.IO.Path]::GetFullPath($DropRoot)

    if (-not (Test-Path (Join-Path $RepoRoot "fteqw64.exe"))) {
        throw "missing fteqw64.exe"
    }
    if (-not (Test-Path (Join-Path $RepoRoot "base\progs.dat"))) {
        throw "missing base/progs.dat"
    }
    if ((Test-Path (Join-Path $RepoRoot "vorbisfile.dll") -PathType Leaf) -or
        (Test-Path (Join-Path $RepoRoot "base\music\menu_boot.ogg") -PathType Leaf)) {
        foreach ($dependency in @("vorbisfile.dll", "libogg-0.dll", "libvorbis-0.dll")) {
            if (-not (Test-Path (Join-Path $RepoRoot $dependency) -PathType Leaf)) {
                throw "Ogg audio requires $dependency beside the game executable"
            }
        }
    }

    if (-not (Test-Path $DropRoot)) {
        New-Item -ItemType Directory -Force -Path $DropRoot | Out-Null
    }

    foreach ($entry in Get-PlaytestRuntimeFiles -Root $RepoRoot) {
        Copy-PlaytestAllowlistFile -SourcePath $entry.source -DestPath (Join-Path $DropRoot $entry.path)
    }

    $icuDest = Join-Path $DropRoot "resources\icudt67l.dat"
    $icuSources = @(
        (Join-Path $RepoRoot "Resources\icudt67l.dat"),
        (Join-Path $RepoRoot "resources\icudt67l.dat")
    )
    foreach ($icuSrc in $icuSources) {
        if (Test-Path $icuSrc -PathType Leaf) {
            $icuParent = Split-Path -Parent $icuDest
            if (-not (Test-Path $icuParent)) {
                New-Item -ItemType Directory -Force -Path $icuParent | Out-Null
            }
            Copy-Item -Force -LiteralPath $icuSrc -Destination $icuDest
            break
        }
    }

    $webcore = (Test-Path (Join-Path $RepoRoot "fteplug_webcore_x64.dll")) -or
              (Test-Path (Join-Path $RepoRoot "ftewebcore.dll")) -or
              (Test-Path (Join-Path $DropRoot "fteplug_webcore_x64.dll")) -or
              (Test-Path (Join-Path $DropRoot "ftewebcore.dll"))
    if ($webcore -and -not (Test-Path (Join-Path $DropRoot "resources\icudt67l.dat"))) {
        throw "WebCore is present but resources/icudt67l.dat was not found..."
    }

    $engineSrc = Join-Path $RepoRoot "fteqw64.exe"
    Copy-Item -Force -LiteralPath $engineSrc -Destination (Join-Path $DropRoot "stiletto.exe")
}

if ($MyInvocation.InvocationName -ne '.') {
  if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
  } else {
    $RepoRoot = [System.IO.Path]::GetFullPath($RepoRoot)
  }

  if ([string]::IsNullOrWhiteSpace($DropRoot)) {
    $DropRoot = Join-Path (Split-Path $RepoRoot -Parent) "stiletto-proto"
  } else {
    $DropRoot = [System.IO.Path]::GetFullPath($DropRoot)
  }

  Copy-PlaytestAllowlist -RepoRoot $RepoRoot -DropRoot $DropRoot
}
