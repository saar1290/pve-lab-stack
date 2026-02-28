#! /bin/bash

# Input parameters
HARBOR_HOSTNAME=$1
HARBOR_IP=$2
RKE2_NODE1_NAME=$3
RKE2_NODE1_IP=$4
RKE2_NODE2_NAME=$5
RKE2_NODE2_IP=$6
RKE2_NODE3_NAME=$7
RKE2_NODE3_IP=$8
DOMAIN=$9

# Set hostname entry for Harbor and RKE2 nodes in the host machine's /etc/hosts file to allow access to Harbor and RKE2 nodes using their hostnames from the host machine
HARBOR_NAME_ENTRY="${HARBOR_IP} ${HARBOR_HOSTNAME}"
RKE2_NODE1_ENTRY="${RKE2_NODE1_IP} ${RKE2_NODE1_NAME}.${DOMAIN}"
RKE2_NODE2_ENTRY="${RKE2_NODE2_IP} ${RKE2_NODE2_NAME}.${DOMAIN}"
RKE2_NODE3_ENTRY="${RKE2_NODE3_IP} ${RKE2_NODE3_NAME}.${DOMAIN}"

# Add hostnames entry to /etc/hosts if it doesn't already exist
if grep -q "$HARBOR_HOSTNAME" /etc/hosts && grep -q "$RKE2_NODE1_NAME" /etc/hosts && grep -q "$RKE2_NODE2_NAME" /etc/hosts && grep -q "$RKE2_NODE3_NAME" /etc/hosts; then
    echo "Hostname entries already exist in /etc/hosts"
else
    echo "Adding hostname entry to /etc/hosts"
    sudo sh -c "echo '$HARBOR_NAME_ENTRY' >> /etc/hosts" 2>/dev/null
    sudo sh -c "echo '$RKE2_NODE1_ENTRY' >> /etc/hosts" 2>/dev/null
    sudo sh -c "echo '$RKE2_NODE2_ENTRY' >> /etc/hosts" 2>/dev/null
    sudo sh -c "echo '$RKE2_NODE3_ENTRY' >> /etc/hosts" 2>/dev/null
fi