module "lab-stack" {
  source              = "./iaac"
  proxmox_host        = "prox.lab.local"
  domain              = "lab.local"
  ca_common_name      = "lab-ca"
  organization        = "Saar Lab"
  organizational_unit = "DevOps"
  country             = "IL"
  province            = "Haifa"
  locality            = "Israel"
  # harbor_version              = "v2.14.2"
  # harbor_hostname             = "harbor.saar-lab.local"
  # harbor_port                 = 8443
  # cert_manager_version = "v1.19.2"
  # vault_version        = "0.32.0"
  # vault_hostname       = "vault.saar-lab.local"
  # argocd_version       = "9.3.5"
  # argocd_hostname      = "argocd.saar-lab.local"
  # argocd_grpc_hostname = "argocd-grpc.saar-lab.local"
  # harbor_projects      = ["eco-system"]
  # remote_repositories = [
  #   {
  #     provider     = "docker-hub"
  #     endpoint     = "https://hub.docker.com"
  #     project_name = "docker-proxy"
  #   },
  #   {
  #     provider     = "docker-registry"
  #     endpoint     = "https://quay.io"
  #     project_name = "quay-proxy"
  #   }
  # ]
}