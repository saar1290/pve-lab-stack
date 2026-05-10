# Provision Argocd via Helm
resource "helm_release" "argocd" {
  chart            = "argo-cd"
  name             = "argocd"
  version          = var.argocd_version
  namespace        = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  create_namespace = true
  values = [
    file("${path.module}/argocd/values.yaml")
  ]
  set = [
    {
      name  = "server.httproute.hostnames[0]"
      value = local.argocd_hostname
    },
    {      
      name  = "server.grpcroute.hostnames[0]"
      value = local.argocd_grpc_hostname
    },
    {
      name = "global.domain"
      value = local.argocd_hostname
    },
    {
      name = "global.image.repository"
      value = "${local.harbor_hostname}/quay-proxy/argoproj/argocd"
    },
    {
      name = "redis-ha.image.repository"
      value = "${local.harbor_hostname}/ecr-proxy/docker/library/redis"
    },
    {
      name = "redis-ha.haProxy.image.repository"
      value = "${local.harbor_hostname}/ecr-proxy/docker/library/haproxy"
    },
    {
      name = "configs.cm.oidc.config.issuer"
      value = "https://${local.vault_hostname}/v1/identity/oidc/provider/vault"
    }
  ]
  depends_on = [
    helm_release.proxmox_csi,
    helm_release.cert_manager,
    helm_release.vault
  ]
}