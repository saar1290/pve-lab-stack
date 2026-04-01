locals {
  ssl_certs_dir       = "${path.root}/../ssl"
  ssh_keys_dir        = "${path.root}/../ssh"
  nodes_san_dns_names = [for node in var.pve_nodes : "${node}.${var.domain}"]

  harbor_lxc_name         = "harbor"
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
  description = "The domain for all cluster services"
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

variable "harbor_lxc_cpu_cores" {
  description = "Number of CPU cores for the Harbor VM"
  type        = number
}

variable "harbor_lxc_memory" {
  description = "Amount of memory (in MiB) for the Harbor VM"
  type        = number
}

variable "harbor_lxc_disk_size" {
  description = "Disk size (in GiB) for the Harbor VM"
  type        = number
}

variable "harbor_projects" {
  description = "List of private Harbor project names to create"
  type        = list(string)
}

variable "remote_repositories" {
  description = "List of remote registries to proxy through Harbor"
  type = list(object({    name         = string
     provider     = string
    endpoint     = string
    project_name = string
  }))
  default = []
}

variable "haproxy_lxc_cpu_cores" {
  description = "Number of CPU cores for the HAProxy VM"
  type        = number
}

variable "haproxy_lxc_memory" {
  description = "Amount of memory (in MiB) for the HAProxy VM"
  type        = number
}

variable "haproxy_lxc_disk_size" {
  description = "Disk size (in GiB) for the HAProxy VM"
  type        = number
}

variable "haproxy_ip" {
  description = "IP address for the HAProxy LXC container"
  type        = string
}

variable "dns_ip" {
  description = "IP address for the dnsmasq DNS LXC container"
  type        = string
}

variable "dns_lxc_cpu_cores" {
  description = "Number of CPU cores for the DNS LXC container"
  type        = number
}

variable "dns_lxc_memory" {
  description = "Amount of memory (in MiB) for the DNS LXC container"
  type        = number
}

variable "dns_lxc_disk_size" {
  description = "Disk size (in GiB) for the DNS LXC container"
  type        = number
}

variable "pve_ssh_private_key_path" {
  description = "Path to the SSH private key used to connect to Proxmox VE nodes"
  type        = string
}

variable "talos_version" {
  description = "The version of Talos to use for the Talos cluster"
  type        = string
}

variable "talos_cluster_name" {
  description = "Name of the Talos/Kubernetes cluster"
  type        = string
}

variable "talos_control_plane_ips" {
  description = "List of Talos control plane node IP addresses"
  type        = list(string)
}

variable "talos_control_plane_names" {
  description = "List of Talos control plane node names"
  type        = list(string)
}

variable "talos_control_plane_cpu_cores" {
  description = "Number of CPU cores for each Talos control plane node"
  type        = number
}

variable "talos_control_plane_memory" {
  description = "Amount of memory (in MiB) for each Talos control plane node"
  type        = number
}

variable "talos_control_plane_disk_size" {
  description = "Disk size (in GiB) for each Talos control plane node"
  type        = number
}

variable "talos_worker_ips" {
  description = "List of Talos worker node IP addresses"
  type        = list(string)
}

variable "talos_worker_names" {
  description = "List of Talos worker node names"
  type        = list(string)
}

variable "talos_worker_cpu_cores" {
  description = "Number of CPU cores for each Talos worker node"
  type        = number
}

variable "talos_worker_memory" {
  description = "Amount of memory (in MiB) for each Talos worker node"
  type        = number
}

variable "talos_worker_disk_size" {
  description = "Disk size (in GiB) for each Talos worker node"
  type        = number
}

variable "talos_install_disk" {
  description = "Block device path Talos installs onto (e.g. /dev/sda for virtio-scsi on q35)"
  type        = string
}

variable "talos_resolver_nameservers" {
  description = "List of DNS nameservers for Talos nodes (optional, defaults to empty list meaning 'use host resolvers')"
  type        = list(string)
  default     = null
}

variable "region" {
  description = "Region label for topology and the Proxmox CSI driver"
  type        = string
}

# The following variables are consumed by hosts.tf to populate /etc/hosts on the
# Windows machine and on every VM — they must be known at infra apply time even
# though the services themselves are deployed in the k8s stage.

variable "ingress_ip" {
  description = "The IP address for the cluster ingress (nginx Gateway LoadBalancer)"
  type        = string
}

variable "argocd_hostname" {
  description = "The ArgoCD hostname (used for hosts file entries)"
  type        = string
}

variable "argocd_grpc_hostname" {
  description = "The ArgoCD gRPC hostname (used for hosts file entries)"
  type        = string
}

variable "vault_hostname" {
  description = "The Vault hostname (used for hosts file entries)"
  type        = string
}
