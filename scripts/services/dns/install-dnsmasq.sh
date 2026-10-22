#!/bin/bash
# install-dnsmasq.sh — Install and configure dnsmasq as an internal DNS server.
#
# Usage: install-dnsmasq.sh "<host1=ip1,host2=ip2,...>" "<upstream1,upstream2,...>"
#
# Arguments:
#   $1 — comma-separated host=ip pairs for A records (e.g. "harbor.lab.local=10.0.0.50,argocd.lab.local=10.0.0.200")
#   $2 — comma-separated upstream DNS server IPs (default: 8.8.8.8,8.8.4.4)

set -euo pipefail

RECORDS_ARG="${1:-}"
UPSTREAM_ARG="${2:-8.8.8.8,8.8.4.4}"
DOMAIN="${3:-lab.local}"
SUBNET="${4:-10.0.0.0/24}"

echo "==> Stopping systemd-resolved to free port 53..."
systemctl stop systemd-resolved 2>/dev/null || true
systemctl disable systemd-resolved 2>/dev/null || true
# Replace stub resolver symlink with a real resolv.conf so apt can resolve packages
rm -f /etc/resolv.conf
{
  IFS=',' read -ra UP <<< "$UPSTREAM_ARG"
  for u in "${UP[@]}"; do echo "nameserver ${u}"; done
  echo "nameserver 127.0.0.1"
} > /etc/resolv.conf

echo "==> Updating package list..."
DEBIAN_FRONTEND=noninteractive apt-get update -qq

echo "==> Installing dnsmasq..."
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq dnsmasq

echo "==> Writing dnsmasq configuration..."
cat > /etc/dnsmasq.conf <<DNSMASQ_EOF
# Managed by Terraform — do not edit manually.

# Do not read /etc/resolv.conf (we define upstreams explicitly)
no-resolv
# Do not use /etc/hosts as a source of DNS entries
no-hosts
# Listen on all interfaces
# listen-address=0.0.0.0
# Bind only to the interfaces we are listening on
interface=eth0
bind-interfaces
# Expand short names with the local domain
expand-hosts
domain=${DOMAIN}
# Cache size
cache-size=1000
# Load dynamic record snippets dropped by automation services
conf-dir=/etc/dnsmasq.d,.conf

# --- AUTHORITATIVE CONFIGURATION ---
# Define this container itself as the authoritative server (using its own IP)
auth-server=ns1.${DOMAIN},eth0
# Authorize the zone for your local subnet range (adjust 10.0.0.0/24 if needed)
auth-zone=${DOMAIN},${SUBNET}
DNSMASQ_EOF

mkdir -p /etc/dnsmasq.d

# Upstream forwarders
IFS=',' read -ra UPSTREAMS <<< "$UPSTREAM_ARG"
for upstream in "${UPSTREAMS[@]}"; do
    echo "server=${upstream}" >> /etc/dnsmasq.conf
done

echo "" >> /etc/dnsmasq.conf
echo "# Internal A records" >> /etc/dnsmasq.conf

# A records from argument
if [ -n "$RECORDS_ARG" ]; then
    IFS=',' read -ra RECORDS <<< "$RECORDS_ARG"
    for record in "${RECORDS[@]}"; do
        hostname="${record%%=*}" # part before '='
        ip="${record##*=}" # part after '='
        echo "host-record=${hostname},${ip}" >> /etc/dnsmasq.conf
    done
fi

echo "==> Enabling and restarting dnsmasq..."
systemctl enable dnsmasq
systemctl restart dnsmasq

echo "==> dnsmasq installed and configured successfully."
echo "    Records configured:"
grep "^host-record=" /etc/dnsmasq.conf || true
echo "    Upstreams configured:"
grep "^server=" /etc/dnsmasq.conf || true
