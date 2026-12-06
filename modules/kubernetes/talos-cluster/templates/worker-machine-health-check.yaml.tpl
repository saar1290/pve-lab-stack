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
