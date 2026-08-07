resource "terraform_data" "window_set_hosts" {
  triggers_replace = {
    proxmox_host         = var.proxmox_host
    pve_nodes            = join(",", var.pve_nodes)
    pve_ips              = join(",", var.pve_ips)
    harbor_hostname      = var.harbor_hostname
    harbor_ip            = var.harbor_ip
    argocd_hostname      = var.argocd_hostname
    argocd_grpc_hostname = var.argocd_grpc_hostname
    vault_hostname       = var.vault_hostname
    ingress_ip           = var.ingress_ip
    domain               = var.domain
  }
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    working_dir = "${path.root}/.."
    command     = "& './scripts/services/add-hosts.ps1' -PROXMoxHost '${self.triggers_replace.proxmox_host}' -PVENodes '${self.triggers_replace.pve_nodes}' -PVEIPs '${self.triggers_replace.pve_ips}' -HarborHostname '${self.triggers_replace.harbor_hostname}' -HarborIP '${self.triggers_replace.harbor_ip}' -ArgoCDHostname '${self.triggers_replace.argocd_hostname}' -ArgoCDGrpcHostname '${self.triggers_replace.argocd_grpc_hostname}' -VaultHostname '${self.triggers_replace.vault_hostname}' -IngressIP '${self.triggers_replace.ingress_ip}' -Domain '${self.triggers_replace.domain}'"
  }

  depends_on = [
    terraform_data.import_ca_to_windows_trusted_root
  ]
}

# Set hostnames for entire services (Harbor, ArgoCD, Vault) in the host machine's /etc/hosts file to allow access to these services using their hostnames from the host machine
resource "terraform_data" "harbor_set_hostnames" {
  triggers_replace = {
    harbor_hostname      = var.harbor_hostname
    harbor_ip            = var.harbor_ip
    argocd_hostname      = var.argocd_hostname
    argocd_grpc_hostname = var.argocd_grpc_hostname
    vault_hostname       = var.vault_hostname
    ingress_ip           = var.ingress_ip
    domain               = var.domain
  }

  connection {
    type        = "ssh"
    user        = "root"
    host        = var.harbor_ip
    private_key = local.proxmox_ssh_private_key
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/services/set-hostnames.sh"
    destination = "/tmp/set-hostnames.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "chmod +x /tmp/set-hostnames.sh",
      "dos2unix /tmp/set-hostnames.sh",
      "/tmp/set-hostnames.sh ${self.triggers_replace.harbor_hostname} ${self.triggers_replace.harbor_ip} ${self.triggers_replace.argocd_hostname} ${self.triggers_replace.argocd_grpc_hostname} ${self.triggers_replace.vault_hostname} ${self.triggers_replace.ingress_ip} ${self.triggers_replace.domain}"
    ]
  }
  depends_on = [
    terraform_data.harbor_install,
    terraform_data.window_set_hosts
  ]
}