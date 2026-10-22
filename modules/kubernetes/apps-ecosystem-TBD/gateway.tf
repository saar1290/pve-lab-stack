# Provisioning Gateway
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
  gatewayClassName: nginx
  listeners:
  - name: https
    hostname: "*.${local.domain}"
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
    null_resource.wait_ngf,
  ]
}