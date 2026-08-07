locals {
  ssl_certs_dir           = "${path.root}/../ssl"
  ssh_keys_dir            = "${path.root}/../ssh"
  nodes_san_dns_names     = [for node in var.pve_nodes : "${node}.${var.domain}"]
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

variable "vm_datastore" {
  description = "The Proxmox VE datastore to store the VM disk"
  type        = string
}

variable "ceph_wal_partition_size" {
  description = "Human-readable size for the Ceph WAL partition on /dev/sdc (for example 4GiB)"
  type        = string
  default     = "4GiB"
}

variable "ceph_db_partition_size" {
  description = "Human-readable size for the Ceph DB partition on /dev/sdc (for example 40GiB)"
  type        = string
  default     = "40GiB"
}

variable "vm_ubuntu_canonical_name" {
  description = "The canonical name of the Ubuntu cloud image to use for the VM"
  type        = string
}

variable "lxc_ubuntu_canonical_name" {
  description = "The canonical name of the Ubuntu cloud image to use for the LXC templates"
  type        = string
}

variable "lxc_ubuntu_canonical_version" {
  description = "The version of the Ubuntu cloud image to use for the LXC templates"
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
  type = list(object({ name = string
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

variable "capmox_ipv4_range_start" {
  description = "Start IPv4 address of CAPMOX-managed VM allocation pool"
  type        = string
}

variable "capmox_ipv4_range_end" {
  description = "End IPv4 address of CAPMOX-managed VM allocation pool"
  type        = string
}

variable "capmox_ipv4_prefix" {
  description = "IPv4 prefix length for CAPMOX-managed VM allocation pool"
  type        = number
  default     = 24
}

variable "capi_control_plane_dns_pattern" {
  description = "Indexed DNS record pattern used for CAPI control-plane nodes, must include %d (for example talos-cp-%d.lab.local)"
  type        = string
}

variable "capi_cp_dns_sync_interval_seconds" {
  description = "Seconds between CAPI control-plane DNS watcher sync runs"
  type        = number
  default     = 10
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

variable "kubernetes_version" {
  description = "The Kubernetes version used by CAPI-managed Talos machines"
  type        = string
}

variable "talos_cluster_name" {
  description = "Name of the Talos/Kubernetes cluster"
  type        = string
}

variable "talos_control_plane_ips" {
  description = "Deprecated: legacy direct-Talos control plane node IP addresses"
  type        = list(string)
  default     = []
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
  description = "Deprecated: legacy direct-Talos worker node IP addresses"
  type        = list(string)
  default     = []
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

variable "talos_worker_autoscaling_enabled" {
  description = "Whether autoscaling is enabled for Talos worker nodes"
  type        = bool
  default     = true
}

variable "talos_worker_machine_min_count" {
  description = "Minimum worker nodes for autoscaler annotations on CAPI MachineDeployment"
  type        = number
}

variable "talos_worker_machine_max_count" {
  description = "Maximum worker nodes for autoscaler annotations on CAPI MachineDeployment"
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

variable "kind_cluster_ip" {
  description = "The IP address for the kind bootstrap cluster used for CAPI management"
  type        = string
}

variable "bootstrap_vm_name" {
  description = "Name of the temporary bootstrap VM used for kind/CAPI management"
  type        = string
  default     = "kind-bootstrap"
}

variable "bootstrap_vm_cpu_cores" {
  description = "CPU cores assigned to the bootstrap VM"
  type        = number
}

variable "bootstrap_vm_memory" {
  description = "Memory in MiB assigned to the bootstrap VM"
  type        = number
}

variable "bootstrap_vm_disk_size" {
  description = "Disk size in GiB for the bootstrap VM"
  type        = number
}

variable "kind_version" {
  description = "The version of kind to install on the bootstrap VM"
  type        = string
  default     = "v0.23.0"
}

variable "clusterctl_version" {
  description = "The version of clusterctl to install on the bootstrap VM"
  type        = string
  default     = "v1.7.0"
}

# The following variables are consumed by hosts.tf to populate /etc/hosts on the
# Windows machine and on every VM — they must be known at infra apply time even
# though the services themselves are deployed in the k8s-ecosystem stage.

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
