provider "proxmox" {
  endpoint = "https://${var.proxmox_host}:8006/"
  insecure = true
  username = "root@pam"
  password = var.proxmox_root_password
  ssh {
    agent       = false
    username    = "root"
    private_key = local.proxmox_ssh_key
    dynamic "node" {
      for_each = zipmap(var.pve_nodes, var.pve_ips)
      content {
        address = node.value
        port    = 22
        name    = node.key
      }
    }
  }
}