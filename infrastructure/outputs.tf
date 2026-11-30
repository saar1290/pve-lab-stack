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
  value     = module.infra.proxmox_root_password
  sensitive = true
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

output "dns_ip" {
  value = module.infra.dns_ip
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

output "harbor_password" {
  value     = module.infra.harbor_password
  sensitive = true
}

output "region" {
  value = module.infra.region
}

output "k8s_datastore" {
  value = module.infra.k8s_datastore
}

output "argocd_grpc_hostname" {
  value = module.infra.argocd_grpc_hostname
}

output "ha_enabled" {
  value = module.infra.ha_enabled
}