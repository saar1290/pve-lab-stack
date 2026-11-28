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
  credentialsRef:
    name: proxmox-credentials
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
    name: ${cluster_name}-cp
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
# --- VM template/sizing for control plane node(s) ---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxMachineTemplate
metadata:
  name: ${cluster_name}-cp
  namespace: talos-system
spec:
  template:
    spec:
      sourceNode: ${pve_source_node}
      templateID: ${cp_vmtmpl_id} # numeric VMID of the Talos VM template
      checks:
        skipCloudInitStatus: true
      metadataSettings:
        providerIDInjection: true
      numCores: ${cp_cores}
      memoryMiB: ${cp_memory}
      disks:
        bootVolume:
          disk: scsi0
          sizeGb: ${cp_disk_size}
      network:
        networkDevices:
          - bridge: vmbr0
            model: virtio
            name: net0
            defaultIPv4: true
---
# --- VM template/sizing for worker nodes ---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxMachineTemplate
metadata:
  name: ${cluster_name}-worker
  namespace: talos-system
spec:
  template:
    spec:
      sourceNode: ${pve_source_node}
      templateID: ${worker_vmtmpl_id} # numeric VMID of the Talos VM template
      checks:
        skipCloudInitStatus: true
      metadataSettings:
        providerIDInjection: true
      numCores: ${worker_cores}
      memoryMiB: ${worker_memory}
      disks:
        bootVolume:
          disk: scsi0
          sizeGb: ${worker_disk_size}
      network:
        networkDevices:
          - bridge: vmbr0
            model: virtio
            name: net0
            defaultIPv4: true
---
# --- Talos bootstrap config for workers ---
apiVersion: bootstrap.cluster.x-k8s.io/v1alpha3
kind: TalosConfigTemplate
metadata:
  name: ${cluster_name}-worker
  namespace: talos-system
spec:
  template:
    spec:
      generateType: worker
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
          name: ${cluster_name}-worker
      infrastructureRef:
        apiGroup: infrastructure.cluster.x-k8s.io
        kind: ProxmoxMachineTemplate
        name: ${cluster_name}-worker
