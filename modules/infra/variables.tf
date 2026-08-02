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
  description = "The domain for all cluster services"
  type        = string
}

variable "ca_validity_period_hours" {
  description = "The validity period of the CA certificate in hours"
  type        = number
  default     = 87600 # 10 years
}

variable "ca_early_renewal_hours" {
  description = "The early renewal period of the CA certificate in hours"
  type        = number
  default     = 168 # 7 days
}

# Proxmox VE variables
locals {
  proxmox_ssh_key     = file(pathexpand(var.pve_ssh_private_key_path))
  nodes_san_dns_names = [for node in var.pve_nodes : "${node}.${var.domain}"]
  join_nodes = slice(var.pve_ips, 1, length(var.pve_ips))
}

variable "pve_ssh_private_key_path" {
  description = "The path to the private SSH key for Proxmox VE nodes"
  type        = string
}

variable "proxmox_root_password" {
  description = "The root password for Proxmox VE nodes"
  type        = string
}

variable "subnet" {
  description = "The subnet range for the lab network - 10.0.0.0/24"
  type        = string
}

variable "pve_nodes" {
  description = "List of Proxmox VE node names"
  type        = list(string)
}

variable "pve_ips" {
  description = "List of Proxmox VE node IP addresses"
  type        = list(string)
}

variable "region" {
  description = "The region for the Proxmox VE cluster"
  type        = string
}

variable "proxmox_host" {
  description = "The hostname or IP address of the Proxmox VE server"
  type        = string
}

variable "ceph_enabled" {
  description = "Enable Ceph installation and configuration"
  type        = bool
  default     = true
}

variable "ceph_wal_partition_size" {
  description = "The size of the Ceph WAL partition in GB"
  type        = string
}

variable "ceph_db_partition_size" {
  description = "The size of the Ceph DB partition in GB"
  type        = string
}

variable "image_datastore" {
  description = "The datastore for VM images"
  type        = string
}

variable "vm_datastore" {
  description = "The datastore for VMs"
  type        = string
}