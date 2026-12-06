# Shared by full packaging and both publishing entry points.
function Get-UpdaterPayloadFiles {
    param([string]$LauncherRoot, [string]$ManifestUrl)
    $root = [IO.Path]::GetFullPath($LauncherRoot)
    $config = Get-Content -LiteralPath (Join-Path $root 'app/config.json') -Raw | ConvertFrom-Json
    if ($ManifestUrl -and $config.manifestURL -ne $ManifestUrl) {
        throw "Updater config points to '$($config.manifestURL)'; this deployment requires '$ManifestUrl'."
    }
    foreach ($path in @('NuclideLauncher.exe', 'app/main.qml', 'app/MainForm.ui.qml', 'app/config.json')) {
        $source = (Get-Item -LiteralPath (Join-Path $root $path) -ErrorAction Stop).FullName
        [pscustomobject]@{ source = $source; path = "launcher/$path" }
    }
}

function Copy-CurrentUpdaterApp {
    param([string]$LauncherRoot, [string]$Destination)
    $appRoot = Join-Path $LauncherRoot 'app'
    [void][IO.Directory]::CreateDirectory($Destination)
    # Fonts and Qt dependencies come from the existing distribution. The source
    # font folder has restrictive permissions on this publishing workstation.
    foreach ($entry in Get-ChildItem -LiteralPath $appRoot) {
        if ($entry.Name -eq 'fonts') { continue }
        Copy-Item -LiteralPath $entry.FullName -Destination $Destination -Recurse -Force
    }
}

function Update-UpdaterArchive {
    param(
        [string]$ArchivePath,
        [string]$LauncherRoot,
        [string]$ManifestUrl,
        [string]$SevenZip = 'C:/Program Files/7-Zip/7z.exe'
    )
    $archive = (Resolve-Path -LiteralPath $ArchivePath).Path
    $payloads = @(Get-UpdaterPayloadFiles -LauncherRoot $LauncherRoot -ManifestUrl $ManifestUrl)
    $work = Join-Path ([IO.Path]::GetDirectoryName($archive)) ('.updater-package-' + [guid]::NewGuid().ToString('n'))
    [void][IO.Directory]::CreateDirectory($work)
    try {
        $candidate = Join-Path $work 'updater.7z'
        Copy-Item -LiteralPath $archive -Destination $candidate
        $listing = & $SevenZip l -slt $candidate
        if ($LASTEXITCODE -ne 0 -or $listing -notcontains 'Path = actual final dist\runtime\qml.exe') {
            throw 'updater.7z must contain the actual final dist bundle with its Qt runtime.'
        }
        $bundle = Join-Path $work 'actual final dist'
        [void][IO.Directory]::CreateDirectory($bundle)
        Copy-Item -LiteralPath (Join-Path $LauncherRoot 'NuclideLauncher.exe') -Destination $bundle
        Copy-CurrentUpdaterApp -LauncherRoot $LauncherRoot -Destination (Join-Path $bundle 'app')
        Push-Location -LiteralPath $work
        try {
            # Add replaces selected entries even when a stale package has a
            # newer timestamp than the authoritative source files.
            & $SevenZip a -t7z '-mx=3' '-mmt=4' $candidate 'actual final dist/NuclideLauncher.exe' 'actual final dist/app' *> (Join-Path $work 'update.log')
            if ($LASTEXITCODE -ne 0) { throw 'Could not refresh updater.7z.' }
            & $SevenZip t $candidate *> (Join-Path $work 'test.log')
            if ($LASTEXITCODE -ne 0) { throw 'The refreshed updater archive failed validation.' }
            $verification = Join-Path $work 'verify'
            $extractPaths = @($payloads | ForEach-Object { 'actual final dist/' + $_.path.Substring(9) })
            & $SevenZip x -y ('-o' + $verification) $candidate @extractPaths *> (Join-Path $work 'extract.log')
            if ($LASTEXITCODE -ne 0) { throw 'Could not verify the packaged updater files.' }
            foreach ($entry in $payloads) {
                $packaged = Join-Path (Join-Path $verification 'actual final dist') $entry.path.Substring(9)
                if ((Get-FileHash -LiteralPath $packaged -Algorithm SHA256).Hash -ne
                    (Get-FileHash -LiteralPath $entry.source -Algorithm SHA256).Hash) {
                    throw "The updater archive contains stale bytes: $($entry.path)"
                }
            }
        } finally { Pop-Location }
        Move-Item -LiteralPath $candidate -Destination $archive -Force
        Write-Host 'Refreshed updater.7z with the current launcher and app; bundled gameplay is preserved.'
    } finally {
        $resolved = [IO.Path]::GetFullPath($work)
        $parent = [IO.Path]::GetDirectoryName($archive).TrimEnd('\', '/') + '\'
        if (-not $resolved.StartsWith($parent, [StringComparison]::OrdinalIgnoreCase) -or
            [IO.Path]::GetFileName($resolved) -notmatch '^\.updater-package-[a-f0-9]{32}$') { throw 'Unsafe updater workspace cleanup path.' }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
