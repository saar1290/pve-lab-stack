provider "kubernetes" {
  config_context = "kind-argocd"
  config_path    = "${pathexpand("~/.kube/config.yaml")}"
}