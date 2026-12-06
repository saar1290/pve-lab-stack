variable "cluster_name" {
  type        = string
  description = "The name of the Kubernetes cluster"
}

variable "api_server_address" {
  type        = string
  description = "The address of the Kubernetes API server"
}

variable "kubernetes_version" {
  type        = string
  description = "The version of Kubernetes to deploy"
}

variable "vip_range" {
  type        = string
  description = "The range of VIP addresses for the Kubernetes cluster"
}

variable "vip_prefix" {
  type        = number
  description = "The prefix for VIP addresses in the Kubernetes cluster"
}

variable "talos_version" {
  type        = string
  description = "The version of Talos to deploy in the Kubernetes cluster"
}

variable "control_plane" {
  type = object({
    cores     = number
    memory    = number
    disk_size = number
    datastore = string
    replicas  = number
    vmtmpl_id = number
  })
}

variable "worker" {
  type = object({
    cores     = number
    memory    = number
    disk_size = number
    replicas  = number
    vmtmpl_id = number
  })
}

variable "github_username" {
  type        = string
  description = "The GitHub username for the repository"
}

variable "dns_servers" {
  type        = list(string)
  description = "The list of DNS servers for the Kubernetes cluster"
}

variable "sops_age_public_key" {
  type        = string
  description = "age public key (age1...) that SOPS encrypts the GitOps secrets for; written to the repo-root .sops.yaml"

  validation {
    condition     = startswith(var.sops_age_public_key, "age1")
    error_message = "sops_age_public_key must be an age public key starting with \"age1\" (never the AGE-SECRET-KEY private key)."
  }
}