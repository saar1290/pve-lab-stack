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