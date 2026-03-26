locals {
  ssl_certs_dir = "${path.root}/../ssl"
}

variable "proxmox_host" {
  description = "The Proxmox VE DNS name"
  type        = string
}

variable "domain" {
  description = "The cluster domain"
  type        = string
}

variable "organization" {
  description = "Organization for TLS certificate subjects"
  type        = string
}

variable "organizational_unit" {
  description = "Organizational unit for TLS certificate subjects"
  type        = string
}

variable "country" {
  description = "Country for TLS certificate subjects"
  type        = string
}

variable "province" {
  description = "Province for TLS certificate subjects"
  type        = string
}

variable "locality" {
  description = "Locality for TLS certificate subjects"
  type        = string
}

variable "region" {
  description = "Region label for the Proxmox CSI driver topology"
  type        = string
}

variable "k8s_datastore" {
  description = "The Proxmox VE datastore for Kubernetes persistent volumes"
  type        = string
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

variable "harbor_hostname" {
  description = "Harbor registry hostname (used in image pull paths)"
  type        = string
}

variable "argocd_version" {
  description = "ArgoCD Helm chart version"
  type        = string
}

variable "argocd_hostname" {
  description = "ArgoCD hostname"
  type        = string
}

variable "argocd_grpc_hostname" {
  description = "ArgoCD gRPC hostname"
  type        = string
}

variable "vault_hostname" {
  description = "Vault hostname"
  type        = string
}
