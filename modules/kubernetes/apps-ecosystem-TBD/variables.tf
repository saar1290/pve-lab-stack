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

variable "proxmox_csi_version" {
  description = "Proxmox CSI Driver Helm chart version"
  type        = string
}