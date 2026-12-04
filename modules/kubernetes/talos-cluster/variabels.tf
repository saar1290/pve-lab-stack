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

variable "cp_replicas" {
  type        = number
  description = "The number of control plane node replicas"
}

variable "cp_cores" {
  type        = number
  description = "The number of CPU cores for the control plane nodes"
}

variable "cp_memory" {
  type        = number
  description = "The amount of memory (in MB) for the control plane nodes"
}

variable "cp_disk_size" {
  type        = number
  description = "The disk size (in GB) for the control plane nodes"
}

variable "cp_datastore" {
  type        = string
  default     = "local-lvm"
  description = "Proxmox storage for the control plane disks. Local storage keeps etcd's disk writes off Ceph (etcd already keeps its own copies). Must exist on every node in allowedNodes."
}

variable "cp_vmtmpl_id" {
  type        = number
  description = "The ID of the VM template for the control plane nodes"
}

variable "worker_replicas" {
  type        = number
  description = "The number of worker node replicas"
}

variable "worker_cores" {
  type        = number
  description = "The number of CPU cores for the worker nodes"
}

variable "worker_memory" {
  type        = number
  description = "The amount of memory (in MB) for the worker nodes"
}

variable "worker_disk_size" {
  type        = number
  description = "The disk size (in GB) for the worker nodes"
}

variable "worker_vmtmpl_id" {
  type        = number
  description = "The ID of the VM template for the worker nodes"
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