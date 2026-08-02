#!/usr/bin/env bash
set -euo pipefail

mkdir -p /home/ubuntu/.cluster-api
cat >/home/ubuntu/.cluster-api/clusterctl.yaml <<'EOF'
providers:
  - name: proxmox
    url: https://github.com/ionos-cloud/cluster-api-provider-proxmox/releases/latest/download/infrastructure-components.yaml
    type: InfrastructureProvider
  - name: talos
    url: https://github.com/siderolabs/cluster-api-bootstrap-provider-talos/releases/latest/download/bootstrap-components.yaml
    type: BootstrapProvider
  - name: talos
    url: https://github.com/siderolabs/cluster-api-control-plane-provider-talos/releases/latest/download/control-plane-components.yaml
    type: ControlPlaneProvider
EOF

export KUBECONFIG=/home/ubuntu/.kube/config
if ! kubectl get ns capi-system >/dev/null 2>&1; then
  clusterctl init --infrastructure proxmox --bootstrap talos --control-plane talos
fi

# Wait for core and infra providers to be ready before applying workload manifests.
kubectl wait --for=condition=Available \
  -n capi-system deployment/capi-controller-manager \
  --timeout=300s

kubectl wait --for=condition=Available \
  -n capmox-system deployment/capmox-controller-manager \
  --timeout=300s
