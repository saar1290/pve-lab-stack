module "infra" {
  source = "../modules/infrastructure"

  # OS of your WORKSTATION (the machine running Terraform): "windows" or "linux".
  # Only picks how this machine trusts the lab CA (import-ca.ps1 / import-ca.sh) and cleans
  # known_hosts on destroy. It is the same for the Hyper-V lab and bare-metal Proxmox.
  host_os = "windows"

  # Network
  subnet          = "192.168.100.0/24"
  default_gateway = "192.168.100.1"
  # DNS servers to use for resolving external names. These should be public DNS servers or the DNS servers provided by your ISP. The DNS server IPs should be reachable from the lab network.
  nameservers = ["192.168.100.53", "8.8.8.8", "10.0.0.138"]

  # Proxmox
  proxmox_host          = "prox.lab.local"
  proxmox_root_password = var.proxmox_root_password
  # Each node can also set its Ceph disks; the defaults (/dev/sdb OSD, /dev/sdc WAL/DB)
  # match the Hyper-V VMs. On real machines use stable paths from `ls -l /dev/disk/by-id/`:
  #   { name = "pve-node-1", ip = "192.168.1.11", osd_disk = "/dev/disk/by-id/nvme-...", wal_db_disk = "/dev/disk/by-id/nvme-..." },
  pve_nodes = [
    { name = "pve-node-1", ip = "192.168.100.100" },
    { name = "pve-node-2", ip = "192.168.100.101" },
    { name = "pve-node-3", ip = "192.168.100.102" },
  ]
  pve_ssh_private_key_path = "~/.ssh/id_ed25519"
  pve_ssh_public_key_path  = "~/.ssh/id_ed25519.pub"
  region                   = "saar-lab" # This is the region for the Proxmox VE cluster also its name in the Proxmox VE cluster configuration
  enable_ha                = true       # Enable Proxmox HA for the lab's long-lived guests

  # PKI
  ca_common_name           = "lab-ca"
  organization             = "Saar Lab"
  organizational_unit      = "DevOps"
  country                  = "IL"
  province                 = "Haifa"
  locality                 = "Israel"
  domain                   = "lab.local"
  ca_validity_period_hours = 87600 # 10 years
  ca_early_renewal_hours   = 168   # 7 days

  # Ceph
  ceph_enabled            = true
  image_datastore         = "shared-fs"   # CephFS storage for ISOs, templates, and other image files
  vm_datastore            = "k8s-storage" # RBD-backed storage for VMs
  ceph_wal_partition_size = "4GiB"        # The size of the Ceph Write-Ahead Log (WAL) partition. This partition is used to store the WAL for Ceph OSDs, which helps improve write performance and data integrity. The size can be adjusted based on the expected workload and performance requirements of the Ceph cluster.
  ceph_db_partition_size  = "36GiB"       # The size of the Ceph Database (DB) partition. This partition is used to store the metadata for Ceph OSDs, which helps improve read performance and data integrity. The size can be adjusted based on the expected workload and performance requirements of the Ceph cluster.

  # dnsmasq LXC container for internal name resolution
  dns_ip            = "192.168.100.53"
  dns_lxc_cpu_cores = 1
  dns_lxc_memory    = 256
  dns_lxc_disk_size = 3

  # A records to create in the DNSmasq LXC container.
  argocd_hostname      = "argocd.lab.local"
  argocd_grpc_hostname = "argocd-grpc.lab.local"
  argocd_ip            = "192.168.100.107"
  management_hostname  = "management.lab.local"
  management_ip        = "192.168.100.106"
  talos_vip            = "192.168.100.240"
  talos_hostname       = "talos.lab.local"

  # Harbor LXC container for private container registry
  harbor_ip                    = "192.168.100.104"
  harbor_hostname              = "harbor.lab.local"
  lxc_ubuntu_canonical_name    = "resolute raccoon"
  lxc_ubuntu_canonical_version = "26.04"
  harbor_version               = "v2.15.5" # https://github.com/goharbor/harbor/releases/latest
  harbor_lxc_cpu_cores         = 2
  harbor_lxc_memory            = 4096
  harbor_lxc_disk_size         = 30

  # Harbor projects to create during the initial setup.
  harbor_projects = []

  # Harbor proxy registries
  # Supported providers: docker-hub, docker-registry, aws, azure, google, gitlab, github, harbor, jfrog, quay
  remote_repositories = [
    { name = "docker.io", provider = "docker-hub", endpoint = "https://hub.docker.com", project_name = "docker-proxy" },
    { name = "quay.io", provider = "docker-registry", endpoint = "https://quay.io", project_name = "quay-proxy" },
    { name = "ghcr.io", provider = "github", endpoint = "https://ghcr.io", project_name = "ghcr-proxy" },
    { name = "mcr.microsoft.com", provider = "docker-registry", endpoint = "https://mcr.microsoft.com", project_name = "mcr-proxy" },
    { name = "ecr-public.aws.com", provider = "docker-registry", endpoint = "https://ecr-public.aws.com", project_name = "ecr-proxy" },
    { name = "registry.k8s.io", provider = "docker-registry", endpoint = "https://registry.k8s.io", project_name = "k8s-proxy" },
  ]

  # Talos VM Templates Configuration
  talos_version                 = "v1.14.7" # https://github.com/talos-systems/talos/releases/latest
  talos_control_plane_disk_size = "20"
  cp_vm_id                      = 110
  talos_worker_disk_size        = "20"
  worker_vm_id                  = 111
}