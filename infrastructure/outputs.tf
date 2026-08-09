output "vm_datastore" {
  value = module.infra.vm_datastore
}

output "image_datastore" {
  value = module.infra.image_datastore
}

output "pve_bootstrap_node" {
  value = module.infra.pve_bootstrap_node
}

output "proxmox_host" {
  value = module.infra.proxmox_host
}

output "proxmox_root_password" {
  value = module.infra.proxmox_root_password
}

output "proxmox_ssh_private_key" {
  value = module.infra.proxmox_ssh_private_key
}

output "pve_nodes" {
  value = module.infra.pve_nodes
}

output "pve_ips" {
  value = module.infra.pve_ips
}