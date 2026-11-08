module "talos-ecosystem" {
  source                       = "../../modules/kubernetes/talos-ecosystem"
  cert_manager_version         = "1.21.3"
  metallb_version              = "0.16.1"
  nginx_gateway_fabric_version = "2.8.0"
  gateway_api_version          = "v1.6.3"
  proxmox_csi_version          = "0.5.13"
  organization                 = "Saar Lab"
  organizational_unit          = "DevOps"
  country                      = "IL"
  province                     = "Haifa"
  locality                     = "Israel"
  ingress_ip                   = "10.0.0.200"            # NGF Load Balancer IP
  lb_ip_range                  = "10.0.0.200-10.0.0.209" # MetalLB IP range
}