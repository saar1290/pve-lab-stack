# output "vault_url" {
#   value = "https://${var.vault_hostname}"
# }

# output "argocd_url" {
#   value = "https://${var.argocd_hostname}"
# }

output "harbor_vm_admin_username" {
  value = "harbor"
}

output "harbor_admin" {
  value = "admin"
}

output "harbor_admin_password" {
  value = nonsensitive(random_password.admin_password.result)
}

output "harbor_url" {
  value = "https://${var.harbor_hostname}"
}

output "harbor_vm_ip" {
  value = proxmox_virtual_environment_vm.harbor_vm.ipv4_addresses[1][0]
}