provider "kubernetes" {
  alias          = "talos"
  config_context = local.talos_cluster
  config_path    = pathexpand("~/.kube/config.yaml")
}

provider "kubernetes" {
  alias          = "argocd"
  config_context = "argocd-cluster"
  config_path    = pathexpand("~/.kube/config.yaml")
}

provider "argocd" {
  server_addr = "${local.argocd_grpc_hostname}:443"
  username    = "admin"
  password    = ""
}

provider "kubectl" {
  alias          = "argocd"
  config_context = "argocd-cluster"
  config_path    = pathexpand("~/.kube/config.yaml")
}

provider "proxmox" {
  endpoint = "https://${local.proxmox_host}:8006/"
  insecure = true
  username = "root@pam"
  password = local.proxmox_root_password
  ssh {
    agent       = false
    username    = "root"
    private_key = local.proxmox_ssh_private_key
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