resource "kubectl_manifest" "kube_vip_ip_pool" {
  yaml_body  = <<YAML
apiVersion: v1
kind: ConfigMap
metadata:
  name: kubevip
  namespace: kube-system
data:
  range-global: "${var.lb_ip_range}"
YAML
  depends_on = [null_resource.gateway_api_crds]
}