locals {
  pve_bootstrap_node    = lookup(data.terraform_remote_state.infra.outputs, "pve_bootstrap_node", "")
  pve_nodes             = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", [])
  pve_ips               = lookup(data.terraform_remote_state.infra.outputs, "pve_ips", [])
  proxmox_host          = lookup(data.terraform_remote_state.infra.outputs, "proxmox_host", "")
  proxmox_root_password = lookup(data.terraform_remote_state.infra.outputs, "proxmox_root_password", "")
  # Set by the infrastructure root: true only with enable_ha, Ceph and more than one node.
  ha_enabled = lookup(data.terraform_remote_state.infra.outputs, "ha_enabled", false)
}