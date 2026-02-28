# output "harbor_url" {
#   value = "https://${var.harbor_hostname}:${var.harbor_port}"
# }

# output "vault_url" {
#   value = "https://${var.vault_hostname}"
# }

# output "argocd_url" {
#   value = "https://${var.argocd_hostname}"
# }

output "harbor_admin_username" {
  value = "harbor"
}

output "harbor_vm_ip" {
  value = proxmox_virtual_environment_vm.harbor_vm.ipv4_addresses
}