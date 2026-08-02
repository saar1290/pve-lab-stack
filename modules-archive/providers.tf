terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.111"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
    harbor = {
      source  = "goharbor/harbor"
      version = "~> 3.11"
    }
    talos = {
      source  = "siderolabs/talos"
      version = "~> 0"
    }
  }
}

provider "proxmox" {
  endpoint = "https://${var.proxmox_host}:8006/"
  insecure = true
  ssh {
    agent       = false
    username    = "root"
    private_key = file(var.pve_ssh_private_key_path)
    node {
      address = var.pve_ips[0]
      port    = 22
      name    = var.pve_nodes[0]
    }
    node {
      address = var.pve_ips[1]
      port    = 22
      name    = var.pve_nodes[1]
    }
    node {
      address = var.pve_ips[2]
      port    = 22
      name    = var.pve_nodes[2]
    }
  }
}

provider "harbor" {
  url      = "https://${var.harbor_hostname}"
  username = "admin"
  password = random_password.admin_password.result
}
