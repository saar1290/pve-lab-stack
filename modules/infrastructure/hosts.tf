resource "terraform_data" "window_set_hosts" {
  triggers_replace = {
    proxmox_host         = var.proxmox_host
    pve_nodes            = join(",", local.pve_nodes)
    pve_ips              = join(",", local.pve_ips)
    harbor_hostname      = var.harbor_hostname
    harbor_ip            = var.harbor_ip
    dns_hostname         = "dns.${var.domain}"
    dns_ip               = var.dns_ip
    dns_ip               = var.dns_ip
    argocd_hostname      = var.argocd_hostname
    argocd_grpc_hostname = var.argocd_grpc_hostname
    management_hostname  = var.management_hostname
    management_ip        = var.management_ip
    talos_vip            = var.talos_vip
    talos_hostname       = var.talos_hostname
    argocd_ip            = var.argocd_ip
    domain               = var.domain
  }
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    working_dir = "${path.root}/.."
    command     = "& './scripts/services/add-hosts.ps1' -PROXMoxHost '${self.triggers_replace.proxmox_host}' -PVENodes '${self.triggers_replace.pve_nodes}' -PVEIPs '${self.triggers_replace.pve_ips}' -HarborHostname '${self.triggers_replace.harbor_hostname}' -HarborIP '${self.triggers_replace.harbor_ip}' -DnsHostname '${self.triggers_replace.dns_hostname}' -DnsIP '${self.triggers_replace.dns_ip}' -ArgoCDHostname '${self.triggers_replace.argocd_hostname}' -ArgoCDGrpcHostname '${self.triggers_replace.argocd_grpc_hostname}' -ManagementHostname '${self.triggers_replace.management_hostname}' -ManagementIP '${self.triggers_replace.management_ip}' -ArgoCDIP '${self.triggers_replace.argocd_ip}' -TalosVIP '${self.triggers_replace.talos_vip}' -TalosHostname '${self.triggers_replace.talos_hostname}' -Domain '${self.triggers_replace.domain}'"
  }

  depends_on = [
    terraform_data.import_ca_to_windows_trusted_root
  ]
}