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
      value = var.argocd_hostname
    }
  ]
  depends_on = [
    helm_release.proxmox_csi,
    helm_release.cert_manager,
    null_resource.rke2_cluster_health_check,
    # helm_release.vault
  ]
}