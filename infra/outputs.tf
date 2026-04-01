output "harbor_lxc_admin_username" {
  value = module.infra.harbor_lxc_admin_username
}

output "harbor_admin" {
  value = module.infra.harbor_admin
}

output "harbor_admin_password" {
  value = nonsensitive(module.infra.harbor_admin_password)
}

output "harbor_url" {
  value = module.infra.harbor_url
}

output "harbor_lxc_ip" {
  value = module.infra.harbor_lxc_ip
}

output "harbor_hostname" {
  value = module.infra.harbor_hostname
}

output "domain" {
  value = module.infra.domain
}

output "region" {
  value = module.infra.region
}

output "talos_nodes_nic" {
  value = module.infra.talos_nodes_nic
}

output "k8s_datastore" {
  value = module.infra.k8s_datastore
}

output "argocd_hostname" {
  value = module.infra.argocd_hostname
}

output "argocd_grpc_hostname" {
  value = module.infra.argocd_grpc_hostname
}

output "vault_hostname" {
  value = module.infra.vault_hostname
}

output "proxmox_host" {
  value = module.infra.proxmox_host
}

output "pve_ips" {
  value = module.infra.pve_ips
}

output "pve_nodes" {
  value = module.infra.pve_nodes
}

output "dns_ip" {
  value = module.infra.dns_ip
}