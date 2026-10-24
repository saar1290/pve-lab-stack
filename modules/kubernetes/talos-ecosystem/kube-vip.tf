resource "local_file" "kube_vip_cloud_controller_deployment" {
  content = templatefile("${path.module}/kube-vip/cloud-provider.yaml.tpl", {
    harbor_hostname                 = local.harbor_hostname
    kube_vip_cloud_provider_version = var.kube_vip_cloud_provider_version
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/kube-vip/deployment.yaml"
}

resource "local_file" "kube_vip_config" {
  content = templatefile("${path.module}/kube-vip/config.yaml.tpl", {
    lb_ip_range = var.lb_ip_range
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/kube-vip/config.yaml"
}

resource "local_file" "kube_vip_lb" {
  content = templatefile("${path.module}/kube-vip/load-balancer.yaml.tpl", {
    harbor_hostname  = local.harbor_hostname
    kube_vip_version = var.kube_vip_version
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/kube-vip/load-balancer.yaml"
}

resource "kubectl_manifest" "kube_vip_cloud_controller_argocd_application" {
  provider  = kubectl.argocd
  yaml_body = <<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: kube-vip
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: "0"
spec:
  project: ecosystem
  source:
    repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
    path: 'kubernetes/gitops/ecosystem/kube-vip'
    targetRevision: HEAD
  destination:
    name: "${local.talos_cluster}"
    namespace: kube-system
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
YAML

  depends_on = [
    local_file.kube_vip_cloud_controller_deployment,
    local_file.kube_vip_config,
    local_file.kube_vip_lb
  ]
}