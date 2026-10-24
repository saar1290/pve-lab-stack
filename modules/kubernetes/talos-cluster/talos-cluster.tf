resource "local_file" "cluster_bundle" {
  content = templatefile("${path.module}/cluster-bundle.yaml.tpl", {
    cluster_name       = var.cluster_name
    gateway            = local.gateway
    dns_servers        = local.dns_servers
    pve_nodes          = local.pve_nodes
    pve_source_node    = local.pve_source_node
    api_server_address = var.api_server_address
    harbor_hostname    = local.harbor_hostname
    harbor_password    = local.harbor_password
    kubernetes_version = var.kubernetes_version
    talos_version      = var.talos_version
    vip_range          = var.vip_range
    vip_prefix         = var.vip_prefix
    ca_certificate     = local.ca_certificate
    cp_replicas        = var.cp_replicas
    cp_cores           = var.cp_cores
    cp_memory          = var.cp_memory
    cp_disk_size       = var.cp_disk_size
    cp_vmtmpl_id       = var.cp_vmtmpl_id
    worker_vmtmpl_id   = var.worker_vmtmpl_id
    worker_replicas    = var.worker_replicas
    worker_cores       = var.worker_cores
    worker_memory      = var.worker_memory
    worker_disk_size   = var.worker_disk_size
    region             = local.region
  })
  filename = "${path.root}/../../kubernetes/gitops/talos-lab/cluster-bundle.yaml"
}

resource "kubernetes_manifest" "talos_argocd_project" {
  manifest = yamldecode(<<-YAML
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: talos
  namespace: argocd
spec:
  sourceRepos:
    - "https://github.com/${var.github_username}/pve-lab-stack"
  destinations:
    - namespace: 'talos-system'
      name: 'management-cluster'
  clusterResourceWhitelist:
    - group: '*'
      kind: '*'
  namespaceResourceWhitelist:
    - group: '*'
      kind: '*'
YAML
  )

  depends_on = [local_file.cluster_bundle]
}

resource "kubernetes_manifest" "talos_argocd_application" {
  manifest = yamldecode(<<-YAML
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: talos-lab
  namespace: argocd
spec:
  project: talos
  source:
    repoURL: "https://github.com/${var.github_username}/pve-lab-stack"
    path: "kubernetes/gitops/talos-lab"
    targetRevision: HEAD
  destination:
    name: "management-cluster"
    namespace: "talos-system"
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
YAML
  )

  depends_on = [
    local_file.cluster_bundle,
    kubernetes_manifest.talos_argocd_project
  ]
}