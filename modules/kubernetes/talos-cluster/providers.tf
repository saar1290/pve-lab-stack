provider "kubernetes" {
  config_context = "argocd-cluster"
  config_path    = "${pathexpand("~/.kube/config.yaml")}"
}