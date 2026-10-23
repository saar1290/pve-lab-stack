resource "kubernetes_manifest" "ecosystem_project" {
  manifest = yamlencode(<<-YAML
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: ecosystem
  namespace: argocd
spec:
  description: "Ecosystem project for ArgoCD"
  sourceRepos:
    - "https://github.com/${local.github_username}/pve-lab-stack"
  destinations:
    - namespace: "*"
      server: "*"
  clusterResourceWhitelist:
    - group: '*'
      kind: '*'
  namespaceResourceWhitelist:
    - group: '*'
      kind: '*'
YAML
  )
}