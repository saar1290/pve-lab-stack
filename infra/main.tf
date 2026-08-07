module "infra" {
  source = "../modules/infrastructure"

  # Network
  subnet = "10.0.0.0/24"

  # Hostnames to set for hosts in the lab environment. These hostnames will be used for DNS resolution and should be unique within the lab network.
  vault_hostname       = "vault.lab.local"
  argocd_hostname      = "argo.lab.local"
  argocd_grpc_hostname = "argocd-grpc.lab.local"
  ingress_ip           = "10.0.0.200"

  # Proxmox
  proxmox_host             = "prox.lab.local"
  proxmox_root_password    = "Pve2025!"
  pve_nodes                = ["pve-node1", "pve-node2", "pve-node3"]
  pve_ips                  = ["10.0.0.100", "10.0.0.101", "10.0.0.102"]
  pve_ssh_private_key_path = "~/.ssh/id_ed25519"
  pve_ssh_public_key_path  = "~/.ssh/id_ed25519.pub"
  region                   = "saar-lab" # This is the region for the Proxmox VE cluster also its name in the Proxmox VE cluster configuration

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
  image_datastore         = "shared-fs"
  vm_datastore            = "k8s-storage"
  ceph_wal_partition_size = "4GiB"  # The size of the Ceph Write-Ahead Log (WAL) partition. This partition is used to store the WAL for Ceph OSDs, which helps improve write performance and data integrity. The size can be adjusted based on the expected workload and performance requirements of the Ceph cluster.
  ceph_db_partition_size  = "36GiB" # The size of the Ceph Database (DB) partition. This partition is used to store the metadata for Ceph OSDs, which helps improve read performance and data integrity. The size can be adjusted based on the expected workload and performance requirements of the Ceph cluster.

  # Harbor
  harbor_ip                    = "10.0.0.104"
  harbor_hostname              = "harbor.lab.local"
  default_gateway              = "10.0.0.138"
  lxc_ubuntu_canonical_name    = "resolute raccoon"
  lxc_ubuntu_canonical_version = "26.04"
  harbor_version               = "v2.14.2"
  harbor_lxc_cpu_cores         = 4
  harbor_lxc_memory            = 6144
  harbor_lxc_disk_size         = 100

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
}