variable "host_os" {
  description = "The OS of the workstation running Terraform: \"windows\" or \"linux\". Only picks the scripts that trust the lab CA and clean up known_hosts on that workstation; it doesn't depend on whether Proxmox runs on Hyper-V or bare metal."
  type        = string

  validation {
    condition     = contains(["windows", "linux"], var.host_os)
    error_message = "host_os must be \"windows\" or \"linux\"."
  }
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

# Infrastructure variables
variable "pve_ssh_private_key_path" {
  description = "The path to the private SSH key for Proxmox VE nodes"
  type        = string
}

variable "pve_ssh_public_key_path" {
  description = "The path to the public SSH key for Proxmox VE nodes"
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
  description = "Ordered Proxmox VE nodes and their IP addresses; the first node bootstraps the cluster. osd_disk and wal_db_disk are the Ceph disks on that node (defaults match the Hyper-V lab); on real machines prefer stable /dev/disk/by-id/ paths."
  type = list(object({
    name        = string
    ip          = string
    osd_disk    = optional(string, "/dev/sdb")
    wal_db_disk = optional(string, "/dev/sdc")
  }))
  nullable = false

  validation {
    condition     = try(endswith(var.pve_nodes[0].name, "1"), false)
    error_message = "The first PVE node must be named with a suffix '1' because it is the bootstrap node."
  }

  validation {
    condition     = length(var.pve_nodes) >= 1 && length(var.pve_nodes) <= 3
    error_message = "pve_nodes must contain between one and three nodes; the first node is the bootstrap node."
  }

  validation {
    condition     = alltrue([for node in var.pve_nodes : try(trimspace(node.name) != "" && trimspace(node.ip) != "", false)])
    error_message = "Each PVE node must have a non-empty name and IP address."
  }

  validation {
    condition     = length(distinct([for node in var.pve_nodes : try(node.name, null)])) == length(var.pve_nodes)
    error_message = "PVE node names must be unique."
  }

  validation {
    condition     = length(distinct([for node in var.pve_nodes : try(node.ip, null)])) == length(var.pve_nodes)
    error_message = "PVE node IP addresses must be unique."
  }

  validation {
    condition = alltrue([for node in var.pve_nodes : (
      can(regex("^/dev/[A-Za-z0-9._:/-]+$", node.osd_disk)) &&
      can(regex("^/dev/[A-Za-z0-9._:/-]+$", node.wal_db_disk)) &&
      node.osd_disk != node.wal_db_disk
    )])
    error_message = "Each PVE node's osd_disk and wal_db_disk must be different /dev/... paths (for example /dev/sdb or /dev/disk/by-id/nvme-...)."
  }
}

variable "region" {
  description = "The region for the Proxmox VE cluster"
  type        = string
}

variable "proxmox_host" {
  description = "The hostname or IP address of the Proxmox VE server"
  type        = string
}

variable "enable_ha" {
  description = "Put DNS, Harbor and the management and Argo CD VMs under Proxmox HA. Only takes effect with ceph_enabled and more than one node."
  type        = bool
  default     = true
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

variable "default_gateway" {
  description = "The default gateway for the lab network"
  type        = string
}

# DNS variables
variable "dns_ip" {
  description = "The IP address for the internal DNS server"
  type        = string
}

variable "dns_lxc_cpu_cores" {
  description = "The number of CPU cores for the DNS LXC container"
  type        = number
}

variable "dns_lxc_memory" {
  description = "The amount of memory (in MB) for the DNS LXC container"
  type        = number
}

variable "dns_lxc_disk_size" {
  description = "The disk size (in GB) for the DNS LXC container"
  type        = number
}

variable "nameservers" {
  description = "List of nameservers for the lab network"
  type        = list(string)
  default     = null
}

# Harbor variables
variable "harbor_ip" {
  description = "The IP address for the Harbor registry"
  type        = string
}

variable "harbor_hostname" {
  description = "The hostname for the Harbor registry"
  type        = string
}

variable "harbor_lxc_cpu_cores" {
  description = "The number of CPU cores for the Harbor LXC container"
  type        = number
}

variable "harbor_lxc_memory" {
  description = "The amount of memory (in MB) for the Harbor LXC container"
  type        = number
}

variable "harbor_lxc_disk_size" {
  description = "The disk size (in GB) for the Harbor LXC container"
  type        = number
}

variable "lxc_ubuntu_canonical_name" {
  description = "The canonical name for the Ubuntu LXC template"
  type        = string
}

variable "lxc_ubuntu_canonical_version" {
  description = "The version of the Ubuntu LXC template"
  type        = string
}

variable "harbor_version" {
  description = "The version of Harbor to install"
  type        = string
}

variable "harbor_projects" {
  description = "List of private Harbor project names to create"
  type        = list(string)
}

variable "remote_repositories" {
  description = "List of remote registries to proxy through Harbor"
  type = list(object({ name = string
    provider     = string
    endpoint     = string
    project_name = string
  }))
  default = []
}

# Hostname variables for services
variable "argocd_hostname" {
  description = "The hostname for the ArgoCD service"
  type        = string
}

variable "management_hostname" {
  description = "The hostname for the Management service"
  type        = string
}

variable "argocd_grpc_hostname" {
  description = "The gRPC hostname for the ArgoCD service"
  type        = string
}

variable "argocd_ip" {
  description = "The IP address for the ArgoCD service"
  type        = string
}

variable "management_ip" {
  description = "The IP address for the Management service"
  type        = string
}

variable "talos_vip" {
  description = "The VIP address for the Talos API server"
  type        = string
}

variable "talos_hostname" {
  description = "The hostname for the Talos API server"
  type        = string
}

variable "talos_version" {
  description = "The version of Talos to use for the control plane nodes"
  type        = string
}

variable "cp_datastore" {
  type        = string
  default     = "local-lvm"
  description = "Proxmox storage for the control plane disks. Local storage keeps etcd's disk writes off Ceph (etcd already keeps its own copies). Must exist on every node in allowedNodes."
}

variable "talos_control_plane_disk_size" {
  description = "The disk size (in GB) for the Talos control plane nodes"
  type        = number
}

variable "talos_worker_disk_size" {
  description = "The disk size (in GB) for the Talos worker nodes"
  type        = number
}