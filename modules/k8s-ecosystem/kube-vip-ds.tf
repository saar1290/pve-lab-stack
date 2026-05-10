# This file provisions the kube-vip DaemonSet, which ARP-announces the VIP on all control-plane nodes.
resource "kubectl_manifest" "kube_vip_ds" {
  yaml_body = <<YAML
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: kube-vip-lb
  namespace: kube-system
  labels:
    app: kube-vip-lb
spec:
  selector:
    matchLabels:
      app: kube-vip-lb
  template:
    metadata:
      labels:
        app: kube-vip-lb
    spec:
      serviceAccountName: kube-vip
      hostNetwork: true
      containers:
        - name: kube-vip-lb
          image: "${local.harbor_hostname}/ghcr-proxy/kube-vip/kube-vip:${var.kube_vip_version}"
          args:
            - manager
          env:
            - name: vip_arp
              value: "true"
            - name: vip_interface
              value: "${data.terraform_remote_state.infra.outputs.talos_nodes_nic}"
            - name: svc_enable
              value: "true"
            - name: svc_election
              value: "true"
          securityContext:
            capabilities:
              add:
                - NET_ADMIN
                - NET_RAW
      tolerations:
        - effect: NoSchedule
          key: node-role.kubernetes.io/control-plane
          operator: Exists
        - effect: NoSchedule
          key: node-role.kubernetes.io/master
          operator: Exists
YAML
  depends_on = [
    kubectl_manifest.kube_vip_ds_sa,
    kubectl_manifest.kube_vip_ds_cr,
    kubectl_manifest.kube_vip_ds_crb,
    kubectl_manifest.kube_vip_ip_pool,
    kubectl_manifest.kube_vip_cloud_controller_deployment,
  ]
}

resource "null_resource" "wait_kube_vip_ds" {
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "kubectl rollout status daemonset/kube-vip-lb -n kube-system --timeout=120s"
  }
  depends_on = [kubectl_manifest.kube_vip_ds]
}