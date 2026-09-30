terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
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