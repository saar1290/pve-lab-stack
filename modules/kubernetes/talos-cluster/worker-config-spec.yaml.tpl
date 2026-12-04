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
            ${indent(12, trimspace(ca_certificate))}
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
