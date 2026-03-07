# Install Gateway API CRDs
resource "null_resource" "gateway_api_crds" {
  provisioner "local-exec" {
    interpreter = [ "PowerShell", "-Command" ]
    command = "until kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.0.0/standard-install.yaml 2>/dev/null; do sleep 5 && echo 'Waiting for Gateway API CRDs to be applied...'; done"
  }

  depends_on = [
    null_resource.rke2_kubeconfig,
    null_resource.kubeconfig_update
  ]
}

# Register kube-vip GatewayClass
resource "kubectl_manifest" "kube_vip_gateway_class" {
  yaml_body = <<YAML
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: kube-vip
spec:
  controllerName: kube-vip.io/kube-vip
YAML
  depends_on = [
    null_resource.gateway_api_crds,
  ]
}

# Provisioning Gateway API for kind cluster
resource "kubectl_manifest" "global_gateway" {
  yaml_body = <<YAML
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: global-gateway
  namespace: kube-system
  annotations:
    cert-manager.io/cluster-issuer: ca-issuer
spec:
  gatewayClassName: kube-vip
  listeners:
  - name: https
    hostname: "*.${var.domain}"
    protocol: HTTPS
    port: 443
    tls:
      mode: Terminate
      certificateRefs:
      - name: global-tls-cert
        kind: Secret
    allowedRoutes:
      namespaces:
        from: All
YAML
  depends_on = [
    kubectl_manifest.kube_vip_gateway_class,
    null_resource.rke2_kubeconfig,
    null_resource.kubeconfig_update
  ]
}