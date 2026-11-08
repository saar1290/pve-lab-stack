resource "local_file" "metallb_values" {
  content = templatefile("${path.module}/metallb/values.yaml.tpl", {
    harbor_hostname = local.harbor_hostname
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/metallb/values.yaml"
}

resource "local_file" "metallb_ip_pool" {
  content = templatefile("${path.module}/metallb/ip-pool.yaml.tpl", {
    lb_ip_range = var.lb_ip_range
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/metallb/ip-pool.yaml"
}

resource "kubectl_manifest" "metallb_argocd_application" {
  provider  = kubectl.argocd
  yaml_body = <<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: metallb
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: "0"
spec:
  project: ecosystem
  sources:
    - repoURL: "https://metallb.github.io/metallb"
      chart: metallb
      targetRevision: ${var.metallb_version}
      helm:
        valueFiles:
        - "$values/kubernetes/gitops/ecosystem/metallb/values.yaml"
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      targetRevision: HEAD
      ref: values
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      path: "kubernetes/gitops/ecosystem/metallb"
      targetRevision: HEAD
  destination:
    name: "${local.talos_cluster}"
    namespace: metallb-system
  syncPolicy:
    managedNamespaceMetadata:
      labels:
        pod-security.kubernetes.io/enforce: privileged
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
YAML

  depends_on = [
    local_file.metallb_values,
    local_file.metallb_ip_pool
  ]
}