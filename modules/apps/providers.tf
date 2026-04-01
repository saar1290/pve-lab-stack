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
  ssh {
    agent       = false
    username    = "root"
    private_key = file("~/.ssh/id_ed25519")
    node {
      address = local.pve_ips[0]
      port    = 22
      name    = local.pve_nodes[0]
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
