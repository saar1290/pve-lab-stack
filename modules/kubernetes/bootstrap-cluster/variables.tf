locals {
  pve_bootstrap_node      = lookup(data.terraform_remote_state.infra.outputs, "pve_bootstrap_node", "")
  pve_nodes               = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", [])
  pve_ips                 = lookup(data.terraform_remote_state.infra.outputs, "pve_ips", [])
  proxmox_host            = lookup(data.terraform_remote_state.infra.outputs, "proxmox_host", "")
  proxmox_root_password   = lookup(data.terraform_remote_state.infra.outputs, "proxmox_root_password", "")
  proxmox_ssh_private_key = lookup(data.terraform_remote_state.infra.outputs, "proxmox_ssh_private_key", "")
}

variable "bootstrap_cluster_template_vm_id" {
  description = "ID of the template VM to clone for the bootstrap cluster"
  type        = string
}