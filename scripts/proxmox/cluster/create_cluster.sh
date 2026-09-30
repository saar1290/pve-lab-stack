#!/bin/bash

set -euo pipefail

CLUSTER_NAME=$1
BOOTSTRAP_NODE=$2

source /tmp/cleanup_cluster.sh
echo "Creating cluster $CLUSTER_NAME on node $BOOTSTRAP_NODE"
pvecm create $CLUSTER_NAME
echo "Cluster $CLUSTER_NAME created successfully on node $BOOTSTRAP_NODE"
echo "Waiting for the cluster to stabilize..."
sleep 30