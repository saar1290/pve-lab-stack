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
