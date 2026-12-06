# --- Talos bootstrap config for workers ---
apiVersion: bootstrap.cluster.x-k8s.io/v1alpha3
kind: TalosConfigTemplate
metadata:
  name: ${config_tmpl_name}
  namespace: talos-system
spec:
  ${indent(2, config_spec)}