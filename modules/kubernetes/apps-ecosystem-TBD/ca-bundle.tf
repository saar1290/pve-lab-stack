resource "kubernetes_config_map_v1" "lab_ca_bundle" {
  metadata {
    name      = "lab-ca-bundle"
    namespace = "argocd"
  }

  data = {
    "ca-bundle.crt" = file("../../ssl/ca.crt")
  }
}