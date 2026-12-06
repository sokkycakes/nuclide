# Shared deployment transport. Credentials stay in the existing local SSH key.
function ConvertTo-DownloadServerDirectory {
    param([Parameter(Mandatory = $true)][string]$BaseUrl)
    $uri = [Uri]$BaseUrl
    if (-not $uri.IsAbsoluteUri -or $uri.Scheme -ne 'https' -or
        $uri.Host -ne 'downloads.heartheartheart.xyz' -or -not $uri.IsDefaultPort -or
        $uri.UserInfo -or $uri.Query -or $uri.Fragment) {
        throw 'BaseUrl must be an HTTPS directory on downloads.heartheartheart.xyz.'
    }
    $path = [Uri]::UnescapeDataString($uri.AbsolutePath).TrimEnd('/')
    if ($path -match '[\\\x00-\x1f\x7f]' -or ($path -split '/') -contains '..') {
        throw 'Invalid download directory.'
    }
    return '/files' + $path
}

function ConvertTo-SftpQuotedPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    if ($Path -match '[\x00-\x1f\x7f]') { throw 'SFTP paths cannot contain control characters.' }
    $escaped = $Path.Replace('\', '\\').Replace('"', '\"')
    return '"' + $escaped + '"'
}

function Get-DownloadServerManifest {
    param([Parameter(Mandatory = $true)][string]$BaseUrl)
    $serverHost = if ($env:DOWNLOAD_SERVER_HOST) { $env:DOWNLOAD_SERVER_HOST } else { '192.168.1.74' }
    $serverUser = if ($env:DOWNLOAD_SERVER_USER) { $env:DOWNLOAD_SERVER_USER } else { 'downloads' }
    $privateKey = if ($env:DOWNLOAD_SERVER_KEY) { $env:DOWNLOAD_SERVER_KEY } else {
        Join-Path $env:USERPROFILE '.ssh\codex_downloads_192_168_1_74'
    }
    $knownHosts = if ($env:DOWNLOAD_SERVER_KNOWN_HOSTS) { $env:DOWNLOAD_SERVER_KNOWN_HOSTS } else { "${privateKey}.known_hosts" }
    if ($serverHost -notmatch '^[A-Za-z0-9][A-Za-z0-9.-]*$' -or $serverUser -notmatch '^[A-Za-z0-9_][A-Za-z0-9_.-]*$') {
        throw 'Invalid download server SSH host or username.'
    }
    foreach ($path in @($privateKey, $knownHosts)) {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing saved download server credential: $path" }
    }
    $remote = (ConvertTo-DownloadServerDirectory -BaseUrl $BaseUrl) + '/manifest.json'
    $temporary = Join-Path ([IO.Path]::GetTempPath()) ('nuclide-manifest-' + [guid]::NewGuid().ToString('n'))
    $batch = "$temporary.batch"
    $log = "$temporary.log"
    $knownHostsOption = 'UserKnownHostsFile="' + $knownHosts.Replace('\', '/').Replace('"', '\"') + '"'
    try {
        [IO.File]::WriteAllText($batch, ('@get ' + (ConvertTo-SftpQuotedPath $remote) + ' ' +
            (ConvertTo-SftpQuotedPath $temporary.Replace('\', '/'))), [Text.UTF8Encoding]::new($false))
        & sftp -b $batch -i $privateKey -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes -o $knownHostsOption -o ConnectTimeout=10 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 "${serverUser}@${serverHost}" *> $log
        if ($LASTEXITCODE -ne 0) {
            throw ('Could not read the live manifest over SFTP: ' + ((Get-Content -LiteralPath $log -Tail 8) -join [Environment]::NewLine))
        }
        Get-Content -LiteralPath $temporary -Raw | ConvertFrom-Json
    } finally {
        foreach ($path in @($temporary, $batch, $log)) { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue }
    }
}

function Send-DownloadServerFiles {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][object[]]$Files,
        [Parameter(Mandatory = $true)][string]$BaseUrl
    )
    $serverHost = if ($env:DOWNLOAD_SERVER_HOST) { $env:DOWNLOAD_SERVER_HOST } else { '192.168.1.74' }
    $serverUser = if ($env:DOWNLOAD_SERVER_USER) { $env:DOWNLOAD_SERVER_USER } else { 'downloads' }
    $privateKey = if ($env:DOWNLOAD_SERVER_KEY) { $env:DOWNLOAD_SERVER_KEY } else {
        Join-Path $env:USERPROFILE '.ssh\codex_downloads_192_168_1_74'
    }
    $knownHosts = if ($env:DOWNLOAD_SERVER_KNOWN_HOSTS) { $env:DOWNLOAD_SERVER_KNOWN_HOSTS } else { "${privateKey}.known_hosts" }
    if ($serverHost -notmatch '^[A-Za-z0-9][A-Za-z0-9.-]*$' -or $serverUser -notmatch '^[A-Za-z0-9_][A-Za-z0-9_.-]*$') {
        throw 'Invalid download server SSH host or username.'
    }
    foreach ($credentialPath in @($privateKey, $knownHosts)) {
        if (-not (Test-Path -LiteralPath $credentialPath -PathType Leaf)) {
            throw "The saved download server SSH key and host record are required: $credentialPath"
        }
    }
    $sftp = (Get-Command sftp -ErrorAction Stop).Source
    $remoteRoot = ConvertTo-DownloadServerDirectory -BaseUrl $BaseUrl
    $uploadId = [Guid]::NewGuid().ToString('n')
    $commands = [Collections.Generic.List[string]]::new()
    $directories = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $aliasCopies = [Collections.Generic.List[object]]::new()
    $totalBytes = 0L

    function Add-SftpDirectories([string]$Directory) {
        $current = '/files'
        foreach ($segment in $Directory.Substring(6).Trim('/').Split('/')) {
            if (-not $segment) { continue }
            $current += '/' + $segment
            if ($directories.Add($current)) {
                # Existing directories are normal on incremental publishes.
                $commands.Add('-@mkdir ' + (ConvertTo-SftpQuotedPath $current))
            }
        }
    }

    # Validate the whole inventory before opening a connection. Preserve order:
    # staging callers put manifest.json last, after every required payload.
    foreach ($entry in $Files) {
        $source = Get-Item -LiteralPath $entry.Source -ErrorAction Stop
        if ($source.PSIsContainer) { throw "Deployment source is not a file: $($source.FullName)" }
        $relative = ([string]$entry.Path).Replace('\', '/')
        $segments = $relative -split '/'
        if (-not $relative -or $relative.StartsWith('/') -or
            $segments -contains '' -or $segments -contains '.' -or $segments -contains '..') {
            throw "Invalid deployment path: $relative"
        }
        $remote = $remoteRoot.TrimEnd('/') + '/' + $relative
        $parent = $remote.Substring(0, $remote.LastIndexOf('/'))
        $temporary = $parent + '/.' + $segments[-1] + '.' + $uploadId + '.upload'
        Add-SftpDirectories $parent
        $localSource = $source.FullName
        if ($localSource -match '[\[\]*?]') {
            # Windows SFTP converts glob-escape backslashes to path separators.
            # Copy special local names to safe aliases; remote destinations are literal.
            $localSource = Join-Path ([IO.Path]::GetTempPath()) ("nuclide-sftp-$uploadId-$($aliasCopies.Count).payload")
            $aliasCopies.Add([PSCustomObject]@{Source=$source.FullName;Destination=$localSource})
        }
        $commands.Add('@put ' + (ConvertTo-SftpQuotedPath $localSource.Replace('\', '/')) + ' ' + (ConvertTo-SftpQuotedPath $temporary))
        # OpenSSH's POSIX rename atomically replaces an existing destination.
        $commands.Add('@rename ' + (ConvertTo-SftpQuotedPath $temporary) + ' ' + (ConvertTo-SftpQuotedPath $remote))
        $totalBytes += $source.Length
    }
    if ($Files.Count -eq 0) { return }

    $batchPath = Join-Path ([IO.Path]::GetTempPath()) "nuclide-sftp-$uploadId.batch"
    $logPath = Join-Path ([IO.Path]::GetTempPath()) "nuclide-sftp-$uploadId.log"
    $knownHostsOption = 'UserKnownHostsFile="' + $knownHosts.Replace('\', '/').Replace('"', '\"') + '"'
    $sftpArgs = @('-b', $batchPath, '-i', $privateKey, '-B', '131072', '-R', '64',
        '-o', 'IdentitiesOnly=yes', '-o', 'BatchMode=yes', '-o', 'StrictHostKeyChecking=yes',
        '-o', $knownHostsOption, '-o', 'ConnectTimeout=10',
        '-o', 'ServerAliveInterval=15', '-o', 'ServerAliveCountMax=3', "${serverUser}@${serverHost}")
    Write-Host ('Uploading {0} files ({1:N1} MiB) over SFTP...' -f $Files.Count, ($totalBytes / 1MB))
    $succeeded = $false
    try {
        foreach ($alias in $aliasCopies) { [IO.File]::Copy($alias.Source, $alias.Destination, $false) }
        [IO.File]::WriteAllLines($batchPath, $commands, [Text.UTF8Encoding]::new($false))
        & $sftp @sftpArgs *> $logPath
        if ($LASTEXITCODE -ne 0) {
            $detail = (Get-Content -LiteralPath $logPath -Tail 12) -join [Environment]::NewLine
            throw "SFTP publish failed (exit code $LASTEXITCODE). The manifest was not advanced if a payload failed.`n$detail"
        }
        $succeeded = $true
        Write-Host "Uploaded $($Files.Count) files to $($BaseUrl.TrimEnd('/'))/"
    } finally {
        foreach ($alias in $aliasCopies) { Remove-Item -LiteralPath $alias.Destination -Force -ErrorAction SilentlyContinue }
        Remove-Item -LiteralPath $batchPath -Force -ErrorAction SilentlyContinue
        if ($succeeded) { Remove-Item -LiteralPath $logPath -Force -ErrorAction SilentlyContinue }
    }
}
