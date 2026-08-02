#!/usr/bin/env bash
set -euo pipefail

ENV_SRC="${1:-/tmp/capi-dns-watcher.env}"
if [[ ! -f "${ENV_SRC}" ]]; then
  echo "Environment file not found: ${ENV_SRC}" >&2
  exit 1
fi

# shellcheck disable=SC1090
source "${ENV_SRC}"

: "${DNS_SSH_PRIVATE_KEY_B64:?DNS_SSH_PRIVATE_KEY_B64 is required}"

install -m 0755 /tmp/capi-dnsmasq-cp-watcher.sh /usr/local/bin/capi-dnsmasq-cp-watcher.sh
install -d -m 0755 /home/ubuntu/.ssh

printf '%s' "${DNS_SSH_PRIVATE_KEY_B64}" | base64 -d > /home/ubuntu/.ssh/dnsmasq-updater
chmod 0600 /home/ubuntu/.ssh/dnsmasq-updater
chown ubuntu:ubuntu /home/ubuntu/.ssh/dnsmasq-updater

install -d -m 0755 /etc/capi
cp "${ENV_SRC}" /etc/capi/dns-watcher.env
chmod 0600 /etc/capi/dns-watcher.env

cat > /etc/systemd/system/capi-dnsmasq-cp-watcher.service <<'EOF'
[Unit]
Description=CAPI control-plane DNS watcher for dnsmasq
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=ubuntu
Group=ubuntu
EnvironmentFile=/etc/capi/dns-watcher.env
ExecStart=/usr/local/bin/capi-dnsmasq-cp-watcher.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now capi-dnsmasq-cp-watcher.service
