#! /bin/bash

# Input parameters
HARBOR_HOSTNAME=$1
HARBOR_IP=$2
ARGOCD_HOSTNAME=$3
ARGOCD_GRPC_HOSTNAME=$4
VAULT_HOSTNAME=$5
INGRESS_IP=$6
TALOS_NODES=$7
TALOS_IPS=$8
DOMAIN=$9

# Set hostname entry for Harbor and RKE2 nodes in the host machine's /etc/hosts file to allow access to Harbor and RKE2 nodes using their hostnames from the host machine
HARBOR_NAME_ENTRY="${HARBOR_IP} ${HARBOR_HOSTNAME}"
ARGOCD_NAME_ENTRY="${INGRESS_IP} ${ARGOCD_HOSTNAME}"
ARGOCD_GRPC_NAME_ENTRY="${INGRESS_IP} ${ARGOCD_GRPC_HOSTNAME}"
VAULT_NAME_ENTRY="${INGRESS_IP} ${VAULT_HOSTNAME}"

# Split comma-separated strings into arrays
IFS=',' read -ra TALOS_NODES_ARR <<< "$TALOS_NODES"
IFS=',' read -ra TALOS_IPS_ARR  <<< "$TALOS_IPS"

# Loop through Talos nodes and add hostname entries to /etc/hosts
for i in "${!TALOS_NODES_ARR[@]}"; do
    NODE="${TALOS_NODES_ARR[$i]}"
    IP="${TALOS_IPS_ARR[$i]}"
    NODE_ENTRY="${IP} ${NODE}.${DOMAIN}"
    if grep -q "${NODE}" /etc/hosts; then
        echo "Hostname entry for ${NODE} already exists in /etc/hosts"
    else
        echo "Adding hostname entry for ${NODE} to /etc/hosts"
        sudo sh -c "echo '$NODE_ENTRY' >> /etc/hosts" 2>/dev/null
    fi
done

# Add hostname entries to /etc/hosts if they don't already exist
add_entry() {
    local entry="$1"
    local hostname="$2"
    if grep -q "$hostname" /etc/hosts; then
        echo "Hostname entry for $hostname already exists in /etc/hosts"
    else
        echo "Adding hostname entry: $entry"
        sudo sh -c "echo '$entry' >> /etc/hosts" 2>/dev/null
    fi
}

add_entry "$HARBOR_NAME_ENTRY"      "$HARBOR_HOSTNAME"
add_entry "$ARGOCD_NAME_ENTRY"      "$ARGOCD_HOSTNAME"
add_entry "$ARGOCD_GRPC_NAME_ENTRY" "$ARGOCD_GRPC_HOSTNAME"
add_entry "$VAULT_NAME_ENTRY"       "$VAULT_HOSTNAME"