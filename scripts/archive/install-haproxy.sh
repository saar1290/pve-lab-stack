#!/bin/bash
# install-haproxy.sh
# Installs HAProxy and configures it to resolve indexed control-plane backends via DNS.
# Usage: ./install-haproxy.sh '<control-plane-dns-pattern>' '<dns-server-ip>' '[server-slots]'
# Example: ./install-haproxy.sh 'talos-cp-%d.lab.local' '10.0.0.53' '5'

set -euo pipefail

CONTROL_PLANE_DNS_PATTERN="${1:-}"
DNS_SERVER_IP="${2:-}"
SERVER_SLOTS="${3:-5}"

if [ -z "$CONTROL_PLANE_DNS_PATTERN" ] || [ -z "$DNS_SERVER_IP" ]; then
    echo "Usage: $0 '<control-plane-dns-pattern>' '<dns-server-ip>' '[server-slots]'"
    exit 1
fi

if [[ "$CONTROL_PLANE_DNS_PATTERN" != *"%d"* ]]; then
    echo "control-plane-dns-pattern must include %d placeholder"
    exit 1
fi

# Install HAProxy
apt-get update -qq
apt-get install -y haproxy dos2unix

CFG=/etc/haproxy/haproxy.cfg

# Global + defaults
cat > "$CFG" <<HAPROXYCFG
global
    log /dev/log local0
    maxconn 4096

defaults
    log global
    mode tcp
    option tcplog
    option dontlognull
    timeout connect 10s
    timeout client 10m
    timeout server 10m
    timeout tunnel 1h
    timeout queue  30s

resolvers cp_dns
    nameserver dns1 ${DNS_SERVER_IP}:53
    resolve_retries 3
    timeout resolve 1s
    timeout retry 1s
    hold valid 2s
    hold other 2s
    hold refused 2s
    hold nx 2s
    hold timeout 2s

# ---- Kubernetes API (port 6443) ----
frontend k8s_api
    bind *:6443
    default_backend talos_k8s_api

backend talos_k8s_api
    balance roundrobin
    option tcp-check
    default-server resolvers cp_dns init-addr none check inter 2s fall 3 rise 2
    server-template cp ${SERVER_SLOTS} ${CONTROL_PLANE_DNS_PATTERN}:6443
HAPROXYCFG

cat >> "$CFG" <<HAPROXYCFG

# ---- Talos API (port 50000) ----
frontend talos_api
    bind *:50000
    default_backend talos_talos_api

backend talos_talos_api
    balance roundrobin
    option tcp-check
    default-server resolvers cp_dns init-addr none check inter 2s fall 3 rise 2
    server-template cp ${SERVER_SLOTS} ${CONTROL_PLANE_DNS_PATTERN}:50000
HAPROXYCFG

systemctl enable haproxy
systemctl restart haproxy

echo "HAProxy installed and configured successfully"
haproxy -c -f "$CFG" && echo "Config validation passed" || echo "Config validation failed"
