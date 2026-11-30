# The management VM is built first (Guide 2, A3); its HA resource ID is used
# below to keep the Argo CD and management VMs on different nodes.
data "terraform_remote_state" "management" {
  backend = "local"

  config = {
    path = "${path.module}/../../management-cluster/terraform/terraform.tfstate"
  }
}

module "argocd_cluster_cloned_vm" {
  source         = "../../../modules/kubernetes/pve-vm-full-clone"
  name           = "kind-argocd-cluster"
  description    = "Kind ArgoCD cluster VM for CAPMOX lab environment"
  template_vm_id = 104

  # Anti-affinity with the management VM (empty when HA is off, so no rule is created).
  ha_apart_from = compact([lookup(data.terraform_remote_state.management.outputs, "ha_resource_id", null)])
}
