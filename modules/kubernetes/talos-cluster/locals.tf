locals {
  gateway         = lookup(data.terraform_remote_state.infra.outputs, "default_gateway", "")
  dns_servers     = lookup(data.terraform_remote_state.infra.outputs, "nameservers", [])
  pve_nodes       = lookup(data.terraform_remote_state.infra.outputs, "pve_nodes", [])
  pve_source_node = lookup(data.terraform_remote_state.infra.outputs, "pve_bootstrap_node", "")
  harbor_hostname = lookup(data.terraform_remote_state.infra.outputs, "harbor_hostname", "")
  harbor_password = lookup(data.terraform_remote_state.infra.outputs, "harbor_password", "")
  region          = lookup(data.terraform_remote_state.infra.outputs, "region", "")
  ca_certificate  = file("${path.root}/../../ssl/ca.crt")
}