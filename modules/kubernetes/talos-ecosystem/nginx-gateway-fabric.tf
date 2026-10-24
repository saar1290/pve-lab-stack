# nginx-gateway-fabric — the actual Gateway API controller.
# Claims the GatewayClass, processes HTTPRoutes, terminates TLS.
# kube-vip cloud provider assigns the LB IP; kube-vip DS ARP-announces it.
resource "local_file" "nginx_gateway_fabric_values" {
  content = templatefile("${path.module}/nginx-gateway-fabric/values.yaml.tpl", {
    ingress_ip      = var.ingress_ip
    harbor_hostname = local.harbor_hostname
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/nginx-gateway-fabric/values.yaml"
}

resource "local_file" "gateway" {
  content = templatefile("${path.module}/nginx-gateway-fabric/gateway.yaml.tpl", {
    domain = local.domain
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/nginx-gateway-fabric/gateway.yaml"
}

resource "kubectl_manifest" "nginx_gateway_fabric_argocd_application" {
  provider  = kubectl.argocd
  yaml_body = <<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: nginx-gateway-fabric
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: "0"
spec:
  project: ecosystem
  sources:
    - repoURL: "ghcr.io/nginx/charts"
      chart: nginx-gateway-fabric
      targetRevision: ${var.nginx_gateway_fabric_version}
      helm:
        valueFiles:
        - "$values/kubernetes/gitops/ecosystem/nginx-gateway-fabric/values.yaml"
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      targetRevision: HEAD
      ref: values
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      path: "kubernetes/gitops/ecosystem/nginx-gateway-fabric"
      targetRevision: HEAD
    - repoURL: "https://github.com/kubernetes-sigs/gateway-api"
      path: "config/crd"
      targetRevision: HEAD
      kustomize:
        components:
          - kustomization.yaml
    - repoURL: "https://github.com/nginx/nginx-gateway-fabric"
      path: "config/crd"
      targetRevision: HEAD
      kustomize:
        components:
          - kustomization.yaml
  destination:
    name: "${local.talos_cluster}"
    namespace: "nginx-gateway-fabric"
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - ServerSideApply=true
      - CreateNamespace=true
YAML

  depends_on = [
    local_file.nginx_gateway_fabric_values,
    local_file.gateway
  ]
}