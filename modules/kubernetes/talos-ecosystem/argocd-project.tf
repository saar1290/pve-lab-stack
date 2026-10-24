resource "kubernetes_manifest" "ecosystem_project" {
  provider = kubernetes.argocd
  manifest = yamldecode(<<-YAML
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: ecosystem
  namespace: argocd
spec:
  description: "Ecosystem project for ArgoCD"
  sourceRepos:
    - "https://github.com/${local.github_username}/pve-lab-stack"
    - "ghcr.io/sergelogvinov/charts"
    - "ghcr.io/nginx/charts"
    - "https://helm.releases.hashicorp.com"
    - "https://charts.jetstack.io"
    - "https://github.com/kubernetes-sigs/gateway-api"
    - "https://github.com/nginx/nginx-gateway-fabric"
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