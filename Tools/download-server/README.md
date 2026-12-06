# Debian download server

The container at **192.168.1.74** serves files directly through Nginx.

- Public browse and download: <https://downloads.heartheartheart.xyz/>
- Direct LAN access: <http://192.168.1.74/>
- Server files directory: `/srv/downloads/files`
- Upload protocol: SFTP, port 22, username `downloads`, directory `/files`
- Private key on this PC: `%USERPROFILE%\.ssh\codex_downloads_192_168_1_74`
- Verified host record: the same key path followed by `.known_hosts`

The upload account is restricted to the download directory and has no shell or
port forwarding. HTTP allows downloads and directory browsing. Files can be
resumed using HTTP byte ranges. Nginx starts automatically with the container.

## Upload from this workspace

```powershell
.\Tools\download-server\upload.ps1 -Path 'C:\path\to\build.zip'
.\Tools\download-server\upload.ps1 -Path 'C:\path\to\staging' -Recurse
```

Uploads can overwrite existing files. For files at stable public URLs, upload to
a temporary dot-prefixed filename and rename after transfer if an atomic update
is required. Dot-prefixed paths are blocked by the HTTP configuration.

## Installed configuration

- Nginx: `/etc/nginx/sites-available/nuclide-downloads.conf`
- SFTP account: `/etc/ssh/sshd_config.d/60-nuclide-downloads.conf`
- HTTP logs: `/var/log/nginx/downloads.access.log` and `downloads.error.log`

`nginx-downloads.conf` and `install.sh` preserve the deployment source. The
installer takes `upload-key.pub` alongside those files; use the public key, never
the private key. It supports Debian's socket-activated SSH service and recognizes
only an unmodified package-default Nginx site when replacing the welcome page.

## Verification

On October 6, 2026, SFTP upload, byte ranges, resumed downloads with matching
SHA-256 hashes, and blocked HTTP writes passed. Four simultaneous 64 MiB
downloads, each capped at 8 MiB/s by the test clients, completed correctly.
During those transfers, 35 directory requests succeeded; the slowest took
17.7 milliseconds. `verification.json` records the results.

These checks covered the LAN connection and sustained concurrency. The public
HTTPS route was also verified after configuration: four simultaneous 64 MiB
downloads, each capped at 8 MiB/s by its test client, completed with matching
SHA-256 hashes. Nineteen directory requests succeeded during those transfers;
the slowest took 1.10 seconds. Download resume and TLS certificate validation
passed. `public-verification.json` records those results. This was a sustained
concurrency check through the public address from the home network, not a maximum
throughput benchmark. The temporary test files were removed after verification.

## Public access and existing files

The game's patcher and deploy scripts use
`https://downloads.heartheartheart.xyz/stilettoplaytestbuilds/`. The staging
manifest is under `staging/manifest.json`; both public archives are at the
playtest-builds root. The shared atomic SFTP deployment transport is `sftp.ps1`.
It uploads hidden temporary files and renames them into place, committing the
manifest last. The staging directory serves original binary bytes even for web
assets. The publisher stages a complete baseline when its destination changes.
See `../qml-runtime-launcher/docs/updater.md` for deployment and packaging.

Cloudflare provides public HTTPS using the existing healthy **yunotunnel**.
Its new published application route sends `downloads.heartheartheart.xyz`
directly to `http://192.168.1.74:80`. The backend explicitly accepts that Host
header. Cloudflare created a proxied CNAME record for `downloads` pointing to
`0ed5144a-8cd4-4573-8b12-31ab21f7141f.cfargotunnel.com`.

The tunnel connector runs on YunoHost at `192.168.1.163`, but the new application
route reaches the download container directly. It does not pass through the
YunoHost web proxy or Copyparty. Cloudflare handles the public TLS certificate;
the backend serves HTTP over the LAN. The root domain, wildcard, existing tunnel
routes, router forwards, and YunoHost web configuration retain their previous
settings. Local clients visiting the public HTTPS hostname still use Cloudflare;
use the direct LAN URL for a local route.
