#!/usr/bin/env bash
set -euo pipefail

# shellcheck disable=SC1091
source /tmp/capi-env.sh

# Backward-compatible default when older env payloads omit this flag.
AUTOSCALER_ENABLED="${AUTOSCALER_ENABLED:-true}"

: "${KUBECONFIG:?KUBECONFIG is required}"
: "${CLUSTER_NAME:?CLUSTER_NAME is required}"
: "${PROXMOX_URL:?PROXMOX_URL is required}"
: "${PROXMOX_TOKEN:?PROXMOX_TOKEN is required}"
: "${PROXMOX_SECRET:?PROXMOX_SECRET is required}"
: "${PROXMOX_TOKEN_COMBINED:?PROXMOX_TOKEN_COMBINED is required}"
: "${CONTROL_PLANE_ENDPOINT_IP:?CONTROL_PLANE_ENDPOINT_IP is required}"
: "${KUBERNETES_VERSION:?KUBERNETES_VERSION is required}"
: "${TALOS_VERSION:?TALOS_VERSION is required}"
: "${CONTROL_PLANE_MACHINE_COUNT:?CONTROL_PLANE_MACHINE_COUNT is required}"
: "${WORKER_MACHINE_COUNT:?WORKER_MACHINE_COUNT is required}"
: "${PROXMOX_SOURCE_NODE:?PROXMOX_SOURCE_NODE is required}"
: "${PROXMOX_ALLOWED_NODES:?PROXMOX_ALLOWED_NODES is required}"
: "${PROXMOX_TEMPLATE_CP:?PROXMOX_TEMPLATE_CP is required}"
: "${PROXMOX_TEMPLATE_WORKER:?PROXMOX_TEMPLATE_WORKER is required}"
: "${CONTROL_PLANE_CPU_CORES:?CONTROL_PLANE_CPU_CORES is required}"
: "${CONTROL_PLANE_MEMORY_MIB:?CONTROL_PLANE_MEMORY_MIB is required}"
: "${CONTROL_PLANE_DISK_GIB:?CONTROL_PLANE_DISK_GIB is required}"
: "${CONTROL_PLANE_DISK_STORAGE_CLASS:?CONTROL_PLANE_DISK_STORAGE_CLASS is required}"
: "${AUTOSCALER_ENABLED:?AUTOSCALER_ENABLED is required}"
: "${WORKER_MACHINE_MIN_COUNT:?WORKER_MACHINE_MIN_COUNT is required}"
: "${WORKER_MACHINE_MAX_COUNT:?WORKER_MACHINE_MAX_COUNT is required}"
: "${WORKER_CPU_CORES:?WORKER_CPU_CORES is required}"
: "${WORKER_MEMORY_MIB:?WORKER_MEMORY_MIB is required}"
: "${WORKER_DISK_GIB:?WORKER_DISK_GIB is required}"
: "${WORKER_DISK_STORAGE_CLASS:?WORKER_DISK_STORAGE_CLASS is required}"
: "${PROXMOX_IPV4_RANGE_START:?PROXMOX_IPV4_RANGE_START is required}"
: "${PROXMOX_IPV4_RANGE_END:?PROXMOX_IPV4_RANGE_END is required}"
: "${PROXMOX_IPV4_PREFIX:?PROXMOX_IPV4_PREFIX is required}"
: "${PROXMOX_IPV4_GATEWAY:?PROXMOX_IPV4_GATEWAY is required}"
: "${TALOS_INSTALL_DISK:?TALOS_INSTALL_DISK is required}"
: "${REGION:?REGION is required}"
: "${HARBOR_HOSTNAME:?HARBOR_HOSTNAME is required}"
: "${HARBOR_ADMIN_USERNAME:?HARBOR_ADMIN_USERNAME is required}"
: "${HARBOR_ADMIN_PASSWORD:?HARBOR_ADMIN_PASSWORD is required}"
: "${HARBOR_CA_CERT_FILE:?HARBOR_CA_CERT_FILE is required}"
: "${TALOS_RESOLVER_NAMESERVERS_CSV:?TALOS_RESOLVER_NAMESERVERS_CSV is required}"
: "${REMOTE_REPOSITORIES_MAP:?REMOTE_REPOSITORIES_MAP is required}"

harbor_ca_cert="$(cat "${HARBOR_CA_CERT_FILE}")"
harbor_ca_cert_indented="$(printf '%s\n' "${harbor_ca_cert}" | sed 's/^/              /')"

resolver_nameservers_lines=" []"
if [[ -n "${TALOS_RESOLVER_NAMESERVERS_CSV}" ]]; then
  resolver_nameservers_lines=""
  IFS=',' read -r -a resolver_nameservers <<<"${TALOS_RESOLVER_NAMESERVERS_CSV}"
  for ns in "${resolver_nameservers[@]}"; do
    resolver_nameservers_lines+=$'\n'"              - address: ${ns}"
  done
fi

mirror_patches=""
if [[ -n "${REMOTE_REPOSITORIES_MAP}" ]]; then
  IFS=',' read -r -a mirror_entries <<<"${REMOTE_REPOSITORIES_MAP}"
  for entry in "${mirror_entries[@]}"; do
    name="${entry%%|*}"
    project="${entry##*|}"
    mirror_patch="$(cat <<EOF
        - |
            apiVersion: v1alpha1
            kind: RegistryMirrorConfig
            name: ${name}
            endpoints:
              - url: https://${HARBOR_HOSTNAME}/v2/${project}
                overridePath: true
EOF
)"
    mirror_patches+=$'\n'"${mirror_patch}"
  done
fi

allowed_nodes_yaml=""
IFS=',' read -r -a allowed_nodes <<<"${PROXMOX_ALLOWED_NODES}"
for node in "${allowed_nodes[@]}"; do
  allowed_nodes_yaml+=$'\n'"    - ${node}"
done

# 4.5 guide-style secret: token only.
cat >"/tmp/proxmox-credentials-secret.yaml" <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: proxmox-secret
  namespace: ${CLUSTER_NAME}
type: Opaque
stringData:
  token: ${PROXMOX_TOKEN_COMBINED}
EOF

# Ensure namespace exists before creating namespaced resources.
kubectl create namespace "${CLUSTER_NAME}" --dry-run=client -o yaml | kubectl apply -f -

# Remove any legacy kubeadm-based Clusters left from previous workflows.
# Those objects trigger CAPI conversion failures when kubeadm CRDs are not installed.
mapfile -t legacy_kubeadm_clusters < <(
  kubectl get clusters.cluster.x-k8s.io -A \
    -o jsonpath='{range .items[?(@.spec.controlPlaneRef.kind=="KubeadmControlPlane")]}{.metadata.namespace}{"|"}{.metadata.name}{"\n"}{end}' \
    2>/dev/null || true
)

for item in "${legacy_kubeadm_clusters[@]}"; do
  [[ -z "${item}" ]] && continue
  ns="${item%%|*}"
  name="${item##*|}"
  echo "Deleting legacy kubeadm-based Cluster ${name} in namespace ${ns} before Talos apply" >&2
  kubectl delete cluster "${name}" -n "${ns}" --ignore-not-found=true || true
  kubectl wait --for=delete "cluster/${name}" -n "${ns}" --timeout=120s || true
done

kubectl apply -f /tmp/proxmox-credentials-secret.yaml

cat >"/tmp/proxmox-cluster.yaml" <<EOF
apiVersion: v1
kind: Namespace
metadata:
  name: ${CLUSTER_NAME}
---
apiVersion: cluster.x-k8s.io/v1beta2
kind: Cluster
metadata:
  name: ${CLUSTER_NAME}
  namespace: ${CLUSTER_NAME}
spec:
  clusterNetwork:
    pods:
      cidrBlocks: ["10.244.0.0/16"]
    services:
      cidrBlocks: ["10.96.0.0/12"]
  controlPlaneRef:
    apiGroup: controlplane.cluster.x-k8s.io
    kind: TalosControlPlane
    name: ${CLUSTER_NAME}-cp
  infrastructureRef:
    apiGroup: infrastructure.cluster.x-k8s.io
    kind: ProxmoxCluster
    name: ${CLUSTER_NAME}
---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxCluster
metadata:
  name: ${CLUSTER_NAME}
  namespace: ${CLUSTER_NAME}
spec:
  controlPlaneEndpoint:
    host: ${CONTROL_PLANE_ENDPOINT_IP}
    port: 6443
  credentialsRef:
    name: proxmox-secret
  allowedNodes:${allowed_nodes_yaml}
  dnsServers:
    - 1.1.1.1
    - 8.8.8.8
  ipv4Config:
    addresses:
      - ${PROXMOX_IPV4_RANGE_START}-${PROXMOX_IPV4_RANGE_END}
    prefix: ${PROXMOX_IPV4_PREFIX}
    gateway: ${PROXMOX_IPV4_GATEWAY}
EOF

cat >"/tmp/proxmox-controlplane.yaml" <<EOF
apiVersion: controlplane.cluster.x-k8s.io/v1alpha3
kind: TalosControlPlane
metadata:
  name: ${CLUSTER_NAME}-cp
  namespace: ${CLUSTER_NAME}
spec:
  version: ${KUBERNETES_VERSION}
  replicas: ${CONTROL_PLANE_MACHINE_COUNT}
  infrastructureTemplate:
    apiVersion: infrastructure.cluster.x-k8s.io/v1alpha1
    kind: ProxmoxMachineTemplate
    name: ${CLUSTER_NAME}-cp-template
  controlPlaneConfig:
    controlplane:
      generateType: controlplane
      talosVersion: ${TALOS_VERSION}
      strategicPatches:
        - |
            machine:
              certSANs:
                - ${CONTROL_PLANE_ENDPOINT_IP}
        - |
            machine:
              install:
                disk: ${TALOS_INSTALL_DISK}
        - |
            apiVersion: v1alpha1
            kind: ResolverConfig
            nameservers:${resolver_nameservers_lines}
        - |
            machine:
              nodeLabels:
                node-role.kubernetes.io/control-plane: "true"
                topology.kubernetes.io/region: ${REGION}
        - |
            apiVersion: v1alpha1
            kind: RegistryTLSConfig
            name: ${HARBOR_HOSTNAME}
            ca: |
${harbor_ca_cert_indented}
        - |
            apiVersion: v1alpha1
            kind: RegistryAuthConfig
            name: ${HARBOR_HOSTNAME}
            username: ${HARBOR_ADMIN_USERNAME}
            password: ${HARBOR_ADMIN_PASSWORD}${mirror_patches}
---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxMachineTemplate
metadata:
  name: ${CLUSTER_NAME}-cp-template
  namespace: ${CLUSTER_NAME}
spec:
  template:
    spec:
      sourceNode: ${PROXMOX_SOURCE_NODE}
      templateID: ${PROXMOX_TEMPLATE_CP}
      full: true
      numSockets: 1
      numCores: ${CONTROL_PLANE_CPU_CORES}
      memoryMiB: ${CONTROL_PLANE_MEMORY_MIB}
      disks:
        bootVolume:
          disk: scsi0
          sizeGb: ${CONTROL_PLANE_DISK_GIB}
      network:
        networkDevices:
          - name: net0
            bridge: vmbr0
            model: virtio
EOF

cat >"/tmp/proxmox-workers.yaml" <<EOF
apiVersion: cluster.x-k8s.io/v1beta2
kind: MachineDeployment
metadata:
  name: ${CLUSTER_NAME}-workers
  namespace: ${CLUSTER_NAME}
  annotations:
    # Enable Cluster Autoscaler (optional)
    cluster.x-k8s.io/cluster-api-autoscaler-node-group: "${AUTOSCALER_ENABLED}"
    cluster.x-k8s.io/cluster-api-autoscaler-node-group-name: "${CLUSTER_NAME}-workers"
    cluster.x-k8s.io/cluster-api-autoscaler-node-group-min-size: "${WORKER_MACHINE_MIN_COUNT}"
    cluster.x-k8s.io/cluster-api-autoscaler-node-group-max-size: "${WORKER_MACHINE_MAX_COUNT}"
spec:
  clusterName: ${CLUSTER_NAME}
  replicas: ${WORKER_MACHINE_COUNT}
  rollout:
    strategy:
      type: RollingUpdate
      rollingUpdate:
        maxSurge: 1
        maxUnavailable: 0
  selector:
    matchLabels:
      cluster.x-k8s.io/cluster-name: ${CLUSTER_NAME}
  template:
    metadata:
      labels:
        cluster.x-k8s.io/cluster-name: ${CLUSTER_NAME}
    spec:
      version: ${KUBERNETES_VERSION}
      clusterName: ${CLUSTER_NAME}
      bootstrap:
        configRef:
          apiGroup: bootstrap.cluster.x-k8s.io
          kind: TalosConfigTemplate
          name: ${CLUSTER_NAME}-worker-config
      infrastructureRef:
        apiGroup: infrastructure.cluster.x-k8s.io
        kind: ProxmoxMachineTemplate
        name: ${CLUSTER_NAME}-worker-template
---
apiVersion: bootstrap.cluster.x-k8s.io/v1alpha3
kind: TalosConfigTemplate
metadata:
  name: ${CLUSTER_NAME}-worker-config
  namespace: ${CLUSTER_NAME}
spec:
  template:
    spec:
      generateType: worker
      talosVersion: ${TALOS_VERSION}
      strategicPatches:
        - |
            machine:
              certSANs:
                - ${CONTROL_PLANE_ENDPOINT_IP}
        - |
            machine:
              install:
                disk: ${TALOS_INSTALL_DISK}
        - |
            apiVersion: v1alpha1
            kind: ResolverConfig
            nameservers:${resolver_nameservers_lines}
        - |
            machine:
              nodeLabels:
                topology.kubernetes.io/region: ${REGION}
        - |
            apiVersion: v1alpha1
            kind: RegistryTLSConfig
            name: ${HARBOR_HOSTNAME}
            ca: |
${harbor_ca_cert_indented}
        - |
            apiVersion: v1alpha1
            kind: RegistryAuthConfig
            name: ${HARBOR_HOSTNAME}
            username: ${HARBOR_ADMIN_USERNAME}
            password: ${HARBOR_ADMIN_PASSWORD}
${mirror_patches}
      configPatches:
        - op: add
          path: /machine/kubelet/extraArgs
          value:
            node-labels: "node-role=worker"
---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxMachineTemplate
metadata:
  name: ${CLUSTER_NAME}-worker-template
  namespace: ${CLUSTER_NAME}
spec:
  template:
    spec:
      sourceNode: ${PROXMOX_SOURCE_NODE}
      templateID: ${PROXMOX_TEMPLATE_WORKER}
      full: false
      numSockets: 1
      numCores: ${WORKER_CPU_CORES}
      memoryMiB: ${WORKER_MEMORY_MIB}
      disks:
        bootVolume:
          disk: scsi0
          sizeGb: ${WORKER_DISK_GIB}
      network:
        networkDevices:
          - name: net0
            bridge: vmbr0
            model: virtio
EOF

# Apply explicit Talos/CAPMOX manifests only. Do not fall back to kubeadm templates.
if kubectl apply --dry-run=server -f /tmp/proxmox-cluster.yaml \
  && kubectl apply --dry-run=server -f /tmp/proxmox-controlplane.yaml \
  && kubectl apply --dry-run=server -f /tmp/proxmox-workers.yaml; then
  kubectl apply -f /tmp/proxmox-cluster.yaml
  kubectl apply -f /tmp/proxmox-controlplane.yaml
  kubectl apply -f /tmp/proxmox-workers.yaml
  echo "Applied explicit Proxmox/Talos CAPI manifests."
else
  echo "Explicit manifests validation failed. Dumping manifests for debugging." >&2
  echo "----- /tmp/proxmox-cluster.yaml -----" >&2
  sed -n '1,220p' /tmp/proxmox-cluster.yaml >&2
  echo "----- /tmp/proxmox-controlplane.yaml -----" >&2
  sed -n '1,260p' /tmp/proxmox-controlplane.yaml >&2
  echo "----- /tmp/proxmox-workers.yaml -----" >&2
  sed -n '1,260p' /tmp/proxmox-workers.yaml >&2
  exit 1
fi

kubectl get cluster -A
kubectl get proxmoxcluster -A
