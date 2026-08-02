#!/bin/bash

BOOTSTRAP_NODE_IP=$1
CLUSTER_NAME=$2
PROXMOX_ROOT_PASSWORD=$3
NODES_COUNT=$4
TIMEOUT=300
INTERVAL=5
elapsed=0

join_cluster() {
  bootstrap_fingerprint=$(openssl s_client -connect "${BOOTSTRAP_NODE_IP}:8006" </dev/null 2>/dev/null | openssl x509 -noout -fingerprint -sha256 | cut -d= -f2)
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

source /tmp/cleanup_cluster.sh
while [ "$elapsed" -lt "$TIMEOUT" ]; do
  status=$(ssh -o StrictHostKeyChecking=no root@"$BOOTSTRAP_NODE_IP" pvecm status 2>/dev/null)
  quorate=$(echo "$status" | grep -oP 'Quorate:\s*\K\w+') # Extract the quorate status
  nodes=$(echo "$status"   | grep -oP 'Nodes:\s*\K\d+') # Extract the number of nodes

  if [ "$nodes" == "$NODES_COUNT" ]; then
    echo "Cluster has the expected number of nodes ($nodes)."
    sleep 5
    exit 0
  elif [ "$quorate" == "Yes" ] && [ "$nodes" -lt "$NODES_COUNT" ]; then
    echo "Cluster is quorate with $nodes nodes. Ready to join."
    join_cluster
  else
    echo "Cluster does not have the expected number of nodes yet (current: $nodes, expected: $NODES_COUNT)."
  fi
  
  echo "Not ready yet (quorate=$quorate, nodes=$nodes, want=$NODES_COUNT). Retrying..."
  sleep "$INTERVAL"
  elapsed=$((elapsed + INTERVAL))
done

echo "Timed out waiting for cluster readiness" >&2
exit 1