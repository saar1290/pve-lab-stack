provider "proxmox" {
  endpoint = "https://${local.proxmox_host}:8006/"
  insecure = true
  username = "root@pam"
  password = local.proxmox_root_password
  ssh {
    agent       = false
    username    = "root"
    private_key = file(pathexpand("~/.ssh/id_ed25519"))
    dynamic "node" {
      for_each = zipmap(local.pve_nodes, local.pve_ips)
      content {
        address = node.value
        port    = 22
        name    = node.key
      }
    }
  }
}