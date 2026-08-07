locals {
  ssl_certs_dir        = "${path.root}/../ssl"
  ca_cert_pem          = file("${path.root}/../ssl/ca.crt")
  proxmox_host         = lookup(data.terraform_remote_state.infra.outputs, "proxmox_host", "")
  pve_ips              = lookup(data.terraform_remote_state.infra.outputs, "pve_ips", [])
  pve_nodes            = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", [])
  harbor_hostname      = lookup(data.terraform_remote_state.infra.outputs, "harbor_hostname", "")
  argocd_hostname      = lookup(data.terraform_remote_state.infra.outputs, "argocd_hostname", "")
  argocd_grpc_hostname = lookup(data.terraform_remote_state.infra.outputs, "argocd_grpc_hostname", "")
  vault_hostname       = lookup(data.terraform_remote_state.infra.outputs, "vault_hostname", "")
  domain               = lookup(data.terraform_remote_state.infra.outputs, "domain", "")
  region               = lookup(data.terraform_remote_state.infra.outputs, "region", "")
  organization         = lookup(data.terraform_remote_state.infra.outputs, "organization", "")
  organizational_unit  = lookup(data.terraform_remote_state.infra.outputs, "organizational_unit", "")
  country              = lookup(data.terraform_remote_state.infra.outputs, "country", "")
  province             = lookup(data.terraform_remote_state.infra.outputs, "province", "")
  locality             = lookup(data.terraform_remote_state.infra.outputs, "locality", "")
  k8s_datastore        = lookup(data.terraform_remote_state.infra.outputs, "k8s_datastore", "")
  dns_ip               = lookup(data.terraform_remote_state.infra.outputs, "dns_ip", "")
}

variable "cert_manager_version" {
  description = "cert-manager Helm chart version"
  type        = string
}

variable "kube_vip_version" {
  description = "kube-vip image version (DaemonSet for LB ARP)"
  type        = string
}

variable "kube_vip_cloud_provider_version" {
  description = "kube-vip cloud provider (cloud controller) image version"
  type        = string
}

variable "nginx_gateway_fabric_version" {
  description = "nginx-gateway-fabric Helm chart version"
  type        = string
}

variable "lb_ip_range" {
  description = "IP range for kube-vip LoadBalancer IP allocation"
  type        = string
}

variable "ingress_ip" {
  description = "Static IP for the nginx Gateway LoadBalancer Service"
  type        = string
}

variable "argocd_version" {
  description = "ArgoCD Helm chart version"
  type        = string
}

variable "vault_version" {
  description = "Vault Helm chart version"
  type        = string
}

variable "secrets_store_csi_driver_version" {
  description = "Secrets Store CSI Driver Helm chart version"
  type        = string
}
