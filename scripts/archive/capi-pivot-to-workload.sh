#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source /tmp/capi-pivot-env.sh

: "${BOOTSTRAP_KUBECONFIG:?BOOTSTRAP_KUBECONFIG is required}"
: "${CLUSTER_NAME:?CLUSTER_NAME is required}"
: "${WORKLOAD_KUBECONFIG:?WORKLOAD_KUBECONFIG is required}"
: "${PROXMOX_TOKEN_COMBINED:?PROXMOX_TOKEN_COMBINED is required}"

export KUBECONFIG="${BOOTSTRAP_KUBECONFIG}"

# Wait until kubeconfig for workload cluster is available.
for _ in $(seq 1 60); do
  if clusterctl get kubeconfig "${CLUSTER_NAME}" >"${WORKLOAD_KUBECONFIG}" 2>/dev/null; then
    break
  fi
  sleep 10
done

if ! test -s "${WORKLOAD_KUBECONFIG}"; then
  echo "Failed to obtain workload kubeconfig for ${CLUSTER_NAME}" >&2
  exit 1
fi

# 4.7.1 Initialize providers on workload cluster.
clusterctl init \
  --kubeconfig "${WORKLOAD_KUBECONFIG}" \
  --infrastructure proxmox \
  --bootstrap talos \
  --control-plane talos

kubectl --kubeconfig "${WORKLOAD_KUBECONFIG}" wait --for=condition=Available \
  -n capi-system deployment/capi-controller-manager \
  --timeout=300s

# 4.7.3 Copy credentials secret to workload cluster.
kubectl --kubeconfig "${WORKLOAD_KUBECONFIG}" create secret generic proxmox-secret \
  --namespace default \
  --from-literal=token="${PROXMOX_TOKEN_COMBINED}" \
  --dry-run=client -o yaml | kubectl --kubeconfig "${WORKLOAD_KUBECONFIG}" apply -f -

# 4.7.4 Move CAPI objects bootstrap -> workload cluster.
clusterctl move \
  --kubeconfig "${BOOTSTRAP_KUBECONFIG}" \
  --to-kubeconfig "${WORKLOAD_KUBECONFIG}" \
  --namespace default

kubectl --kubeconfig "${WORKLOAD_KUBECONFIG}" get clusters,machines,machinedeployments
