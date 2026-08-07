# Stage 1: Infra
# Provisions the root CA, Proxmox node certificates, Harbor registry, and Talos VMs.
# After apply, wait for Talos post-provisioning to stabilise
# (coredns, metrics-server, nginx, etc.) before running the apps (stage 2).

module "infra" {
  source = "../modules/infra"

  # Proxmox
  proxmox_host             = "prox.lab.local"
  pve_nodes                = ["pve-node1", "pve-node2", "pve-node3"]
  pve_ips                  = ["10.0.0.100", "10.0.0.101", "10.0.0.102"]
  pve_ssh_private_key_path = pathexpand("~/.ssh/id_ed25519")

  # PKI
  ca_common_name      = "lab-ca"
  organization        = "Saar Lab"
  organizational_unit = "DevOps"
  country             = "IL"
  province            = "Haifa"
  locality            = "Israel"
  domain              = "lab.local"
  region              = "saar-lab"

  # VM datastores
  image_datastore         = "shared-fs"
  vm_datastore            = "k8s-storage"
  ceph_wal_partition_size = "4GiB"
  ceph_db_partition_size  = "40GiB"

  # Ubuntu cloud image
  vm_ubuntu_canonical_name     = "noble" # Used to construct the Ubuntu cloud image URL for the kind bootstrap VM. Must be a valid Ubuntu release name (e.g. focal, jammy, kinetic, lunar, noble, etc.)
  lxc_ubuntu_canonical_name    = "noble" # Used to construct the Ubuntu cloud image URL for the LXC templates. Must be a valid Ubuntu release name (e.g. focal, jammy, kinetic, lunar, noble, etc.)
  lxc_ubuntu_canonical_version = "24.04" # Used to construct the Ubuntu cloud image URL for the LXC templates. Must be a valid Ubuntu release version (e.g. 20.04, 22.04, 24.04, etc.)

  # Network
  default_gateway = "10.0.0.138"

  # Harbor LXC container
  harbor_version       = "v2.14.2"
  harbor_hostname      = "harbor.lab.local"
  harbor_ip            = "10.0.0.50"
  harbor_lxc_cpu_cores = 4
  harbor_lxc_memory    = 6144
  harbor_lxc_disk_size = 100
  harbor_projects      = []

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

  # HAProxy LXC container for Talos control plane nodes LoadBalancing
  haproxy_lxc_cpu_cores = 2
  haproxy_lxc_memory    = 2048
  haproxy_lxc_disk_size = 20
  haproxy_ip            = "10.0.0.70" # Must be in the same subnet as the control plane nodes and outside of the CAPMOX-managed IP range for correct HAProxy config generation

  # dnsmasq DNS LXC container for internal name resolution
  dns_ip            = "10.0.0.53"
  dns_lxc_cpu_cores = 1
  dns_lxc_memory    = 256
  dns_lxc_disk_size = 4

  # CAPI configuration
  bootstrap_vm_cpu_cores            = 4
  bootstrap_vm_memory               = 8192
  bootstrap_vm_disk_size            = 50
  capmox_ipv4_range_start           = "10.0.0.55"             # Start of IP range for CAPMOX-managed VMs (control plane and worker nodes)
  capmox_ipv4_range_end             = "10.0.0.69"             # End of IP range for CAPMOX-managed VMs (control plane and worker nodes)
  capmox_ipv4_prefix                = 24                      # Prefix length for CAPMOX-managed VM IPs (must be same as prefix used for static IPs above, for correct HAProxy config generation)
  kind_cluster_ip                   = "10.0.0.90"             # IP address for the kind bootstrap cluster used for CAPI management
  capi_control_plane_dns_pattern    = "talos-cp-%d.lab.local" # Must include %d for HAProxy config template to generate correct backend server entrie
  clusterctl_version                = "v1.13.2"               # Version of clusterctl to install on the bootstrap VM for cluster creation
  kind_version                      = "v0.31.0"               # Version of kind to install on the bootstrap VM for cluster creation
  capi_cp_dns_sync_interval_seconds = "10"                    # Seconds between CAPI control-plane DNS watcher sync runs

  # Talos cluster
  talos_version                 = "v1.12.6"
  kubernetes_version            = "v1.36.1"
  talos_cluster_name            = "talos-lab"
  talos_resolver_nameservers    = ["10.0.0.53", "8.8.8.8", "8.8.4.4"]
  talos_control_plane_names     = ["talos-node1", "talos-node2", "talos-node3"]
  talos_control_plane_cpu_cores = 4
  talos_control_plane_memory    = 8192
  talos_control_plane_disk_size = 100
  talos_install_disk            = "/dev/sda" # virtio-scsi (scsi0) on q35 = /dev/sda
  talos_worker_names            = ["talos-worker1", "talos-worker2", "talos-worker3"]
  talos_worker_cpu_cores        = 4
  talos_worker_memory           = 8192
  talos_worker_disk_size        = 100
  # Autoscaling configuration for Talos worker nodes (optional, set min and max to the same value for fixed worker count)
  talos_worker_autoscaling_enabled = true
  talos_worker_machine_min_count   = 1
  talos_worker_machine_max_count   = 5

  # Pre-populated into /etc/hosts on all VMs so services are resolvable before DNS is ready
  ingress_ip           = "10.0.0.200"
  argocd_hostname      = "argocd.lab.local"
  argocd_grpc_hostname = "argocd-grpc.lab.local"
  vault_hostname       = "vault.lab.local"
}