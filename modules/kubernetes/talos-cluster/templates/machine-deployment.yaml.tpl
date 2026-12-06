# --- Worker node pool ---
apiVersion: cluster.x-k8s.io/v1beta2
kind: MachineDeployment
metadata:
  name: ${cluster_name}-worker
  namespace: talos-system
spec:
  clusterName: ${cluster_name}
  replicas: ${replicas}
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