output "vm_datastore" {
  value = var.vm_datastore
}

output "image_datastore" {
  value = var.image_datastore
}

output "pve_bootstrap_node" {
  value = local.pve_nodes[0]
}

output "proxmox_host" {
  value = var.proxmox_host
}

output "proxmox_root_password" {
  value = var.proxmox_root_password
}

output "pve_nodes" {
  value = local.pve_nodes
}

output "pve_ips" {
  value = local.pve_ips
}

output "default_gateway" {
  value = var.default_gateway
}

output "nameservers" {
  value = var.nameservers
}

output "dns_ip" {
  value = var.dns_ip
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

output "harbor_password" {
  value     = random_password.admin_password.result
  sensitive = true
}

output "region" {
  value = var.region
}

output "k8s_datastore" {
  value = var.vm_datastore
}

output "argocd_grpc_hostname" {
  value = var.argocd_grpc_hostname
}