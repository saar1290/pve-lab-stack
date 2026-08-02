#!/bin/bash

BOOTSTRAP_NODE=$1
BOOTSTRAP_NODE_IP=$2
current_node=$(hostname)

unjoin_cluster() {
  echo "Unjoining node from cluster"
  systemctl restart pve-cluster
  pvecm status 2>/dev/null
  while [[ $? != 0 ]]; do
    source /tmp/cleanup_cluster.sh
    ssh -o StrictHostKeyChecking=no root@"$BOOTSTRAP_NODE_IP" pvecm delnode ${current_node}
    sleep 5
  done
}

delete_cluster() {
  echo "Deleting cluster on bootstrap node $BOOTSTRAP_NODE"
  source /tmp/cleanup_cluster.sh 
}

if [[ $(hostname) == "$BOOTSTRAP_NODE" ]]; then
  delete_cluster
else
  unjoin_cluster
fi








