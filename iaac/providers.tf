terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.6"
    }
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.95"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.1"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.1"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4.0"
    }
    kubectl = {
      source  = "gavinbunney/kubectl"
      version = "~> 1.19"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
    harbor = {
      source  = "goharbor/harbor"
      version = "~> 3.11"
    }
  }
}

provider "proxmox" {
  endpoint  = "https://${var.proxmox_host}:8006/"
  api_token = "terraform@pve!terraform-token=c51e5820-257e-4ac2-8d09-1d9900a649be"
  insecure  = true
  ssh {
    agent = false
    username = "root"
    private_key = file("~/.ssh/id_ed25519")
    node {
      address = "10.0.0.100"
      port = 22
      name = "pve-node1"
    }
  }
}

# # Configure the Harbor Provider
# provider "harbor" {
#   url      = "https://${var.harbor_hostname}:${var.harbor_port}"
#   username = "admin"
#   password = random_password.admin_password.result
# }

# # Configure the Docker Provider
# provider "docker" {
#   host = "unix:///var/run/docker.sock"

#   registry_auth {
#     address  = "${var.harbor_hostname}:${var.harbor_port}"
#     username = "admin"
#     password = random_password.admin_password.result
#   }
# }

# # Configure the Helm Provider
# provider "helm" {
#   kubernetes = {
#     host                   = kind_cluster.default.endpoint
#     client_certificate     = kind_cluster.default.client_certificate
#     client_key             = kind_cluster.default.client_key
#     cluster_ca_certificate = kind_cluster.default.cluster_ca_certificate
#   }
# }

# # Configure the Kubernetes Provider
# provider "kubernetes" {
#   host                   = kind_cluster.default.endpoint
#   client_certificate     = kind_cluster.default.client_certificate
#   client_key             = kind_cluster.default.client_key
#   cluster_ca_certificate = kind_cluster.default.cluster_ca_certificate
# }

# # Configure the kubectl Provider
# provider "kubectl" {
#   host                   = kind_cluster.default.endpoint
#   client_certificate     = kind_cluster.default.client_certificate
#   client_key             = kind_cluster.default.client_key
#   cluster_ca_certificate = kind_cluster.default.cluster_ca_certificate
# }