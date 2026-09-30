output "vm_datastore" {
  value = var.vm_datastore
}

output "image_datastore" {
  value = var.image_datastore
}

output "pve_bootstrap_node" {
  value = var.pve_nodes[0]
}

output "proxmox_host" {
  value = var.proxmox_host
}

output "proxmox_root_password" {
  value = var.proxmox_root_password
}

output "proxmox_ssh_private_key" {
  value = local.proxmox_ssh_private_key
}

output "proxmox_ssh_public_key" {
  value = local.proxmox_ssh_public_key
}

output "pve_nodes" {
  value = var.pve_nodes
}

output "pve_ips" {
  value = var.pve_ips
}

output "default_gateway" {
  value = var.default_gateway
}

output "nameservers" {
  value = var.nameservers
}

output "domain" {
  value = var.domain
}

output "lxc_ubuntu_canonical_version" {
  value = var.lxc_ubuntu_canonical_version
}

output "harbor_hostname" {
  value = var.harbor_hostname
}