module "bootstrap_cluster" {
  source                      = "../../modules/kubernetes/bootstrap-cluster"
  bootstrap_cluster_cpu_cores = 4
  bootstrap_cluster_memory_mb = 8192    # 8 GB
  bootstrap_cluster_disk_size = 50      # 50 GB
  vm_ubuntu_canonical_name    = "noble" # Used to construct the Ubuntu cloud image URL for the kind bootstrap VM. Must be a valid Ubuntu release name (e.g. focal, jammy, kinetic, lunar, noble, etc.)
  kind_version                = "v0.32.0"
  clusterctl_version          = "v1.13.4"
  kind_cluster_ip             = "10.0.0.106" # Must be in the same subnet as the control plane nodes and outside of the CAPMOX-managed IP range for correct kind cluster networking
  default_gateway             = "10.0.0.138" # Must be in the same subnet as the control plane nodes and outside of the CAPMOX-managed IP range for correct kind cluster networking
}