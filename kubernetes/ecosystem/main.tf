# Stage 2: K8s Ecosystem
# Run AFTER pve-lab-stack (infra stage) is fully applied and Talos post-provisioning
# components are ready.
#
# CA credentials are read from the infra state file — no manual copy needed.
module "k8s_ecosystem" {
  source = "../modules/k8s-ecosystem"

  # Networking
  kube_vip_version                = "v1.0.4"
  kube_vip_cloud_provider_version = "v0.0.10"
  nginx_gateway_fabric_version    = "1.6.0"
  lb_ip_range                     = "10.0.0.200-10.0.0.210"
  ingress_ip                      = "10.0.0.200"

  # Cert-Manager
  cert_manager_version = "v1.20.0"

  # ArgoCD
  argocd_version = "9.4.17"

  # Vault
  vault_version = "0.32.0"
  
  # Secrets Store CSI Driver
  secrets_store_csi_driver_version = "1.5.6"
}
