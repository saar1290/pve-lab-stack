module "lab-stack" {
  source               = "./iaac"
  proxmox_host         = "prox.lab.local"
  pve_nodes            = ["pve-node1", "pve-node2", "pve-node3"]
  pve_ips              = ["10.0.0.100", "10.0.0.101", "10.0.0.102"]
  domain               = "lab.local"
  ca_common_name       = "lab-ca"
  organization         = "Saar Lab"
  organizational_unit  = "DevOps"
  country              = "IL"
  province             = "Haifa"
  locality             = "Israel"
  region               = "saar-lab"
  image_datastore      = "shared-fs"
  cloud_init_datastore = "shared-fs"
  vm_datastore         = "k8s-storage"
  k8s_datastore        = "k8s-storage"
  ubuntu_img_url       = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
  default_gateway      = "10.0.0.138"
  # Harbor variables
  harbor_version  = "v2.14.2"
  harbor_hostname = "harbor.lab.local"
  harbor_ip       = "10.0.0.50"
  harbor_projects = [
    "eco-system"
  ]
  remote_repositories = [
    {
      provider     = "docker-hub"
      endpoint     = "https://hub.docker.com"
      project_name = "docker-proxy"
    },
    {
      provider     = "docker-registry"
      endpoint     = "https://quay.io"
      project_name = "quay-proxy"
    }
  ]
  rke2_node_names = [
    "rke2-node1",
    "rke2-node2",
    "rke2-node3"
  ]
  rke2_node_ips = [
    "10.0.0.60",
    "10.0.0.61",
    "10.0.0.62"
  ]
  kube_vip_version                = "v1.0.4"
  kube_vip_cloud_provider_version = "v0.0.10"
  nginx_gateway_fabric_version    = "1.6.0"
  rke2_vip                        = "10.0.0.63"
  lb_ip_range                     = "10.0.0.200-10.0.0.210"
  ingress_ip                      = "10.0.0.200"
  cert_manager_version            = "v1.19.2"
  # vault_version        = "0.32.0"
  vault_hostname       = "vault.lab.local"
  argocd_version       = "9.3.5"
  argocd_hostname      = "argocd.lab.local"
  argocd_grpc_hostname = "argocd-grpc.lab.local"
}