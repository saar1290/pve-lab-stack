# --- Talos CP config --- #
apiVersion: controlplane.cluster.x-k8s.io/v1alpha3
kind: TalosControlPlane
metadata:
  name: ${cluster_name}-cp
  namespace: talos-system
spec:
  version: ${kubernetes_version}
  replicas: ${replicas}
  infrastructureTemplate:
    apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
    kind: ProxmoxMachineTemplate
    name: ${tmpl_name}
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