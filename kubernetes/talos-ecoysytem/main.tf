module "talos-ecosystem" {
  source                       = "../../modules/kubernetes/talos-ecosystem"
  cert_manager_version         = "1.21.3" # https://github.com/cert-manager/cert-manager/releases/latest
  metallb_version              = "0.16.2" # https://github.com/metallb/metallb/releases/latest
  nginx_gateway_fabric_version = "2.9.1"  # https://github.com/nginxinc/nginx-gateway-fabric/releases/latest
  gateway_api_version          = "v1.7.0" # https://github.com/kubernetes-sigs/gateway-api/releases/latest
  proxmox_csi_version          = "0.5.16" # https://github.com/sergelogvinov/proxmox-csi-plugin/blob/main/charts/proxmox-csi-plugin/Chart.yaml
  organization                 = "Saar Lab"
  organizational_unit          = "DevOps"
  country                      = "IL"
  province                     = "Haifa"
  locality                     = "Israel"
  ingress_ip                   = "192.168.100.200"                 # NGF Load Balancer IP
  lb_ip_range                  = "192.168.100.200-192.168.100.209" # MetalLB IP range
}