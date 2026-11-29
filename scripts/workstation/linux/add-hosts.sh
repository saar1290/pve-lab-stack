#!/usr/bin/env bash
# Adds the lab names to /etc/hosts on Linux or macOS (counterpart of add-hosts.ps1).
# Run it once before `terraform apply` in infrastructure/:
#   bash scripts/workstation/linux/add-hosts.sh
# The defaults match infrastructure/main.tf. If you change names or addresses there,
# change them here too, or override them with environment variables, e.g.:
#   HARBOR_IP=192.168.100.105 bash scripts/workstation/linux/add-hosts.sh
# Only lines of the form "<ip> <one lab name>" are added or replaced; every other
# line (localhost, comments, your own entries) is left untouched.
set -euo pipefail

DOMAIN="${DOMAIN:-lab.local}"
PROXMOX_HOST="${PROXMOX_HOST:-prox.lab.local}"
PVE_NODES="${PVE_NODES:-pve-node-1,pve-node-2,pve-node-3}"
PVE_IPS="${PVE_IPS:-192.168.100.100,192.168.100.101,192.168.100.102}"
HARBOR_HOSTNAME="${HARBOR_HOSTNAME:-harbor.lab.local}"
HARBOR_IP="${HARBOR_IP:-192.168.100.104}"
DNS_HOSTNAME="${DNS_HOSTNAME:-dns.lab.local}"
DNS_IP="${DNS_IP:-192.168.100.53}"
ARGOCD_HOSTNAME="${ARGOCD_HOSTNAME:-argocd.lab.local}"
ARGOCD_GRPC_HOSTNAME="${ARGOCD_GRPC_HOSTNAME:-argocd-grpc.lab.local}"
ARGOCD_IP="${ARGOCD_IP:-192.168.100.107}"
MANAGEMENT_HOSTNAME="${MANAGEMENT_HOSTNAME:-management.lab.local}"
MANAGEMENT_IP="${MANAGEMENT_IP:-192.168.100.106}"
TALOS_HOSTNAME="${TALOS_HOSTNAME:-talos.lab.local}"
TALOS_VIP="${TALOS_VIP:-192.168.100.240}"
HOSTS_FILE="${HOSTS_FILE:-/etc/hosts}"

IFS=',' read -r -a nodes <<< "$PVE_NODES"
IFS=',' read -r -a ips <<< "$PVE_IPS"
if [ "${#nodes[@]}" -ne "${#ips[@]}" ]; then
  echo "PVE_NODES and PVE_IPS must have the same number of entries." >&2
  exit 1
fi

entries=("${ips[0]} $PROXMOX_HOST")
for i in "${!nodes[@]}"; do
  entries+=("${ips[$i]} ${nodes[$i]}.$DOMAIN")
done
entries+=(
  "$HARBOR_IP $HARBOR_HOSTNAME"
  "$DNS_IP $DNS_HOSTNAME"
  "$ARGOCD_IP $ARGOCD_HOSTNAME"
  "$ARGOCD_IP $ARGOCD_GRPC_HOSTNAME"
  "$MANAGEMENT_IP $MANAGEMENT_HOSTNAME"
  "$TALOS_VIP $TALOS_HOSTNAME"
)

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

# First input: the wanted entries. Second input: the current hosts file.
# A line "<ip> <lab name>" is replaced in place by the wanted entry; later
# duplicates of the same name are dropped; missing names are appended.
printf '%s\n' "${entries[@]}" | awk '
  NR == FNR { ip[$2] = $1; order[++n] = $2; next }
  NF == 2 && $1 !~ /^#/ && ($2 in ip) {
    if (!($2 in done)) { print ip[$2] "\t" $2; done[$2] = 1 }
    next
  }
  { print }
  END { for (i = 1; i <= n; i++) if (!(order[i] in done)) print ip[order[i]] "\t" order[i] }
' - "$HOSTS_FILE" > "$tmp"

if cmp -s "$tmp" "$HOSTS_FILE"; then
  echo "No changes needed - $HOSTS_FILE is already up to date."
  exit 0
fi

echo "Changes to $HOSTS_FILE:"
diff "$HOSTS_FILE" "$tmp" || true

# Use sudo only when the file isn't writable (it normally isn't).
run() { if [ -w "$HOSTS_FILE" ]; then "$@"; else sudo "$@"; fi; }

# One-time backup so entries can always be recovered.
if [ ! -e "$HOSTS_FILE.bak" ]; then
  run cp -p "$HOSTS_FILE" "$HOSTS_FILE.bak"
  echo "Backed up $HOSTS_FILE to $HOSTS_FILE.bak"
fi

# cp onto the existing file keeps its owner and mode.
run cp "$tmp" "$HOSTS_FILE"
echo "$HOSTS_FILE updated."
