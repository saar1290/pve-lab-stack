locals {
  # General variables
  ssl_certs_dir       = "${path.root}/ssl"
  ssh_keys_dir        = "${path.root}/ssh"
  nodes_san_dns_names = [for node in var.pve_nodes : "${node}.${var.domain}"]
  # Harbor variables
  harbor_vm_name          = "harbor"
  harbor_data_location    = "~/harbor-data"
  harbor_installation_dir = "~/harbor"
  default_admin_password  = "Harbor12345"
  docker_certs_dir        = "/etc/docker/certs.d/${var.harbor_hostname}"
}

variable "proxmox_host" {
  description = "The Proxmox VE DNS name"
  type        = string
}

variable "pve_nodes" {
  description = "List of Proxmox VE nodes in the cluster"
  type        = list(string)
}

variable "pve_ips" {
  description = "List of Proxmox VE nodes IP addresses in the cluster"
  type        = list(string)
}

variable "ca_common_name" {
  description = "The common name for the CA certificate"
  type        = string
}

variable "organization" {
  description = "The organization for the CA certificate"
  type        = string
}

variable "organizational_unit" {
  description = "The organizational unit for the CA certificate"
  type        = string
}

variable "country" {
  description = "The country for the CA certificate"
  type        = string
}

variable "province" {
  description = "The province for the CA certificate"
  type        = string
}

variable "locality" {
  description = "The locality for the CA certificate"
  type        = string
}

variable "domain" {
  description = "The domain for the CA certificate"
  type        = string
}

variable "image_datastore" {
  description = "The Proxmox VE datastore to store the VM image"
  type        = string
}

variable "cloud_init_datastore" {
  description = "The Proxmox VE datastore to store the cloud-init user data file"
  type        = string
}

variable "vm_datastore" {
  description = "The Proxmox VE datastore to store the VM disk"
  type        = string
}

variable "ubuntu_img_url" {
  description = "The URL of the Ubuntu cloud image to use for the VM"
  type        = string
}

variable "default_gateway" {
  description = "The default gateway for VMs in the lab"
  type        = string
}

variable "harbor_version" {
  description = "The Harbor installer version"
  type        = string
}

variable "harbor_hostname" {
  description = "The Harbor hostname"
  type        = string
}

variable "harbor_ip" {
  description = "The Harbor IP address"
  type        = string
}

variable "harbor_projects" {
  description = "The Harbor projects name"
  type        = list(string)
}

variable "remote_repositories" {
  description = "List of remote git repositories to sync with ArgoCD"
  type = list(object({
    provider     = string
    endpoint     = string
    project_name = string
  }))
  default = []
}

variable "rke2_node_names" {
  description = "List of RKE2 node names"
  type        = list(string)
}

variable "rke2_node_ips" {
  description = "List of RKE2 node IP addresses"
  type        = list(string)
}

variable "kube_vip_version" {
  description = "The version of kube-vip to use"
  type        = string
}

variable "kube_vip_cloud_provider_version" {
  description = "The version of the kube-vip cloud provider (cloud controller) to deploy"
  type        = string
}

variable "nginx_gateway_fabric_version" {
  description = "The version of nginx-gateway-fabric to deploy"
  type        = string
}

variable "lb_ip_range" {
  description = "IP range for kube-vip cloud controller to allocate LoadBalancer IPs (e.g. 10.0.0.200-10.0.0.210)"
  type        = string
}

variable "rke2_vip" {
  description = "Virtual IP for the RKE2 control-plane HA endpoint (managed by kube-vip)"
  type        = string
}

variable "ingress_ip" {
  description = "The IP address for the cluster ingress"
  type        = string
}

variable "k8s_datastore" {
  description = "The Proxmox VE datastore to store the Kubernetes VM disks"
  type        = string
}

variable "region" {
  description = "The region for the Proxmox Ceph cluster (used by the Ceph CSI driver)"
  type        = string
}

variable "cert_manager_version" {
  description = "The cert-manager chart version"
  type        = string
}

# variable "vault_version" {
#   description = "The Vault chart version"
#   type        = string
# }

variable "vault_hostname" {
  description = "The Vault hostname"
  type        = string
}

variable "argocd_version" {
  description = "The ArgoCD chart version"
  type        = string
}

variable "argocd_hostname" {
  description = "The ArgoCD hostname"
  type        = string
}

variable "argocd_grpc_hostname" {
  description = "The ArgoCD gRPC hostname"
  type        = string
}

