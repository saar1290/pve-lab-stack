output "argocd_url" {
  description = "ArgoCD UI URL"
  value       = "https://${local.argocd_hostname}"
}

output "argocd_hostname" {
  description = "ArgoCD hostname"
  value       = local.argocd_hostname
}

output "vault_url" {
  description = "Vault UI URL"
  value       = "https://${local.vault_hostname}"
}

output "vault_hostname" {
  description = "Vault hostname"
  value       = local.vault_hostname
}

output "harbor_url" {
  description = "Harbor registry URL"
  value       = "https://${local.harbor_hostname}"
}

output "harbor_hostname" {
  description = "Harbor hostname"
  value       = local.harbor_hostname
}
