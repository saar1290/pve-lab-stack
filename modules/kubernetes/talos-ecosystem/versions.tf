terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3"
    }
    kubectl = {
      source  = "alekc/kubectl"
      version = "~> 2"
    }
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4"
    }
    argocd = {
      source  = "argoproj-labs/argocd"
      version = "~> 7"
    }
  }
}