# This file contains the output variables for the infrastructure module. These outputs are used to pass information from the infrastructure module to other modules, such as the Kubernetes bootstrap cluster module.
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

output "proxmox_ssh_public_key" {
  value = module.infra.proxmox_ssh_public_key
}

output "default_gateway" {
  value = module.infra.default_gateway
}

output "pve_nodes" {
  value = module.infra.pve_nodes
}

output "pve_ips" {
  value = module.infra.pve_ips
}

output "nameservers" {
  value = module.infra.nameservers
}

output "domain" {
  value = module.infra.domain
}

output "lxc_ubuntu_canonical_version" {
  value = module.infra.lxc_ubuntu_canonical_version
}

output "harbor_hostname" {
  value = module.infra.harbor_hostname
}