#!/bin/bash

BOOTSTRAP_NODE_IP=$1
CLUSTER_NAME=$2
PROXMOX_ROOT_PASSWORD=$3

join_cluster() {
  bootstrap_fingerprint=$(openssl s_client -connect "${BOOTSTRAP_NODE_IP}:8006" </dev/null 2> /dev/null | openssl x509 -noout -fingerprint -sha256 | cut -d= -f2)
  if [[ -z "$bootstrap_fingerprint" ]]; then
    echo "Error: Unable to retrieve fingerprint from bootstrap node $BOOTSTRAP_NODE_IP"
    exit 1
  else
    echo "Successfully retrieved fingerprint from bootstrap node $BOOTSTRAP_NODE_IP"
    echo "Bootstrap node fingerprint: $bootstrap_fingerprint"
    echo "Joining node $(hostname) to cluster $CLUSTER_NAME"
    printf '%s\n' "$PROXMOX_ROOT_PASSWORD" | pvecm add "$BOOTSTRAP_NODE_IP" --fingerprint "$bootstrap_fingerprint"
  fi
}

status=$(ssh -o StrictHostKeyChecking=no root@"$BOOTSTRAP_NODE_IP" pvecm status 2>/dev/null)
quorate=$(echo "$status" | grep -oP 'Quorate:\s*\K\w+') # Extract the quorate status
nodes=$(echo "$status"   | grep -oP 'Nodes:\s*\K\d+') # Extract the number of nodes

if [ "$quorate" == "Yes" ]; then
  echo "Cluster is quorate, Ready to join."
  join_cluster
  echo "Cluster status after joining: (quorate=$quorate, nodes=$nodes)"
elif $status; then
  echo "Cluster status could not be determined."
  exit 1
fi