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
  image_datastore      = "shared-fs"
  cloud_init_datastore = "shared-fs"
  vm_datastore         = "k8s-storage"

  # Ubuntu cloud image
  ubuntu_img_url = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"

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
  haproxy_ip            = "10.0.0.70"

  # dnsmasq DNS LXC container for internal name resolution
  dns_ip            = "10.0.0.53"
  dns_lxc_cpu_cores = 1
  dns_lxc_memory    = 256
  dns_lxc_disk_size = 4

  # Talos cluster
  talos_version                 = "v1.12.6"
  talos_cluster_name            = "talos-lab"
  talos_resolver_nameservers    = ["10.0.0.53", "8.8.8.8", "8.8.4.4"]
  talos_control_plane_names     = ["talos-node1", "talos-node2", "talos-node3"]
  talos_control_plane_ips       = ["10.0.0.60", "10.0.0.61", "10.0.0.62"]
  talos_control_plane_cpu_cores = 4
  talos_control_plane_memory    = 8192
  talos_control_plane_disk_size = 100
  talos_install_disk            = "/dev/sda" # virtio-scsi (scsi0) on q35 = /dev/sda
  talos_worker_names            = ["talos-worker1", "talos-worker2", "talos-worker3"]
  talos_worker_ips              = ["10.0.0.63", "10.0.0.64", "10.0.0.65"]
  talos_worker_cpu_cores        = 4
  talos_worker_memory           = 8192
  talos_worker_disk_size        = 100
  # Pre-populated into /etc/hosts on all VMs so services are resolvable before DNS is ready
  ingress_ip           = "10.0.0.200"
  argocd_hostname      = "argocd.lab.local"
  argocd_grpc_hostname = "argocd-grpc.lab.local"
  vault_hostname       = "vault.lab.local"
}