output "notes" {
  description = "Post-deployment notes"
  value       = <<-EOT

    ========================================
     K8s Ecosystem — Deployment Complete
    ========================================

    ENDPOINTS
    ---------
    Harbor  : ${module.k8s_ecosystem.harbor_url}
    ArgoCD  : ${module.k8s_ecosystem.argocd_url}
    Vault   : ${module.k8s_ecosystem.vault_url}

    CREDENTIALS
    -----------
    Harbor admin password:
      cd pve-lab-stack\infra && terraform output -raw harbor_admin_password

    ArgoCD admin password:
      kubectl get secret argocd-initial-admin-secret -n argocd -o jsonpath='{.data.password}' | base64 -d

    Vault root token:
      kubectl get secret vault-init-output -n vault -o json | jq -r '.data."init.json"' | base64 -d | jq -r '.root_token'

    VAULT CLI SETUP (PowerShell)
    ----------------------------
    Run once to configure the Vault CLI permanently:

      [System.Environment]::SetEnvironmentVariable("VAULT_ADDR", "${module.k8s_ecosystem.vault_url}", "User")
      $b64 = kubectl get secret vault-init-output -n vault -o json | jq -r '.data.\"init.json\"'
      Set-Content "$env:TEMP\b64tmp" -Value $b64 -NoNewline -Encoding ascii
      $env:VAULT_TOKEN = base64 -d "$env:TEMP\b64tmp" | jq -r '.root_token'
      [System.Environment]::SetEnvironmentVariable("VAULT_TOKEN", $env:VAULT_TOKEN, "User")
      $env:VAULT_ADDR  = "${module.k8s_ecosystem.vault_url}"
      Remove-Item "$env:TEMP\b64tmp"
      vault status

    ========================================
  EOT
}
