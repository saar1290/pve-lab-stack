locals {
  gateway          = lookup(data.terraform_remote_state.infra.outputs, "default_gateway", "")
  pve_nodes        = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", [])
  pve_source_node  = lookup(data.terraform_remote_state.infra.outputs, "pve_bootstrap_node", "")
  harbor_hostname  = lookup(data.terraform_remote_state.infra.outputs, "harbor_hostname", "")
  region           = lookup(data.terraform_remote_state.infra.outputs, "region", "")
  harbor_password  = lookup(data.terraform_remote_state.infra.outputs, "harbor_password", "")
  ssl_certs_dir    = "${path.root}/../../ssl"
  ca_certificate   = file("${local.ssl_certs_dir}/ca.crt")
  secrets_enc_file = "${path.root}/../../kubernetes/gitops/secrets/talos-lab.enc.yaml"
}