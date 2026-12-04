# ============================================================
# Talos cluster on Proxmox via Cluster API (CAPMOX + CABPT/CACPPT) + kube-vip VIP
# ============================================================
# --- Top-level Cluster object ---
# A reference name for the Talos cluster

apiVersion: cluster.x-k8s.io/v1beta2
kind: Cluster
metadata:
  name: ${cluster_name}
  namespace: talos-system
spec:
  clusterNetwork:
    pods:
      cidrBlocks: ["10.244.0.0/16"]
    services:
      cidrBlocks: ["10.96.0.0/12"]
  controlPlaneRef:
    apiGroup: controlplane.cluster.x-k8s.io
    kind: TalosControlPlane
    name: ${cluster_name}-cp
  infrastructureRef:
    apiGroup: infrastructure.cluster.x-k8s.io
    kind: ProxmoxCluster
    name: ${cluster_name}
---
# --- Proxmox infrastructure for the cluster ---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxCluster
metadata:
  name: ${cluster_name}
  namespace: talos-system
spec:
  controlPlaneEndpoint:
    host: "${api_server_address}" # the kube-vip IP, NOT a node IP
    port: 6443
  ipv4Config:
    addresses:
      - "${vip_range}" # node IPs, separate from VIP
    prefix: ${vip_prefix}
    gateway: ${gateway}
  dnsServers: ${jsonencode(dns_servers)}
  allowedNodes: ${jsonencode(pve_nodes)}
---
# --- Control plane: kube-vip injected via config patch ---
apiVersion: controlplane.cluster.x-k8s.io/v1alpha3
kind: TalosControlPlane
metadata:
  name: ${cluster_name}-cp
  namespace: talos-system
spec:
  version: ${kubernetes_version}
  replicas: ${cp_replicas}
  infrastructureTemplate:
    apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
    kind: ProxmoxMachineTemplate
    name: ${cp_machine_tmpl_name}
    namespace: talos-system
  controlPlaneConfig:
    controlplane:
      generateType: controlplane
      talosVersion: ${talos_version}
      strategicPatches:
        - |
            machine:
              install:
                disk: /dev/sda
        - | 
            apiVersion: v1alpha1
            kind: KubeNodeConfig
            labels:
              topology.kubernetes.io/region: ${region}
        - |
            apiVersion: v1alpha1
            kind: RegistryTLSConfig
            name: ${harbor_hostname}
            ca: |
              ${indent(14, trimspace(ca_certificate))}
        - |
            apiVersion: v1alpha1
            kind: RegistryAuthConfig
            name: ${harbor_hostname}
            username: admin
            password: "<path:../secrets/talos-lab.enc.yaml#harbor_password>"
        - |
            apiVersion: v1alpha1
            kind: KubeletConfig
            extraArgs:
              cloud-provider: external
        - |
            apiVersion: v1alpha1
            kind: KubeTalosAPIAccessConfig
            allowedRoles:
              - os:reader
            allowedKubernetesNamespaces:
              - kube-system
        - |
            cluster:
              externalCloudProvider:
                enabled: true
                manifests:
                  - https://raw.githubusercontent.com/siderolabs/talos-cloud-controller-manager/v1.14.0/docs/deploy/cloud-controller-manager.yml
        - |
            apiVersion: v1alpha1
            kind: KubeFlannelCNIConfig
            kubeNetworkPoliciesEnabled: true
        - |
            machine:
              network:
                interfaces:
                  - interface: eth0
                    dhcp: false
                    vip:
                      ip: "${api_server_address}" # same VIP as controlPlaneEndpoint above
---
# The three templates below are immutable in Cluster API. Their names end in a
# hash of their content, so any change creates a new template under a new name
# and CAPI rolls the machines onto it. The specs live in *-spec.yaml.tpl.
# --- VM template/sizing for control plane node(s) ---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxMachineTemplate
metadata:
  name: ${cp_machine_tmpl_name}
  namespace: talos-system
spec:
  ${indent(2, cp_machine_spec)}
---
# --- VM template/sizing for worker nodes ---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxMachineTemplate
metadata:
  name: ${worker_machine_tmpl_name}
  namespace: talos-system
spec:
  ${indent(2, worker_machine_spec)}
---
# --- Talos bootstrap config for workers ---
apiVersion: bootstrap.cluster.x-k8s.io/v1alpha3
kind: TalosConfigTemplate
metadata:
  name: ${worker_config_tmpl_name}
  namespace: talos-system
spec:
  ${indent(2, worker_config_spec)}
---
# --- Worker node pool ---
apiVersion: cluster.x-k8s.io/v1beta2
kind: MachineDeployment
metadata:
  name: ${cluster_name}-worker
  namespace: talos-system
spec:
  clusterName: ${cluster_name}
  replicas: ${worker_replicas}
  selector:
    matchLabels: {}
  template:
    spec:
      clusterName: ${cluster_name}
      version: ${kubernetes_version}
      bootstrap:
        configRef:
          apiGroup: bootstrap.cluster.x-k8s.io
          kind: TalosConfigTemplate
          name: ${worker_config_tmpl_name}
      infrastructureRef:
        apiGroup: infrastructure.cluster.x-k8s.io
        kind: ProxmoxMachineTemplate
        name: ${worker_machine_tmpl_name}
---
# --- Replace machines whose node is gone (e.g. a PVE node died) ---
# Control plane: TalosControlPlane removes the dead etcd member and creates a
# new node elsewhere. It only remediates while etcd still has quorum.
apiVersion: cluster.x-k8s.io/v1beta2
kind: MachineHealthCheck
metadata:
  name: ${cluster_name}-cp
  namespace: talos-system
spec:
  clusterName: ${cluster_name}
  selector:
    matchLabels:
      cluster.x-k8s.io/control-plane: ""
  checks:
    nodeStartupTimeoutSeconds: 1200
    unhealthyNodeConditions:
      - type: Ready
        status: Unknown
        timeoutSeconds: 300
      - type: Ready
        status: "False"
        timeoutSeconds: 300
  remediation:
    triggerIf:
      unhealthyLessThanOrEqualTo: 1 # never remediate more than one CP node at a time
---
apiVersion: cluster.x-k8s.io/v1beta2
kind: MachineHealthCheck
metadata:
  name: ${cluster_name}-worker
  namespace: talos-system
spec:
  clusterName: ${cluster_name}
  selector:
    matchLabels:
      cluster.x-k8s.io/deployment-name: ${cluster_name}-worker
  checks:
    nodeStartupTimeoutSeconds: 1200
    unhealthyNodeConditions:
      - type: Ready
        status: Unknown
        timeoutSeconds: 300
      - type: Ready
        status: "False"
        timeoutSeconds: 300
  remediation:
    triggerIf:
      unhealthyLessThanOrEqualTo: 40%
