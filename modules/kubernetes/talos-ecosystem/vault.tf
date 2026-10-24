resource "local_file" "vault_initializer_job" {
  content = templatefile("${path.module}/vault/vault-init-job.yaml.tpl", {
    harbor_hostname = local.harbor_hostname
  })
  filename = "${path.root}/../../kubernetes/gitops/ecosystem/vault/vault-init-job.yaml"
}

resource "kubectl_manifest" "vault_argocd_application" {
  provider  = kubectl.argocd
  yaml_body = <<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: vault
  namespace: argocd
  annotations:
    argocd.argoproj.io/sync-wave: "3"
spec:
  project: ecosystem
  sources:
    - repoURL: 'https://helm.releases.hashicorp.com'
      chart: vault
      targetRevision: ${var.vault_version}
      helm:
        valueFiles:
        - "$values/kubernetes/gitops/ecosystem/vault/values.yaml"
        parameters:
        - name: "injector.certs.caBundle"
          value: "${base64encode(trimspace(file("${local.ssl_certs_dir}/ca.crt")))}"
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      targetRevision: HEAD
      ref: values
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      path: "kubernetes/gitops/ecosystem/vault/rbac.yaml"
      targetRevision: HEAD
    - repoURL: "https://github.com/${local.github_username}/pve-lab-stack"
      path: "kubernetes/gitops/ecosystem/vault/vault-init-job.yaml"
      targetRevision: HEAD
  destination:
    name: "${local.talos_cluster}"
    namespace: "vault"
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
YAML
}