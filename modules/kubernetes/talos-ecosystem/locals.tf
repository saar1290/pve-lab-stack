locals {
  ssl_certs_dir   = "${path.root}/../../../ssl"
  github_username = lookup(data.terraform_remote_state.infra.outputs, "github_username", "")
  harbor_hostname = lookup(data.terraform_remote_state.infra.outputs, "harbor_hostname", "")
  cluster_name    = lookup(data.terraform_remote_state.infra.outputs, "cluster_name", "")
  domain          = lookup(data.terraform_remote_state.infra.outputs, "domain", "")
  dns_ip          = lookup(data.terraform_remote_state.infra.outputs, "dns_ip", "")
  proxmox_root_password = lookup(data.terraform_remote_state.infra.outputs, "proxmox_root_password", "")
  proxmox_ssh_private_key = lookup(data.terraform_remote_state.infra.outputs, "proxmox_ssh_private_key", "")
  pve_nodes = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", "")
  pve_ips   = lookup(data.terraform_remote_state.infra.outputs, "pve_ips", "")
  proxmox_host = lookup(data.terraform_remote_state.infra.outputs, "proxmox_host", "")
  k8s_datastore    = lookup(data.terraform_remote_state.infra.outputs, "vm_datastore", "")
  region           = lookup(data.terraform_remote_state.infra.outputs, "region", "")
}