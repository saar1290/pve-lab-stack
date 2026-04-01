output "harbor_admin_password" {
  description = "Harbor admin password"
  value       = random_password.admin_password.result
  sensitive   = true
}

output "harbor_hostname" {
  description = "Harbor hostname"
  value       = var.harbor_hostname
}

output "argocd_hostname" {
  description = "ArgoCD hostname"
  value       = var.argocd_hostname
}

output "argocd_grpc_hostname" {
  description = "ArgoCD gRPC hostname"
  value       = var.argocd_grpc_hostname
}

output "vault_hostname" {
  description = "Vault hostname"
  value       = var.vault_hostname
}

output "proxmox_host" {
  description = "The Proxmox VE DNS name"
  value       = var.proxmox_host
}

output "dns_ip" {
  description = "IP address of the internal dnsmasq DNS LXC"
  value       = var.dns_ip
}

output "pve_ips" {
  value = var.pve_ips
}

output "pve_nodes" {
  value = var.pve_nodes
}

output "domain" {
  description = "The domain for all cluster services"
  value       = var.domain
}

output "organization" {
  description = "Organization for TLS certificate subjects"
  value       = var.organization
}

output "organizational_unit" {
  description = "Organizational unit for TLS certificate subjects"
  value       = var.organizational_unit
}

output "country" {
  description = "Country for TLS certificate subjects"
  value       = var.country
}

output "province" {
  description = "Province for TLS certificate subjects"
  value       = var.province
}

output "locality" {
  description = "Locality for TLS certificate subjects"
  value       = var.locality
}

output "region" {
  description = "Region label for the Proxmox CSI driver topology"
  value       = var.region
}

output "k8s_datastore" {
  description = "The Proxmox VE datastore for Kubernetes persistent volumes"
  value       = var.vm_datastore
}

output "harbor_lxc_admin_username" {
  value = "root"
}

output "harbor_admin" {
  value = "admin"
}

output "harbor_url" {
  value = "https://${var.harbor_hostname}"
}

output "harbor_lxc_ip" {
  value = var.harbor_ip
}

output "argocd_url" {
  value = "https://${var.argocd_hostname}"
}

output "talos_nodes_nic" {
  value = [for iface in proxmox_virtual_environment_vm.talos_control_plane_vm[0].network_interface_names : iface if can(regex("^.*(ens|enp|eth).*", iface))][0]
}