# nginx-gateway-fabric — the actual Gateway API controller.
# Claims the GatewayClass, processes HTTPRoutes, terminates TLS.
# kube-vip cloud provider assigns the LB IP; kube-vip DS ARP-announces it.
resource "helm_release" "nginx_gateway_fabric" {
  chart            = "nginx-gateway-fabric"
  name             = "nginx-gateway-fabric"
  version          = var.nginx_gateway_fabric_version
  namespace        = "nginx-gateway"
  repository       = "oci://ghcr.io/nginx/charts"
  create_namespace = true

  values = [
    <<-YAML
    service:
      annotations:
        kube-vip.io/loadbalancerIPs: "${var.ingress_ip}"
    image:
      repository: "${local.harbor_hostname}/ghcr-proxy/nginx/nginx-gateway-fabric"
    YAML
  ]

  depends_on = [
    null_resource.gateway_api_crds,
    null_resource.wait_kube_vip_ds,
    kubectl_manifest.kube_vip_cloud_controller_deployment,
  ]
}

resource "null_resource" "wait_ngf" {
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    command     = "kubectl rollout status deployment/nginx-gateway-fabric -n nginx-gateway --timeout=180s"
  }
  depends_on = [helm_release.nginx_gateway_fabric]
}