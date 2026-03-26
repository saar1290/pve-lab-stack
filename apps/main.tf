# Stage 2: K8s ecosystem
# Run AFTER pve-lab-stack (infra stage) is fully applied and RKE2 post-provisioning
# components (coredns, metrics-server, nginx, etc.) are ready.
#
# CA credentials are read from the infra state file — no manual copy needed.

data "terraform_remote_state" "infra" {
  backend = "local"
  config = {
    path = "../infra/terraform.tfstate"
  }
}

module "k8s" {
  source = "../modules/apps"
  
  # Proxmox
  proxmox_host = lookup(data.terraform_remote_state.infra.outputs, "proxmox_host", "")

  # PKI subjects (must match infra stage)
  organization        = lookup(data.terraform_remote_state.infra.outputs, "organization", "")
  organizational_unit = lookup(data.terraform_remote_state.infra.outputs, "organizational_unit", "")
  country             = lookup(data.terraform_remote_state.infra.outputs, "country", "")
  province            = lookup(data.terraform_remote_state.infra.outputs, "province", "")
  locality            = lookup(data.terraform_remote_state.infra.outputs, "locality", "")
  domain              = lookup(data.terraform_remote_state.infra.outputs, "domain", "")
  region              = lookup(data.terraform_remote_state.infra.outputs, "region", "")

  # Storage
  k8s_datastore = lookup(data.terraform_remote_state.infra.outputs, "k8s_datastore", "")

  # Networking
  kube_vip_version                = "v1.0.4"
  kube_vip_cloud_provider_version = "v0.0.10"
  nginx_gateway_fabric_version    = "1.6.0"
  lb_ip_range                     = "10.0.0.200-10.0.0.210"
  ingress_ip                      = "10.0.0.200"

  # Harbor
  harbor_hostname = lookup(data.terraform_remote_state.infra.outputs, "harbor_hostname", "")

  # cert-manager
  cert_manager_version = "v1.20.0"

  # ArgoCD
  argocd_version       = "9.3.5"
  argocd_hostname      = lookup(data.terraform_remote_state.infra.outputs, "argocd_hostname", "")
  argocd_grpc_hostname = lookup(data.terraform_remote_state.infra.outputs, "argocd_grpc_hostname", "")

  # Vault
  vault_hostname = lookup(data.terraform_remote_state.infra.outputs, "vault_hostname", "")
}
