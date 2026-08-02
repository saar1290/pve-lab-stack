module "infra" {
  source = "../modules/infra"

  # Network
  subnet = "10.0.0.0/24"

  # Proxmox
  proxmox_host             = "prox.lab.local"
  proxmox_root_password    = "Pve2025!"
  pve_nodes                = ["pve-node1", "pve-node2", "pve-node3"]
  pve_ips                  = ["10.0.0.100", "10.0.0.101", "10.0.0.102"]
  pve_ssh_private_key_path = "~/.ssh/id_ed25519"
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
  ceph_wal_partition_size = "4GiB" # The size of the Ceph Write-Ahead Log (WAL) partition. This partition is used to store the WAL for Ceph OSDs, which helps improve write performance and data integrity. The size can be adjusted based on the expected workload and performance requirements of the Ceph cluster.
  ceph_db_partition_size  = "36GiB" # The size of the Ceph Database (DB) partition. This partition is used to store the metadata for Ceph OSDs, which helps improve read performance and data integrity. The size can be adjusted based on the expected workload and performance requirements of the Ceph cluster.
}