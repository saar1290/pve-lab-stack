# The three templates below are immutable in Cluster API. Their names end in a
# hash of their content, so any change creates a new template under a new name
# and CAPI rolls the machines onto it. The specs live in *-spec.yaml.tpl.
# --- VM template/sizing for control plane node(s) ---
apiVersion: infrastructure.cluster.x-k8s.io/v1alpha2
kind: ProxmoxMachineTemplate
metadata:
  name: ${tmpl_name}
  namespace: talos-system
spec:
  ${indent(2, machine_spec)}
