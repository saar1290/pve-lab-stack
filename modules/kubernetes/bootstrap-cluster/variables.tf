locals {
  ssh_keys_dir = "${path.root}/../../ssh"
  vm_datastore = lookup(data.terraform_remote_state.infra.outputs, "vm_datastore", "")
  image_datastore = lookup(data.terraform_remote_state.infra.outputs, "image_datastore", "")
  pve_bootstrap_node = lookup(data.terraform_remote_state.infra.outputs, "pve_bootstrap_node", "")
  pve_nodes = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", [])
  pve_ips = lookup(data.terraform_remote_state.infra.outputs, "pve_ips", [])
  proxmox_host = lookup(data.terraform_remote_state.infra.outputs, "proxmox_host", "")
  proxmox_root_password = lookup(data.terraform_remote_state.infra.outputs, "proxmox_root_password", "")
  proxmox_ssh_key = file(pathexpand("~/.ssh/id_ed25519"))
}

variable "bootstrap_cluster_cpu_cores" {
  description = "Number of CPU cores for the bootstrap cluster VM template"
  type        = number
}

variable "bootstrap_cluster_memory_mb" {
  description = "Memory size in MB for the bootstrap cluster VM template"
  type        = number
}

variable "bootstrap_cluster_disk_size" {
  description = "Disk size for the bootstrap cluster VM template"
  type        = string
}

variable "vm_ubuntu_canonical_name" {
  description = "Canonical name of the Ubuntu cloud image to download for the bootstrap cluster VM template"
  type        = string
}

variable "kind_version" {
  description = "Version of kind to install on the bootstrap cluster VM"
  type        = string
}

variable "clusterctl_version" {
  description = "Version of clusterctl to install on the bootstrap cluster VM"
  type        = string
}

variable "helm_version" {
  description = "Version of Helm to install on the bootstrap cluster VM"
  type        = string
  default     = "v3.19.0"
}

variable "kind_cluster_ip" {
  description = "IP address for the kind cluster to be created on the bootstrap cluster VM"
  type        = string
}

variable "default_gateway" {
  description = "Default gateway for the bootstrap cluster VM"
  type        = string
}