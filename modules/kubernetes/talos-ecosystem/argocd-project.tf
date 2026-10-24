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
    - "oci://${local.harbor_hostname}/ghcr-proxy/nginx/charts/nginx-gateway-fabric"
    - "https://helm.releases.hashicorp.com"
    - "https://charts.jetstack.io"
    - "https://github.com/kubernetes-sigs/gateway-api"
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