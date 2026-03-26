resource "null_resource" "window_set_hosts" {
  triggers = {
    proxmox_host         = var.proxmox_host
    pve_nodes            = join(",", var.pve_nodes)
    pve_ips              = join(",", var.pve_ips)
    harbor_hostname      = var.harbor_hostname
    harbor_ip            = var.harbor_ip
    # rke2_nodes           = join(",", var.rke2_node_names)
    # rke2_ips             = join(",", var.rke2_node_ips)
    talos_control_plane_names = join(",", var.talos_control_plane_names)
    talos_control_plane_ips   = join(",", var.talos_control_plane_ips)
    argocd_hostname      = var.argocd_hostname
    argocd_grpc_hostname = var.argocd_grpc_hostname
    vault_hostname       = var.vault_hostname
    ingress_ip           = var.ingress_ip
    domain               = var.domain
  }
  provisioner "local-exec" {
    interpreter = ["PowerShell", "-Command"]
    working_dir = "${path.root}/.."
    command     = "& './scripts/add-hosts.ps1' -PROXMoxHost '${self.triggers.proxmox_host}' -PVENodes '${self.triggers.pve_nodes}' -PVEIPs '${self.triggers.pve_ips}' -HarborHostname '${self.triggers.harbor_hostname}' -HarborIP '${self.triggers.harbor_ip}' -TalosNodes '${self.triggers.talos_control_plane_names}' -TalosIPs '${self.triggers.talos_control_plane_ips}' -ArgoCDHostname '${self.triggers.argocd_hostname}' -ArgoCDGrpcHostname '${self.triggers.argocd_grpc_hostname}' -VaultHostname '${self.triggers.vault_hostname}' -IngressIP '${self.triggers.ingress_ip}' -Domain '${self.triggers.domain}'"
  }

  depends_on = [
    null_resource.import_ca_to_windows_trusted_root
  ]
}

# Set hostnames for Harbor and RKE2 nodes in the host machine's /etc/hosts file to allow access to Harbor and RKE2 nodes using their hostnames from the host machine
# resource "null_resource" "rke2_set_hostnames" {
#   count = length(var.rke2_node_names)
#   triggers = {
#     harbor_hostname      = var.harbor_hostname
#     harbor_ip            = var.harbor_ip
#     argocd_hostname      = var.argocd_hostname
#     argocd_grpc_hostname = var.argocd_grpc_hostname
#     vault_hostname       = var.vault_hostname
#     ingress_ip           = var.ingress_ip
#     rke2_nodes           = join(",", var.rke2_node_names)
#     rke2_ips             = join(",", var.rke2_node_ips)
#     domain               = var.domain
#   }

#   provisioner "file" {
#     source      = "${path.root}/../scripts/set-hostnames.sh"
#     destination = "/tmp/set-hostnames.sh"

#     connection {
#       type        = "ssh"
#       user        = "rke2"
#       host        = var.rke2_node_ips[count.index]
#       private_key = local_file.rke2_node_ssh_key.content
#     }
#   }

#   provisioner "remote-exec" {
#     connection {
#       type        = "ssh"
#       user        = "rke2"
#       host        = var.rke2_node_ips[count.index]
#       private_key = local_file.rke2_node_ssh_key.content
#     }
#     inline = [
#       "chmod +x /tmp/set-hostnames.sh",
#       "dos2unix /tmp/set-hostnames.sh",
#       "/tmp/set-hostnames.sh ${self.triggers.harbor_hostname} ${self.triggers.harbor_ip} ${self.triggers.argocd_hostname} ${self.triggers.argocd_grpc_hostname} ${self.triggers.vault_hostname} ${self.triggers.ingress_ip} \"${self.triggers.rke2_nodes}\" \"${self.triggers.rke2_ips}\" ${self.triggers.domain}"
#     ]
#   }
#   depends_on = [
#     proxmox_virtual_environment_container.harbor_lxc,
#     proxmox_virtual_environment_vm.rke2_node,
#     null_resource.window_set_hosts
#   ]
# }

# Set hostnames for entire services (Harbor, ArgoCD, Vault) in the host machine's /etc/hosts file to allow access to these services using their hostnames from the host machine
resource "null_resource" "harbor_set_hostnames" {
  triggers = {
    harbor_hostname           = var.harbor_hostname
    harbor_ip                 = var.harbor_ip
    argocd_hostname           = var.argocd_hostname
    argocd_grpc_hostname      = var.argocd_grpc_hostname
    vault_hostname            = var.vault_hostname
    ingress_ip                = var.ingress_ip
    talos_control_plane_names = join(",", var.talos_control_plane_names)
    talos_control_plane_ips   = join(",", var.talos_control_plane_ips)
    domain                    = var.domain
  }

  provisioner "file" {
    source      = "${path.root}/../scripts/set-hostnames.sh"
    destination = "/tmp/set-hostnames.sh"

    connection {
      type        = "ssh"
      user        = "root"
      host        = var.harbor_ip
      private_key = local_file.harbor_lxc_ssh_key.content
    }
  }

  provisioner "remote-exec" {
    connection {
      type        = "ssh"
      user        = "root"
      host        = var.harbor_ip
      private_key = local_file.harbor_lxc_ssh_key.content
    }
    inline = [
      "chmod +x /tmp/set-hostnames.sh",
      "dos2unix /tmp/set-hostnames.sh",
      "/tmp/set-hostnames.sh ${self.triggers.harbor_hostname} ${self.triggers.harbor_ip} ${self.triggers.argocd_hostname} ${self.triggers.argocd_grpc_hostname} ${self.triggers.vault_hostname} ${self.triggers.ingress_ip} \"${self.triggers.talos_control_plane_names}\" \"${self.triggers.talos_control_plane_ips}\" ${self.triggers.domain}"
    ]
  }
  depends_on = [
    null_resource.harbor_install,
    null_resource.window_set_hosts
  ]
}