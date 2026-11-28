locals {
  ssl_certs_dir           = "${path.root}/../../ssl"
  private_key_enc_file    = "${path.root}/../../kubernetes/gitops/secrets/cert-manager.enc.yaml"
  github_username         = lookup(data.terraform_remote_state.talos_cluster.outputs, "github_username", "")
  cluster_name            = lookup(data.terraform_remote_state.talos_cluster.outputs, "cluster_name", "")
  endpoint                = lookup(data.terraform_remote_state.talos_cluster.outputs, "endpoint", "")
  harbor_hostname         = lookup(data.terraform_remote_state.infra.outputs, "harbor_hostname", "")
  argocd_grpc_hostname    = lookup(data.terraform_remote_state.infra.outputs, "argocd_grpc_hostname", "")
  domain                  = lookup(data.terraform_remote_state.infra.outputs, "domain", "")
  dns_ip                  = lookup(data.terraform_remote_state.infra.outputs, "dns_ip", "")
  proxmox_root_password   = lookup(data.terraform_remote_state.infra.outputs, "proxmox_root_password", "")
  proxmox_ssh_private_key = lookup(data.terraform_remote_state.infra.outputs, "proxmox_ssh_private_key", "")
  pve_nodes               = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", "")
  pve_ips                 = lookup(data.terraform_remote_state.infra.outputs, "pve_ips", "")
  proxmox_host            = lookup(data.terraform_remote_state.infra.outputs, "proxmox_host", "")
  k8s_datastore           = lookup(data.terraform_remote_state.infra.outputs, "vm_datastore", "")
  region                  = lookup(data.terraform_remote_state.infra.outputs, "region", "")
}