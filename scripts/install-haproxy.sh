#!/bin/bash
# install-haproxy.sh
# Installs HAProxy and configures it to load-balance the Talos control plane API.
# Usage: ./install-haproxy.sh '<comma-separated-backend-ips>'
# Example: ./install-haproxy.sh '10.0.0.60,10.0.0.61,10.0.0.62'

set -e

BACKEND_IPS_CSV=$1

if [ -z "$BACKEND_IPS_CSV" ]; then
    echo "Usage: $0 '<comma-separated-backend-ips>'"
    exit 1
fi

IFS=',' read -ra IPS <<< "$BACKEND_IPS_CSV"

# Install HAProxy
apt-get update -qq
apt-get install -y haproxy dos2unix

CFG=/etc/haproxy/haproxy.cfg

# Global + defaults
cat > "$CFG" <<'HAPROXYCFG'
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

# ---- Kubernetes API (port 6443) ----
frontend k8s_api
    bind *:6443
    default_backend talos_k8s_api

backend talos_k8s_api
    balance roundrobin
    option tcp-check
HAPROXYCFG

i=1
for IP in "${IPS[@]}"; do
    IP=$(echo "$IP" | tr -d ' ')
    echo "    server talos-node${i} ${IP}:6443 check inter 2s fall 3 rise 2" >> "$CFG"
    i=$((i+1))
done

cat >> "$CFG" <<'HAPROXYCFG'

# ---- Talos API (port 50000) ----
frontend talos_api
    bind *:50000
    default_backend talos_talos_api

backend talos_talos_api
    balance roundrobin
    option tcp-check
HAPROXYCFG

i=1
for IP in "${IPS[@]}"; do
    IP=$(echo "$IP" | tr -d ' ')
    echo "    server talos-node${i} ${IP}:50000 check inter 2s fall 3 rise 2" >> "$CFG"
    i=$((i+1))
done

systemctl enable haproxy
systemctl restart haproxy

echo "HAProxy installed and configured successfully"
haproxy -c -f "$CFG" && echo "Config validation passed" || echo "Config validation failed"
