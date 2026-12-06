output "vm_datastore" {
  description = "The datastore for VM disks"
  value       = var.vm_datastore
}

output "image_datastore" {
  description = "The datastore for VM images"
  value       = var.image_datastore
}

output "pve_bootstrap_node" {
  description = "The bootstrap node for the Proxmox VE cluster"
  value       = local.pve_nodes[0]
}

output "proxmox_host" {
  description = "The hostname or IP address of the Proxmox VE server"
  value       = var.proxmox_host
}

output "proxmox_root_password" {
  description = "The root password for the Proxmox VE server"
  value       = var.proxmox_root_password
}

output "pve_nodes" {
  description = "The list of Proxmox VE nodes"
  value       = local.pve_nodes
}

output "pve_ips" {
  description = "The IP addresses of the Proxmox VE nodes"
  value       = local.pve_ips
}

output "default_gateway" {
  description = "The default gateway for the Proxmox VE cluster"
  value       = var.default_gateway
}

output "nameservers" {
  description = "The list of DNS nameservers"
  value       = var.nameservers
}

output "dns_ip" {
  description = "The IP address of the DNS server"
  value       = var.dns_ip
}

output "domain" {
  description = "The domain for the Proxmox VE cluster"
  value       = var.domain
}

output "lxc_ubuntu_canonical_version" {
  description = "The version of the Ubuntu LXC template from Canonical"
  value       = var.lxc_ubuntu_canonical_version
}

output "harbor_hostname" {
  description = "The hostname for the Harbor service"
  value       = var.harbor_hostname
}

output "harbor_password" {
  description = "The password for the Harbor admin user"
  value       = random_password.admin_password.result
  sensitive   = true
}

output "region" {
  description = "The region for the Proxmox VE cluster"
  value       = var.region
}

output "k8s_datastore" {
  description = "The datastore for Kubernetes VMs"
  value       = var.vm_datastore
}

output "argocd_grpc_hostname" {
  description = "The hostname for the Argo CD gRPC service"
  value       = var.argocd_grpc_hostname
}

output "ha_enabled" {
  description = "Whether Proxmox HA is active (enable_ha, Ceph and more than one node). Read by the VM clone module."
  value       = local.ha_enabled
}