locals {
  # docker_certs_dir        = pathexpand("~/.docker/certs.d/${var.harbor_hostname}:443")
  harbor_vm_name      = "harbor"
  pve_nodes           = ["pve-node1", "pve-node2", "pve-node3"]
  nodes_san_dns_names = [for node in local.pve_nodes : "${node}.${var.domain}"]
  iso_storage_pool    = "cephfs"
  # harbor_data_location    = pathexpand("~/harbor-data")
  # harbor_installation_dir = pathexpand("~/harbor")
  # default_admin_password  = "Harbor12345"
}

variable "proxmox_host" {
  description = "The Proxmox VE DNS name"
  type        = string
}

variable "ca_common_name" {
  description = "The common name for the CA certificate"
  type        = string
}

variable "organization" {
  description = "The organization for the CA certificate"
  type        = string
}

variable "organizational_unit" {
  description = "The organizational unit for the CA certificate"
  type        = string
}

variable "country" {
  description = "The country for the CA certificate"
  type        = string
}

variable "province" {
  description = "The province for the CA certificate"
  type        = string
}

variable "locality" {
  description = "The locality for the CA certificate"
  type        = string
}

variable "domain" {
  description = "The domain for the CA certificate"
  type        = string
}

# variable "cert_manager_version" {
#   description = "The cert-manager chart version"
#   type        = string
# }

# variable "vault_version" {
#   description = "The Vault chart version"
#   type        = string
# }

# variable "vault_hostname" {
#   description = "The Vault hostname"
#   type        = string
# }

# variable "harbor_version" {
#   description = "The Harbor installer version"
#   type        = string
# }

# variable "harbor_hostname" {
#   description = "The Harbor hostname"
#   type        = string
# }

# variable "harbor_port" {
#   description = "The Harbor port"
#   type        = number
# }

# variable "harbor_projects" {
#   description = "The Harbor projects name"
#   type        = list(string)
# }

# variable "argocd_version" {
#   description = "The ArgoCD chart version"
#   type        = string
# }

# variable "argocd_hostname" {
#   description = "The ArgoCD hostname"
#   type        = string
# }

# variable "argocd_grpc_hostname" {
#   description = "The ArgoCD gRPC hostname"
#   type        = string
# }

# variable "remote_repositories" {
#   description = "List of remote git repositories to sync with ArgoCD"
#   type = list(object({
#     provider     = string
#     endpoint     = string
#     project_name = string
#   }))
#   default = []
# }