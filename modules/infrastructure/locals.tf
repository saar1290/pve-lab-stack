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

locals {
  # Build A record map from existing variables — single source of truth.
  dns_a_records = merge(
    {
      (var.harbor_hostname)      = var.harbor_ip
      (var.argocd_hostname)      = var.argocd_ip
      (var.argocd_grpc_hostname) = var.argocd_ip
      (var.management_hostname)  = var.management_ip
      (var.talos_hostname)       = var.talos_vip
      (var.proxmox_host)         = local.pve_ips[0]
      ("dns.${var.domain}")      = var.dns_ip
    },
    { for i, node in local.pve_nodes : node => local.pve_ips[i] }
  )
  # Encode as "host1=ip1,host2=ip2,..." for the install script argument.
  dns_records_arg = join(",", [for host, ip in local.dns_a_records : "${host}=${ip}"])

  # Proxmox HA needs more than one node and storage every node can reach (Ceph).
  ha_enabled = var.enable_ha && var.ceph_enabled && length(local.pve_nodes) > 1
  # HA guests registered by this module ([*] gives an empty list when HA is off).
  ha_resources = concat(
    proxmox_haresource.dns_lxc[*].resource_id,
    proxmox_haresource.harbor_lxc[*].resource_id,
  )
}
