[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [string[]]$Path,

    [string]$Destination = '/files',

    [switch]$Recurse
)

$ErrorActionPreference = 'Stop'
$keyPath = Join-Path $env:USERPROFILE '.ssh\codex_downloads_192_168_1_74'
$knownHostsPath = "${keyPath}.known_hosts"

if (-not (Test-Path -LiteralPath $keyPath -PathType Leaf) -or
    -not (Test-Path -LiteralPath $knownHostsPath -PathType Leaf)) {
    throw 'The download server SSH key and verified host record must be present on this PC.'
}

if ($Destination -notmatch '^/files(?:/[A-Za-z0-9_./-]*)?$' -or
    ($Destination -split '/') -contains '..') {
    throw 'Destination must be /files or a directory underneath it.'
}

$uploadArgs = @(
    '-i', $keyPath,
    '-o', 'IdentitiesOnly=yes',
    '-o', 'BatchMode=yes',
    '-o', 'StrictHostKeyChecking=yes',
    '-o', "UserKnownHostsFile=$knownHostsPath"
)

if ($Recurse) {
    $uploadArgs += '-r'
}

$uploadArgs += '--'
foreach ($itemPath in $Path) {
    $item = Get-Item -LiteralPath $itemPath
    if ($item.PSIsContainer -and -not $Recurse) {
        throw "Use -Recurse to upload the directory: $($item.FullName)"
    }
    $uploadArgs += $item.FullName
}

$uploadArgs += "downloads@192.168.1.74:${Destination}"
& scp @uploadArgs
if ($LASTEXITCODE -ne 0) {
    throw "Upload failed (exit code $LASTEXITCODE)."
}

Write-Host 'Uploaded. Browse files at https://downloads.heartheartheart.xyz/'
