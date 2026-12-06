#!/usr/bin/env bash
set -euo pipefail

if [[ ${EUID} -ne 0 ]]; then
    printf 'Run this installer as root.\n' >&2
    exit 1
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
site_source="${script_dir}/nginx-downloads.conf"
upload_key="${script_dir}/upload-key.pub"
site_path=/etc/nginx/sites-available/nuclide-downloads.conf
enabled_path=/etc/nginx/sites-enabled/nuclide-downloads.conf
sftp_path=/etc/ssh/sshd_config.d/60-nuclide-downloads.conf

[[ -f "$site_source" && -s "$upload_key" ]]
[[ -f /etc/debian_version ]]

# Recognize only Debian's unmodified default page, including after a partial run.
is_stock_default_site() {
    [[ -L /etc/nginx/sites-enabled/default ]] || return 1
    [[ $(readlink -f /etc/nginx/sites-enabled/default) == /etc/nginx/sites-available/default ]] || return 1
    local package_hash
    package_hash=$(dpkg-query -W -f='${Conffiles}\n' nginx-common | awk '$1 == "/etc/nginx/sites-available/default" { print $2 }')
    [[ -n "$package_hash" ]] || return 1
    [[ $(md5sum /etc/nginx/sites-available/default | cut -d' ' -f1) == "$package_hash" ]]
}

# Do not displace any existing web server or unrelated Nginx sites.
if command -v nginx >/dev/null 2>&1; then
    while IFS= read -r existing_site; do
        if [[ "$existing_site" == /etc/nginx/sites-enabled/default ]] && is_stock_default_site; then
            continue
        elif [[ "$existing_site" != "$enabled_path" ]]; then
            printf 'Existing Nginx site requires inspection: %s\n' "$existing_site" >&2
            exit 1
        fi
    done < <(find /etc/nginx/sites-enabled -mindepth 1 -maxdepth 1 -print)
elif ss -H -ltn 'sport = :80' | grep -q .; then
    printf 'Port 80 is already in use.\n' >&2
    exit 1
fi

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends nginx

nginx -V 2>&1 | grep -q -- --with-threads

if ! id downloads >/dev/null 2>&1; then
    useradd --system --user-group --home-dir /files --shell /usr/sbin/nologin downloads
elif [[ $(getent passwd downloads | cut -d: -f6-7) != '/files:/usr/sbin/nologin' ]]; then
    printf 'An unrelated downloads account already exists.\n' >&2
    exit 1
fi

install -d -o root -g root -m 0755 /srv/downloads
install -d -o downloads -g downloads -m 0755 /srv/downloads/files
install -d -o root -g root -m 0755 /etc/ssh/authorized_keys
install -o root -g root -m 0644 "$upload_key" /etc/ssh/authorized_keys/downloads

sftp_source="${script_dir}/sftp-config"
cat > "$sftp_source" <<'SSH_CONFIG'
Match User downloads
    ChrootDirectory /srv/downloads
    AuthorizedKeysFile /etc/ssh/authorized_keys/%u
    ForceCommand internal-sftp -d /files -u 0022
    AuthenticationMethods publickey
    PasswordAuthentication no
    DisableForwarding yes
    PermitTTY no
Match all
SSH_CONFIG

/usr/sbin/sshd -t
if ! cmp -s "$sftp_source" "$sftp_path"; then
    install -o root -g root -m 0644 "$sftp_source" "$sftp_path"
    /usr/sbin/sshd -t
    if systemctl is-active --quiet ssh.socket; then
        # Socket-activated sshd may lose inherited sockets on SIGHUP.
        systemctl restart ssh.service
    else
        systemctl reload ssh.service
    fi
fi

install -o root -g root -m 0644 "$site_source" "$site_path"

# Keep the stock file available; disable only its verified package-default link.
if is_stock_default_site; then
    unlink /etc/nginx/sites-enabled/default
fi

if [[ -e "$enabled_path" || -L "$enabled_path" ]]; then
    [[ $(readlink -f "$enabled_path") == "$site_path" ]]
else
    ln -s "$site_path" "$enabled_path"
fi

nginx -t
systemctl enable --now nginx
systemctl reload nginx
systemctl is-active nginx

printf '\nDownload server: http://192.168.1.74/\n'
printf 'Files directory: /srv/downloads/files\n'
printf 'Upload account: downloads (SFTP, key only, /files)\n'
