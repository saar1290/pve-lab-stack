terraform {
  required_providers {
    proxmox = {
      source = "bpg/proxmox"
    }
    kubectl = {
      source  = "gavinbunney/kubectl"
      version = "~> 1.19"
    }
  }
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

provider "helm" {
  kubernetes = {
    config_path = "~/.kube/config.yaml"
  }
}

provider "kubernetes" {
  config_path = "~/.kube/config.yaml"
}

provider "kubectl" {
  config_path       = "~/.kube/config.yaml"
  apply_retry_count = 5
}
