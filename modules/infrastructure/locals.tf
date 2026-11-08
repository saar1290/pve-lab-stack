locals {
  pve_nodes               = [for node in var.pve_nodes : node.name]
  pve_ips                 = [for node in var.pve_nodes : node.ip]
  proxmox_ssh_private_key = file(pathexpand(var.pve_ssh_private_key_path))
  proxmox_ssh_public_key  = file(pathexpand(var.pve_ssh_public_key_path))
  nodes_san_dns_names     = [for node in local.pve_nodes : "${node}.${var.domain}"]
  docker_certs_dir        = "/etc/docker/certs.d/${var.harbor_hostname}"
  harbor_lxc_name         = "harbor"
  harbor_data_location    = "~/harbor-data"
  harbor_installation_dir = "~/harbor"
  default_admin_password  = "Harbor12345"
  ssl_certs_dir           = "${path.root}/../../ssl"
}