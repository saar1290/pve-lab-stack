variable "cert_manager_version" {
  description = "cert-manager Helm chart version"
  type        = string
}

variable "metallb_version" {
  description = "Metallb Helm chart version"
  type        = string
}

variable "nginx_gateway_fabric_version" {
  description = "nginx-gateway-fabric Helm chart version"
  type        = string
}

variable "gateway_api_version" {
  description = "Gateway API version"
  type        = string
}

variable "proxmox_csi_version" {
  description = "Proxmox CSI Helm chart version"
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

variable "organization" {
  description = "Organization for the cluster"
  type        = string
}

variable "organizational_unit" {
  description = "Organizational unit for the cluster"
  type        = string
}

variable "country" {
  description = "Country for the cluster"
  type        = string
}

variable "province" {
  description = "Province for the cluster"
  type        = string
}

variable "locality" {
  description = "Locality for the cluster"
  type        = string
}